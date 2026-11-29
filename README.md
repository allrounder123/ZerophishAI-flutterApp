# ZeroPhish AI

**AI-Powered Phishing Detection & Threat Analysis Platform**

ZeroPhish AI is a cybersecurity platform designed to detect phishing threats and help users identify suspicious URLs and messages. It combines a FastAPI backend with a Flutter application to provide an organized and accessible security scanning experience.

## Features

- **User Authentication:** Registration and login functionality.
- **URL Scanning:** Analyze URLs for potential phishing threats.
- **Email Scanning:** Check suspicious email content.
- **Scan History:** Access previously performed scans.
- **Dashboard:** View scanning activity and security information.
- **Reports:** Review and export scan reports.
- **Threat Intelligence:** Access threat-related information.
- **Settings:** Manage account and application preferences.
- **Subscription Management:** Access available plan information.

## Technology Stack

| Component | Technologies |
|---|---|
| Backend | Python, FastAPI |
| Mobile Application | Flutter, Dart |
| Database | SQLite |
| ORM | SQLModel |
| API Communication | REST API |
| Mobile Platforms | Android, iOS, Web |

## Project Structure

```text
ZeroPhish-AI/
│
├── app/                         # FastAPI backend
│   ├── api/                     # API endpoints
│   ├── core/                    # Configuration and database
│   ├── ml/                      # Machine learning models
│   ├── models/                  # Database models
│   ├── services/                # Backend services
│   ├── static/                  # Static resources
│   └── templates/               # HTML templates
│
├── mobile_app/                  # Flutter application
│   ├── android/                 # Android configuration
│   ├── ios/                     # iOS configuration
│   ├── web/                     # Flutter web files
│   ├── assets/                  # Application assets
│   ├── lib/                     # Dart source code
│   └── test/                    # Application tests
│
├── scripts/                     # Utility and training scripts
├── .env.example                 # Environment configuration template
├── .gitignore
├── requirements.txt             # Python dependencies
└── run_zerophish.ps1            # Backend launcher
```

## Getting Started

### 1. Clone the Repository

```bash
git clone https://github.com/allrounder123/ZerophishAI-flutterApp.git
cd ZerophishAI-flutterApp
```

### 2. Backend Setup

Ensure Python 3.12 is installed.

Create and activate a virtual environment:

```bash
python -m venv .venv
```

Windows PowerShell:

```powershell
.\.venv\Scripts\Activate.ps1
```

Install dependencies:

```bash
pip install -r requirements.txt
```

Create your environment file:

```powershell
Copy-Item .env.example .env
```

Add your required configuration and provider credentials to `.env`.

Start the backend:

```powershell
.\run_zerophish.ps1
```

The local backend is available at:

```text
http://127.0.0.1:8000
```

API documentation:

```text
http://127.0.0.1:8000/docs
```

### 3. Flutter Application Setup

Install Flutter and configure the required Android development tools.

Navigate to the Flutter project:

```bash
cd mobile_app
```

Install Flutter dependencies:

```bash
flutter pub get
```

Run the application:

```bash
flutter run
```

You can also run the application on a supported Android device, emulator, or web browser.

**Note:** Configure the backend API address in the Flutter application according to your development or deployment environment.

## Environment Variables

The project includes `.env.example` as a configuration template.

Create your own `.env` file and provide the required credentials.

**Never upload your `.env` file, API keys, passwords, or private database files to GitHub.**

## Testing

Run Flutter static analysis:

```bash
cd mobile_app
flutter analyze
```

Run Flutter tests:

```bash
flutter test
```

## Repository

GitHub: https://github.com/allrounder123/ZerophishAI-flutterApp

## Project Status

ZeroPhish AI is under active development. Features and integrations are being improved as the project evolves.

---

**ZeroPhish AI — Smarter Phishing Detection. Safer Digital Experiences.**