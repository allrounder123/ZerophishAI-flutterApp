$ErrorActionPreference = 'Stop'

$projectRoot = $PSScriptRoot
$pythonPath = Join-Path $projectRoot '.venv\Scripts\python.exe'
$mobileAppPath = Join-Path $projectRoot 'mobile_app'
$logDirectory = Join-Path $projectRoot 'logs'
$backendProcess = $null
$exitCode = 0

try {
    if (-not (Test-Path -LiteralPath $pythonPath -PathType Leaf)) {
        throw "Project virtual-environment Python was not found: $pythonPath"
    }

    if (-not (Test-Path -LiteralPath (Join-Path $mobileAppPath 'pubspec.yaml') -PathType Leaf)) {
        throw "Flutter project was not found at: $mobileAppPath"
    }

    $flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
    if ($null -eq $flutterCommand) {
        throw 'Flutter was not found in PATH. Add the Flutter bin directory to PATH and reopen PowerShell.'
    }

    $portListeners = @(Get-NetTCPConnection -LocalPort 8000 -State Listen -ErrorAction SilentlyContinue)
    if ($portListeners.Count -gt 0) {
        $listener = $portListeners[0]
        $ownerDescription = "PID $($listener.OwningProcess)"
        $owner = Get-Process -Id $listener.OwningProcess -ErrorAction SilentlyContinue
        if ($null -ne $owner) {
            $ownerDescription += " ($($owner.ProcessName))"
        }
        throw "Port 8000 is already in use by $ownerDescription. Stop that process before running this launcher; no duplicate backend was started."
    }

    & $pythonPath -m uvicorn --version
    if ($LASTEXITCODE -ne 0) {
        throw "Uvicorn is unavailable in the project virtual environment. Check the existing environment at $pythonPath."
    }

    & $flutterCommand.Source --version
    if ($LASTEXITCODE -ne 0) {
        throw 'Flutter was found in PATH but could not be started. Check the Flutter installation.'
    }

    if (-not (Test-Path -LiteralPath $logDirectory -PathType Container)) {
        New-Item -Path $logDirectory -ItemType Directory -Force | Out-Null
    }

    $logTimestamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $standardOutputLog = Join-Path $logDirectory "backend-$logTimestamp.log"
    $standardErrorLog = Join-Path $logDirectory "backend-$logTimestamp-error.log"

    Write-Host '[ZeroPhish AI] Starting FastAPI on http://127.0.0.1:8000 ...'
    $backendProcess = Start-Process `
        -FilePath $pythonPath `
        -ArgumentList @(
            '-u',
            '-m',
            'uvicorn',
            'app.main:app',
            '--host',
            '127.0.0.1',
            '--port',
            '8000',
            '--workers',
            '1',
            '--log-level',
            'info'
        ) `
        -WorkingDirectory $projectRoot `
        -RedirectStandardOutput $standardOutputLog `
        -RedirectStandardError $standardErrorLog `
        -WindowStyle Hidden `
        -PassThru

    Write-Host "[ZeroPhish AI] Backend logs: $standardOutputLog"
    Write-Host "[ZeroPhish AI] Backend errors: $standardErrorLog"

    $backendReady = $false
    $lastHealthError = 'No successful response received yet.'
    $startupDeadline = (Get-Date).AddSeconds(90)
    while ((Get-Date) -lt $startupDeadline) {
        if ($backendProcess.HasExited) {
            throw "FastAPI exited during startup with code $($backendProcess.ExitCode). Inspect $standardOutputLog and $standardErrorLog."
        }

        $request = [System.Net.HttpWebRequest]::Create('http://127.0.0.1:8000/openapi.json')
        $request.Method = 'GET'
        $request.Timeout = 2000
        $request.ReadWriteTimeout = 2000
        $request.Proxy = $null
        try {
            $response = $request.GetResponse()
            $backendReady = $response.StatusCode -ge [System.Net.HttpStatusCode]::OK -and
                $response.StatusCode -lt [System.Net.HttpStatusCode]::MultipleChoices
            $response.Close()
            if ($backendReady) {
                break
            }
        }
        catch [System.Net.WebException] {
            $lastHealthError = $_.Exception.Message
            if ($null -ne $_.Exception.Response) {
                $_.Exception.Response.Close()
            }
        }

        Start-Sleep -Seconds 1
    }

    if (-not $backendReady) {
        throw "FastAPI did not become ready within 90 seconds. Last health-check error: $lastHealthError. Inspect $standardOutputLog and $standardErrorLog."
    }

    Write-Host '[ZeroPhish AI] Backend is responding. Starting Flutter in Chrome...'
    Push-Location $mobileAppPath
    try {
        & $flutterCommand.Source run -d chrome
        if ($LASTEXITCODE -ne 0) {
            $exitCode = $LASTEXITCODE
            Write-Host "[ERROR] Flutter exited with code $exitCode."
        }
    }
    finally {
        Pop-Location
    }
}
catch {
    Write-Host "[ERROR] $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
}
finally {
    if ($null -ne $backendProcess -and -not $backendProcess.HasExited) {
        Write-Host '[ZeroPhish AI] Stopping the backend started by this launcher...'
        try {
            Stop-Process -Id $backendProcess.Id -Force -ErrorAction Stop
            Write-Host '[ZeroPhish AI] Backend stopped.'
        }
        catch {
            Write-Host "[ERROR] Could not stop backend PID $($backendProcess.Id): $($_.Exception.Message)" -ForegroundColor Red
            $exitCode = 1
        }
    }
}

if ($exitCode -ne 0) {
    exit $exitCode
}
