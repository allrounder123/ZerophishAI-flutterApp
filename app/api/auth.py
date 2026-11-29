import base64
import hashlib
import hmac
import re
import secrets
from datetime import datetime, timedelta, timezone
from typing import Optional
from urllib.parse import urlencode, urlparse

from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from fastapi.responses import RedirectResponse
from sqlmodel import Field, Session, SQLModel, select, update
from pydantic import BaseModel
import jwt
import httpx

from app.core.config import settings
from app.core.database import get_session
from app.models.user import User
from app.core.security import get_password_hash, verify_password, create_access_token

router = APIRouter(prefix="/auth", tags=["auth"])
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/login")


class OAuthLoginAttempt(SQLModel, table=True):
    state_hash: str = Field(primary_key=True)
    provider: str
    code_challenge: str
    callback_uri: str
    client_state: str
    expires_at: datetime
    exchange_code_hash: Optional[str] = Field(default=None, index=True)
    exchange_expires_at: Optional[datetime] = None
    user_id: Optional[int] = Field(default=None, foreign_key="user.id")
    completed_at: Optional[datetime] = None
    used_at: Optional[datetime] = None


class MobileOAuthStartRequest(BaseModel):
    code_challenge: str
    client_state: str
    callback_uri: str


class MobileOAuthExchangeRequest(BaseModel):
    code: str
    code_verifier: str


def _provider_credentials(provider: str) -> tuple[str, str]:
    if provider == "google":
        client_id, client_secret = (
            settings.GOOGLE_CLIENT_ID,
            settings.GOOGLE_CLIENT_SECRET,
        )
    elif provider == "github":
        client_id, client_secret = (
            settings.GITHUB_CLIENT_ID,
            settings.GITHUB_CLIENT_SECRET,
        )
    else:
        raise HTTPException(status_code=404, detail="OAuth provider not found.")

    if not client_id or not client_secret:
        credential_names = (
            "GOOGLE_CLIENT_ID and GOOGLE_CLIENT_SECRET"
            if provider == "google"
            else "GITHUB_CLIENT_ID and GITHUB_CLIENT_SECRET"
        )
        raise HTTPException(
            status_code=503,
            detail=f"{provider.title()} sign-in is not configured. Set "
            f"{credential_names} in the backend environment.",
        )
    return client_id, client_secret


def _provider_callback_uri(provider: str) -> str:
    return f"{settings.REDIRECT_URI_BASE.rstrip('/')}/auth/{provider}/callback"


def _validate_mobile_callback_uri(callback_uri: str) -> None:
    parsed = urlparse(callback_uri)
    try:
        parsed.port
    except ValueError as error:
        raise HTTPException(
            status_code=400,
            detail="The OAuth callback URI has an invalid port.",
        ) from error

    if parsed.scheme == "zerophish":
        if callback_uri != "zerophish://auth/callback":
            raise HTTPException(
                status_code=400,
                detail="The mobile OAuth callback URI is invalid.",
            )
        return

    if (
        parsed.scheme not in {"http", "https"}
        or not parsed.netloc
        or not (
            parsed.path == "/auth.html"
            or parsed.path.endswith("/auth.html")
        )
        or parsed.query
        or parsed.fragment
        or parsed.username
        or parsed.password
    ):
        raise HTTPException(
            status_code=400,
            detail="The web OAuth callback URI is invalid.",
        )

    is_local_development = (
        parsed.scheme == "http"
        and parsed.hostname in {"localhost", "127.0.0.1"}
    )
    allowed_origins = {
        origin.strip().rstrip("/")
        for origin in settings.OAUTH_WEB_ALLOWED_ORIGINS.split(",")
        if origin.strip()
    }
    origin = f"{parsed.scheme}://{parsed.netloc}"
    if not is_local_development and origin not in allowed_origins:
        raise HTTPException(
            status_code=400,
            detail="This web OAuth origin is not allowed. Add it to "
            "OAUTH_WEB_ALLOWED_ORIGINS.",
        )


def _is_expired(value: datetime) -> bool:
    if value.tzinfo is None:
        value = value.replace(tzinfo=timezone.utc)
    return value <= datetime.now(timezone.utc)


def _mobile_attempt(
    provider: str,
    state: Optional[str],
    session: Session,
) -> Optional[OAuthLoginAttempt]:
    if not state:
        return None

    state_hash = hashlib.sha256(state.encode("utf-8")).hexdigest()
    attempt = session.get(OAuthLoginAttempt, state_hash)
    if (
        attempt is None
        or attempt.provider != provider
        or _is_expired(attempt.expires_at)
        or attempt.completed_at is not None
    ):
        raise HTTPException(
            status_code=400,
            detail="The OAuth sign-in request is invalid or expired.",
        )
    return attempt


def _redirect_mobile_callback(
    attempt: OAuthLoginAttempt,
    *,
    code: Optional[str] = None,
    error: Optional[str] = None,
) -> RedirectResponse:
    query = {"state": attempt.client_state}
    if code is not None:
        query["code"] = code
    if error is not None:
        query["error"] = error
    return RedirectResponse(
        url=f"{attempt.callback_uri}?{urlencode(query)}",
        status_code=status.HTTP_303_SEE_OTHER,
    )


def _complete_mobile_callback(
    attempt: OAuthLoginAttempt,
    user: User,
    session: Session,
) -> RedirectResponse:
    exchange_code = secrets.token_urlsafe(32)
    now = datetime.now(timezone.utc)
    attempt.exchange_code_hash = hashlib.sha256(
        exchange_code.encode("utf-8")
    ).hexdigest()
    attempt.exchange_expires_at = now + timedelta(minutes=2)
    attempt.completed_at = now
    attempt.user_id = user.id
    session.add(attempt)
    session.commit()
    return _redirect_mobile_callback(attempt, code=exchange_code)


def _get_or_create_oauth_user(
    session: Session,
    *,
    email: str,
    full_name: str,
) -> User:
    normalized_email = email.strip().lower()
    if not normalized_email:
        raise HTTPException(
            status_code=400,
            detail="The identity provider did not return a usable email address.",
        )
    user = session.exec(
        select(User).where(User.email == normalized_email)
    ).first()
    if user is None:
        user = User(
            email=normalized_email,
            full_name=full_name.strip() or normalized_email,
            hashed_password="OAUTH_USER",
        )
        session.add(user)
        session.commit()
        session.refresh(user)
        session.refresh(user)
    return user


async def _google_identity(code: str) -> tuple[str, str]:
    client_id, client_secret = _provider_credentials("google")
    try:
        async with httpx.AsyncClient(timeout=15) as client:
            token_response = await client.post(
                "https://oauth2.googleapis.com/token",
                data={
                    "code": code,
                    "client_id": client_id,
                    "client_secret": client_secret,
                    "redirect_uri": _provider_callback_uri("google"),
                    "grant_type": "authorization_code",
                },
            )
            token_response.raise_for_status()
            token_data = token_response.json()
            if not isinstance(token_data, dict):
                raise HTTPException(
                    status_code=502,
                    detail="Google returned an invalid token response.",
                )
            access_token = token_data.get("access_token")
            if not isinstance(access_token, str) or not access_token:
                raise HTTPException(
                    status_code=502,
                    detail="Google did not return an access token.",
                )
            user_response = await client.get(
                "https://www.googleapis.com/oauth2/v3/userinfo",
                headers={"Authorization": f"Bearer {access_token}"},
            )
            user_response.raise_for_status()
            user_info = user_response.json()
            if not isinstance(user_info, dict):
                raise HTTPException(
                    status_code=502,
                    detail="Google returned an invalid profile response.",
                )
    except httpx.HTTPError as error:
        raise HTTPException(
            status_code=502,
            detail="Could not complete Google sign-in with the provider.",
        ) from error
    except ValueError as error:
        raise HTTPException(
            status_code=502,
            detail="Google returned an invalid sign-in response.",
        ) from error

    email = user_info.get("email")
    if not isinstance(email, str) or not email or user_info.get("email_verified") is not True:
        raise HTTPException(
            status_code=400,
            detail="Google sign-in requires a verified email address.",
        )
    return email, str(user_info.get("name") or email)


async def _github_identity(code: str) -> tuple[str, str]:
    client_id, client_secret = _provider_credentials("github")
    try:
        async with httpx.AsyncClient(timeout=15) as client:
            token_response = await client.post(
                "https://github.com/login/oauth/access_token",
                headers={"Accept": "application/json"},
                data={
                    "client_id": client_id,
                    "client_secret": client_secret,
                    "code": code,
                    "redirect_uri": _provider_callback_uri("github"),
                },
            )
            token_response.raise_for_status()
            token_data = token_response.json()
            if not isinstance(token_data, dict):
                raise HTTPException(
                    status_code=502,
                    detail="GitHub returned an invalid token response.",
                )
            access_token = token_data.get("access_token")
            if not isinstance(access_token, str) or not access_token:
                raise HTTPException(
                    status_code=502,
                    detail="GitHub did not return an access token.",
                )
            headers = {
                "Authorization": f"Bearer {access_token}",
                "Accept": "application/vnd.github+json",
            }
            user_response = await client.get(
                "https://api.github.com/user",
                headers=headers,
            )
            user_response.raise_for_status()
            user_info = user_response.json()
            if not isinstance(user_info, dict):
                raise HTTPException(
                    status_code=502,
                    detail="GitHub returned an invalid profile response.",
                )
            email_response = await client.get(
                "https://api.github.com/user/emails",
                headers=headers,
            )
            email_response.raise_for_status()
            emails = email_response.json()
    except httpx.HTTPError as error:
        raise HTTPException(
            status_code=502,
            detail="Could not complete GitHub sign-in with the provider.",
        ) from error
    except ValueError as error:
        raise HTTPException(
            status_code=502,
            detail="GitHub returned an invalid sign-in response.",
        ) from error

    if not isinstance(emails, list):
        raise HTTPException(
            status_code=502,
            detail="GitHub returned an invalid email response.",
        )
    verified_emails = [
        item
        for item in emails
        if isinstance(item, dict)
        and item.get("verified") is True
        and isinstance(item.get("email"), str)
    ]
    primary_email = next(
        (item["email"] for item in verified_emails if item.get("primary")),
        verified_emails[0]["email"] if verified_emails else None,
    )
    if primary_email is None:
        raise HTTPException(
            status_code=400,
            detail="GitHub sign-in requires a verified email address.",
        )
    return primary_email, str(
        user_info.get("name") or user_info.get("login") or primary_email
    )


@router.post("/{provider}/mobile/start")
def start_mobile_oauth(
    provider: str,
    payload: MobileOAuthStartRequest,
    session: Session = Depends(get_session),
):
    client_id, _ = _provider_credentials(provider)
    if not re.fullmatch(r"[A-Za-z0-9_-]{43,128}", payload.code_challenge):
        raise HTTPException(status_code=400, detail="Invalid PKCE code challenge.")
    if not re.fullmatch(r"[A-Za-z0-9_-]{32,128}", payload.client_state):
        raise HTTPException(status_code=400, detail="Invalid OAuth state value.")
    _validate_mobile_callback_uri(payload.callback_uri)

    state = secrets.token_urlsafe(32)
    attempt = OAuthLoginAttempt(
        state_hash=hashlib.sha256(state.encode("utf-8")).hexdigest(),
        provider=provider,
        code_challenge=payload.code_challenge,
        callback_uri=payload.callback_uri,
        client_state=payload.client_state,
        expires_at=datetime.now(timezone.utc) + timedelta(minutes=10),
    )
    session.add(attempt)
    session.commit()

    if provider == "google":
        authorization_url = "https://accounts.google.com/o/oauth2/v2/auth"
        params = {
            "client_id": client_id,
            "redirect_uri": _provider_callback_uri(provider),
            "response_type": "code",
            "scope": "openid email profile",
            "state": state,
            "prompt": "select_account",
        }
    elif provider == "github":
        authorization_url = "https://github.com/login/oauth/authorize"
        params = {
            "client_id": client_id,
            "redirect_uri": _provider_callback_uri(provider),
            "scope": "read:user user:email",
            "state": state,
        }
    else:
        session.delete(attempt)
        session.commit()
        raise HTTPException(status_code=404, detail="OAuth provider not found.")

    return {
        "authorization_url": f"{authorization_url}?{urlencode(params)}",
        "client_state": payload.client_state,
    }


@router.post("/oauth/exchange")
def exchange_mobile_oauth_code(
    payload: MobileOAuthExchangeRequest,
    session: Session = Depends(get_session),
):
    if not re.fullmatch(r"[A-Za-z0-9_-]{43,128}", payload.code_verifier):
        raise HTTPException(status_code=400, detail="Invalid PKCE code verifier.")
    code_hash = hashlib.sha256(payload.code.encode("utf-8")).hexdigest()
    attempt = session.exec(
        select(OAuthLoginAttempt).where(
            OAuthLoginAttempt.exchange_code_hash == code_hash
        )
    ).first()
    if (
        attempt is None
        or attempt.user_id is None
        or attempt.exchange_expires_at is None
        or attempt.used_at is not None
        or _is_expired(attempt.exchange_expires_at)
    ):
        raise HTTPException(
            status_code=400,
            detail="The OAuth exchange code is invalid, expired, or already used.",
        )

    expected_challenge = base64.urlsafe_b64encode(
        hashlib.sha256(payload.code_verifier.encode("utf-8")).digest()
    ).decode("ascii").rstrip("=")
    if not hmac.compare_digest(attempt.code_challenge, expected_challenge):
        raise HTTPException(status_code=400, detail="PKCE verification failed.")

    now = datetime.now(timezone.utc)
    consumed = session.exec(
        update(OAuthLoginAttempt)
        .where(
            OAuthLoginAttempt.state_hash == attempt.state_hash,
            OAuthLoginAttempt.used_at.is_(None),
            OAuthLoginAttempt.exchange_expires_at > now,
        )
        .values(used_at=now)
    )
    if consumed.rowcount != 1:
        raise HTTPException(
            status_code=400,
            detail="The OAuth exchange code is invalid, expired, or already used.",
        )

    user = session.get(User, attempt.user_id)
    if user is None:
        raise HTTPException(status_code=400, detail="The OAuth account is unavailable.")
    session.commit()
    token = create_access_token({"sub": user.email, "user_id": user.id})
    return {
        "access_token": token,
        "user": {
            "id": user.id,
            "email": user.email,
            "full_name": user.full_name,
            "subscription_plan": user.subscription_plan,
        },
    }


# --- OAuth Endpoints ---

@router.get("/google/login")
def google_login():
    client_id, _ = _provider_credentials("google")
    params = {
        "client_id": client_id,
        "redirect_uri": _provider_callback_uri("google"),
        "response_type": "code",
        "scope": "openid email profile",
        "access_type": "offline",
        "prompt": "select_account"
    }
    url = f"https://accounts.google.com/o/oauth2/v2/auth?{urlencode(params)}"
    return RedirectResponse(url)

@router.get("/google/callback")
async def google_callback(
    code: Optional[str] = None,
    state: Optional[str] = None,
    error: Optional[str] = None,
    session: Session = Depends(get_session),
):
    attempt = _mobile_attempt("google", state, session)
    if error:
        if attempt:
            attempt.completed_at = datetime.now(timezone.utc)
            session.add(attempt)
            session.commit()
            return _redirect_mobile_callback(
                attempt,
                error="access_denied" if error == "access_denied" else "provider_error",
            )
        raise HTTPException(status_code=400, detail="Google sign-in was not completed.")
    if not code:
        raise HTTPException(status_code=400, detail="Google did not return an authorization code.")

    email, full_name = await _google_identity(code)
    user = _get_or_create_oauth_user(session, email=email, full_name=full_name)
    if attempt:
        return _complete_mobile_callback(attempt, user, session)

    token = create_access_token({"sub": user.email, "user_id": user.id})
    return RedirectResponse(url=f"/dashboard?token={token}")

@router.get("/github/login")
def github_login():
    client_id, _ = _provider_credentials("github")
    params = {
        "client_id": client_id,
        "redirect_uri": _provider_callback_uri("github"),
        "scope": "user:email"
    }
    url = f"https://github.com/login/oauth/authorize?{urlencode(params)}"
    return RedirectResponse(url)

@router.get("/github/callback")
async def github_callback(
    code: Optional[str] = None,
    state: Optional[str] = None,
    error: Optional[str] = None,
    session: Session = Depends(get_session),
):
    attempt = _mobile_attempt("github", state, session)
    if error:
        if attempt:
            attempt.completed_at = datetime.now(timezone.utc)
            session.add(attempt)
            session.commit()
            return _redirect_mobile_callback(
                attempt,
                error="access_denied" if error == "access_denied" else "provider_error",
            )
        raise HTTPException(status_code=400, detail="GitHub sign-in was not completed.")
    if not code:
        raise HTTPException(status_code=400, detail="GitHub did not return an authorization code.")

    email, full_name = await _github_identity(code)
    user = _get_or_create_oauth_user(session, email=email, full_name=full_name)
    if attempt:
        return _complete_mobile_callback(attempt, user, session)

    token = create_access_token({"sub": user.email, "user_id": user.id})
    return RedirectResponse(url=f"/dashboard?token={token}")

# --- Legacy Endpoints ---

def get_current_user(token: str = Depends(oauth2_scheme), session: Session = Depends(get_session)) -> User:
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload = jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
        user_id: int = payload.get("user_id")
        if user_id is None:
            raise credentials_exception
    except jwt.PyJWTError:
        raise credentials_exception

    user = session.get(User, user_id)
    if user is None:
        raise credentials_exception
    return user


class RegisterRequest(BaseModel):
    full_name: str
    email: str
    password: str


class LoginRequest(BaseModel):
    email: str
    password: str


class ChangePasswordRequest(BaseModel):
    current_password: str
    new_password: str


@router.post("/register")
def register(payload: RegisterRequest, session: Session = Depends(get_session)):
    if not payload.full_name.strip():
        raise HTTPException(status_code=400, detail="Full name is required.")
    if not payload.email.strip() or "@" not in payload.email:
        raise HTTPException(status_code=400, detail="A valid email address is required.")
    if len(payload.password) < 8:
        raise HTTPException(status_code=400, detail="Password must be at least 8 characters.")

    existing = session.exec(select(User).where(User.email == payload.email.lower())).first()
    if existing:
        raise HTTPException(status_code=400, detail="An account with this email already exists.")

    user = User(
        email=payload.email.lower(),
        full_name=payload.full_name.strip(),
        hashed_password=get_password_hash(payload.password),
    )
    session.add(user)
    session.commit()
    session.refresh(user)

    token = create_access_token({"sub": user.email, "user_id": user.id})
    return {
        "message": "Account created successfully.",
        "access_token": token,
        "user": {
            "id": user.id,
            "email": user.email,
            "full_name": user.full_name,
            "subscription_plan": user.subscription_plan,
        },
    }


@router.post("/login")
def login(payload: LoginRequest, session: Session = Depends(get_session)):
    user = session.exec(select(User).where(User.email == payload.email.lower())).first()
    if not user or not verify_password(payload.password, user.hashed_password):
        raise HTTPException(status_code=401, detail="Invalid email or password.")

    token = create_access_token({"sub": user.email, "user_id": user.id})
    return {
        "access_token": token,
        "user": {
            "id": user.id,
            "email": user.email,
            "full_name": user.full_name,
            "subscription_plan": user.subscription_plan,
        },
    }


@router.post("/change-password")
def change_password(
    payload: ChangePasswordRequest,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    if current_user.hashed_password == "OAUTH_USER":
        raise HTTPException(
            status_code=400,
            detail="Password changes are unavailable for this account.",
        )

    if (
        not payload.current_password
        or len(payload.current_password.encode("utf-8")) > 72
        or not verify_password(
            payload.current_password,
            current_user.hashed_password,
        )
    ):
        raise HTTPException(status_code=400, detail="Current password is incorrect.")

    if len(payload.new_password) < 8:
        raise HTTPException(
            status_code=400,
            detail="Password must be at least 8 characters.",
        )
    if len(payload.new_password.encode("utf-8")) > 72:
        raise HTTPException(
            status_code=400,
            detail="Password must be no more than 72 UTF-8 bytes.",
        )
    if payload.new_password == payload.current_password:
        raise HTTPException(
            status_code=400,
            detail="New password must be different from the current password.",
        )

    current_user.hashed_password = get_password_hash(payload.new_password)
    session.add(current_user)
    session.commit()
    return {"message": "Password updated successfully."}


@router.get("/me")
def get_me(current_user: User = Depends(get_current_user)):
    return {
        "id": current_user.id,
        "email": current_user.email,
        "full_name": current_user.full_name,
        "subscription_plan": current_user.subscription_plan,
    }
