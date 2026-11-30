# CLAUDE.md

## Dev server

Hooks in `.claude/settings.json` manage the FastAPI server. `SessionStart` runs `.claude/start-dev.ps1`, which starts the database and the server. `SessionEnd` runs `.claude/stop-dev.ps1`, which stops the server. Don't start or stop them by hand.

- The server's output, including the SQL echo, goes to `.claude/dev-server.log`. Read that file for the `SELECT`s.
- If the hook reports a failure (usually Docker Desktop being closed), tell George before doing anything that needs the server.
