'use strict';

const API_BASE = 'http://127.0.0.1:8000';

const urlInput = document.getElementById('url-input');
const btnScan = document.getElementById('btn-scan');
const btnClear = document.getElementById('btn-clear');
const btnCurrentTab = document.getElementById('btn-current-tab');
const btnClearResult = document.getElementById('btn-clear-result');
const loadingWrap = document.getElementById('loading');
const resultCard = document.getElementById('result-card');
const errorBox = document.getElementById('error-box');
const authBanner = document.getElementById('auth-banner');
const authDot = document.getElementById('auth-dot');
const authText = document.getElementById('auth-text');
const authAction = document.getElementById('auth-action');
const emailSection = document.getElementById('email-shield-section');
const emailLinksList = document.getElementById('email-links-list');
const linksContainer = document.getElementById('links-container');
const btnScanEmail = document.getElementById('btn-scan-email');

function getRiskClass(result) {
  if (result === 'High Risk') return 'high';
  if (result === 'Medium Risk') return 'medium';
  if (result === 'Low Risk') return 'low';
  return 'safe';
}

function getVerdictClass(result) {
  return `verdict-${getRiskClass(result)}`;
}

function getRiskIcon(cls) {
  const icons = {
    high: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><path d="M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z"/><line x1="12" y1="9" x2="12" y2="13"/><line x1="12" y1="17" x2="12.01" y2="17"/></svg>',
    medium: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><line x1="12" y1="8" x2="12" y2="12"/><line x1="12" y1="16" x2="12.01" y2="16"/></svg>',
    low: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><line x1="12" y1="8" x2="12" y2="12"/><line x1="12" y1="16" x2="12.01" y2="16"/></svg>',
    safe: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/><path d="m9 12 2 2 4-4"/></svg>',
  };
  return icons[cls] || icons.safe;
}

function showError(message) {
  errorBox.textContent = message;
  errorBox.classList.add('visible');
  loadingWrap.classList.remove('visible');
  btnScan.disabled = false;
}

function hideError() {
  errorBox.classList.remove('visible');
}

function setLoading(loading) {
  loadingWrap.classList.toggle('visible', loading);
  btnScan.disabled = loading;
  if (loading) {
    resultCard.classList.remove('visible');
    hideError();
  }
}

function displayResult(data) {
  if (
    !data ||
    typeof data.result !== 'string' ||
    typeof data.risk_score !== 'number' ||
    !Number.isFinite(data.risk_score) ||
    data.risk_score < 0 ||
    data.risk_score > 100 ||
    typeof data.details !== 'string'
  ) {
    showError('The backend returned an incomplete scan assessment.');
    return;
  }

  const cls = getRiskClass(data.result);
  const header = document.getElementById('result-header');
  const icon = document.getElementById('risk-icon');
  const verdict = document.getElementById('result-verdict');
  const scoreElement = document.getElementById('score-pct');
  const bar = document.getElementById('score-bar');
  const details = document.getElementById('result-details');
  const flagList = document.getElementById('flag-list');

  header.className = `result-header ${cls}`;
  icon.className = `risk-icon ${cls}`;
  icon.innerHTML = getRiskIcon(cls);
  verdict.className = `result-verdict ${getVerdictClass(data.result)}`;
  verdict.textContent = data.result;
  scoreElement.textContent = `${data.risk_score}%`;
  bar.style.width = `${data.risk_score}%`;
  bar.className = `score-bar-fill fill-${cls}`;
  details.textContent = data.details;

  flagList.replaceChildren();
  if (Array.isArray(data.heuristic_flags)) {
    for (const flag of data.heuristic_flags) {
      if (typeof flag !== 'string') continue;
      const pill = document.createElement('span');
      pill.className = 'flag-pill';
      pill.textContent = flag;
      flagList.appendChild(pill);
    }
  }

  resultCard.classList.add('visible');
  setLoading(false);
}

async function updateAuthBanner() {
  const data = await chrome.storage.local.get(['zp_token', 'zp_user']);
  authBanner.classList.toggle('logged-in', Boolean(data.zp_token));
  authBanner.classList.toggle('logged-out', !data.zp_token);
  authDot.classList.toggle('green', Boolean(data.zp_token));
  authDot.classList.toggle('yellow', !data.zp_token);

  if (data.zp_token) {
    let firstName = 'User';
    try {
      const user =
        typeof data.zp_user === 'string'
          ? JSON.parse(data.zp_user)
          : data.zp_user;
      if (typeof user?.full_name === 'string' && user.full_name.trim()) {
        firstName = user.full_name.trim().split(/\s+/)[0];
      }
    } catch {
      // An absent or old extension profile does not affect anonymous scans.
    }
    authText.replaceChildren(
      document.createTextNode('Logged in as '),
      Object.assign(document.createElement('strong'), { textContent: firstName }),
    );
    authAction.textContent = 'Dashboard →';
    authAction.href = `${API_BASE}/dashboard`;
  } else {
    authText.replaceChildren(
      document.createTextNode('Not logged in — '),
      Object.assign(document.createElement('strong'), {
        textContent: "scans won't be saved",
      }),
    );
    authAction.textContent = 'Login →';
    authAction.href = `${API_BASE}/login`;
  }
}

async function doScan(rawUrl) {
  const value = typeof rawUrl === 'string' ? rawUrl.trim() : '';
  if (!value) {
    showError('Please enter a URL to scan.');
    return;
  }

  let target;
  try {
    target = new URL(
      /^https?:\/\//i.test(value) ? value : `https://${value}`,
    );
  } catch {
    showError('Enter a valid http or https URL.');
    return;
  }
  if (!['http:', 'https:'].includes(target.protocol) || !target.hostname) {
    showError('Only http and https URLs can be scanned.');
    return;
  }

  setLoading(true);
  try {
    const response = await chrome.runtime.sendMessage({
      type: 'ZEROPHISH_SCAN_URL',
      content: target.href,
    });
    if (!response?.ok) throw new Error(response?.error || 'The URL scan failed.');
    displayResult(response.data);
    await chrome.storage.local.set({
      last_scan: { url: target.href, result: response.data },
    });
  } catch (error) {
    showError(
      error instanceof Error ? error.message : 'The URL scan failed.',
    );
  } finally {
    setLoading(false);
  }
}

btnScan.addEventListener('click', () => doScan(urlInput.value));
urlInput.addEventListener('keydown', (event) => {
  if (event.key === 'Enter') doScan(urlInput.value);
});
urlInput.addEventListener('input', () => {
  btnClear.classList.toggle('visible', urlInput.value.length > 0);
});
btnClear.addEventListener('click', () => {
  urlInput.value = '';
  btnClear.classList.remove('visible');
  urlInput.focus();
});

btnCurrentTab.addEventListener('click', async () => {
  try {
    const [tab] = await chrome.tabs.query({
      active: true,
      currentWindow: true,
    });
    if (!tab?.url) {
      showError('The current tab URL is unavailable.');
      return;
    }
    urlInput.value = tab.url;
    btnClear.classList.add('visible');
    await doScan(tab.url);
  } catch {
    showError('Could not read the current tab. Check extension permissions.');
  }
});

btnClearResult.addEventListener('click', async () => {
  resultCard.classList.remove('visible');
  hideError();
  await chrome.storage.local.remove('last_scan');
});

btnScanEmail.addEventListener('click', async () => {
  btnScanEmail.disabled = true;
  btnScanEmail.textContent = 'Opening scan…';
  emailLinksList.style.display = 'block';
  linksContainer.textContent =
    'Email content is sent only after you click Scan Email in the open message.';
  hideError();

  try {
    const [tab] = await chrome.tabs.query({
      active: true,
      currentWindow: true,
    });
    if (!tab?.id) throw new Error('The active mail tab is unavailable.');
    const response = await chrome.tabs.sendMessage(tab.id, {
      type: 'ZEROPHISH_SCAN_CURRENT_EMAIL',
    });
    if (!response?.ok) {
      throw new Error(response?.error || 'Open an email before scanning.');
    }
  } catch (error) {
    linksContainer.textContent =
      error instanceof Error && error.message
        ? error.message
        : 'Open an email in Gmail or Outlook before scanning.';
  } finally {
    btnScanEmail.disabled = false;
    btnScanEmail.textContent = 'Scan Email';
  }
});

document.addEventListener('DOMContentLoaded', async () => {
  try {
    await updateAuthBanner();
    const [tab] = await chrome.tabs.query({
      active: true,
      currentWindow: true,
    });
    if (tab?.url) {
      const isMail = /(^|\.)mail\.google\.com$|(^|\.)outlook\.(live|office)\.com$/i.test(
        new URL(tab.url).hostname,
      );
      if (isMail) emailSection.style.display = 'block';
      if (/^https?:/i.test(tab.url)) {
        urlInput.value = tab.url;
        btnClear.classList.add('visible');
      }
    }

    const stored = await chrome.storage.local.get('last_scan');
    if (stored.last_scan?.result) displayResult(stored.last_scan.result);
  } catch {
    showError('Could not initialize the extension popup.');
  }
});
