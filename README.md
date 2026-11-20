# ZeroPhish AI

Neural Threat Analysis & Phishing Protection Platform.

## 📁 Project Structure

```text
ZeroPhish AI/
├── app/                # Core application (FastAPI)
│   ├── api/            # API Endpoints (Auth, Scans)
│   ├── core/           # Config, Database, Middleware
│   ├── ml/             # ML Models (.pkl)
│   ├── models/         # SQLModel Schemas
│   ├── services/       # Business Logic
│   ├── static/         # CSS, JS, Images
│   └── templates/      # HTML Templates
├── extension/          # Chrome Extension source
├── scripts/            # Training & Debugging utilities
├── .venv/              # Python Virtual Environment
├── Procfile            # Deployment config for Heroku/Render
├── render.yaml         # Render deployment blueprint
├── requirements.txt    # Python dependencies
├── run.bat             # Local server launcher
└── zerophish.db        # Local SQLite database
```

## 🚀 Getting Started

1. **Local Setup**:
   - Ensure Python 3.12 is installed.
   - Run `run.bat` to automatically start the server in the virtual environment.
   - Open `http://127.0.0.1:8000`.

2. **Training Models**:
   - Scripts are located in the `scripts/` directory.
   - Use `python scripts/train_model.py` to retrain the neural analysis engine.

## 🌐 Deployment

The platform is optimized for deployment on **Render** using the provided `render.yaml` and `Procfile`.
