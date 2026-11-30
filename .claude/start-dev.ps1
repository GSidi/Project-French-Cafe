# SessionStart hook: starts the database and the FastAPI dev server.
# Always exits 0, so a failure here never blocks the Claude Code session.

$root    = Split-Path -Parent $PSScriptRoot
$backend = Join-Path $root 'backend'

function Report($message) {
    @{ systemMessage = $message } | ConvertTo-Json -Compress
    exit 0
}

function Test-Health {
    try {
        $r = Invoke-WebRequest -Uri 'http://127.0.0.1:8000/health' -UseBasicParsing -TimeoutSec 3
        return $r.StatusCode -eq 200
    } catch {
        return $false
    }
}

function Test-Port8000 {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $client.Connect('127.0.0.1', 8000)
        return $true
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}

# Database first: /health hangs or fails without it.
Set-Location $root
docker info *> $null
if ($LASTEXITCODE -ne 0) {
    Report 'Docker Desktop is not running. Open it, wait until it says Engine running, then restart this session or ask Claude to run .claude/start-dev.ps1'
}
docker compose up -d *> $null
if ($LASTEXITCODE -ne 0) {
    Report 'Dev server NOT started: Docker is running, but docker compose failed.'
}

if (Test-Health) {
    Report 'Dev server already running on http://localhost:8000'
}
if (Test-Port8000) {
    Report 'Dev server NOT started: port 8000 is in use, but /health is not OK.'
}

# Detached and hidden, so it keeps running after this hook exits.
# Output goes through cmd so stdout (SQL echo) and stderr (uvicorn) share one log.
$env:PYTHONUNBUFFERED = '1'
Start-Process -FilePath 'cmd.exe' -WorkingDirectory $backend -WindowStyle Hidden -ArgumentList @(
    '/c', '.venv\Scripts\python.exe -m uvicorn app.main:app --reload > ..\.claude\dev-server.log 2>&1'
)

for ($i = 0; $i -lt 20; $i++) {
    if (Test-Health) {
        Report 'Dev server running on http://localhost:8000 (log: .claude/dev-server.log)'
    }
    Start-Sleep -Seconds 1
}

Report 'Dev server did not answer /health within 20s. Check .claude/dev-server.log'
