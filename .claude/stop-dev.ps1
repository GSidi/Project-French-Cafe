# SessionEnd hook: stops the FastAPI dev server started by start-dev.ps1.
# Only the server is stopped. Docker and the database are left alone.

$targets = Get-CimInstance Win32_Process -Filter "Name='cmd.exe' OR Name='python.exe'" |
    Where-Object { $_.CommandLine -match 'uvicorn app\.main:app' }

foreach ($process in $targets) {
    # /T also stops the child processes --reload creates.
    taskkill /PID $process.ProcessId /T /F *> $null
}

exit 0
