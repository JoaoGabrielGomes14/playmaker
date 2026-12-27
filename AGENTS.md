Read SPEC.md, PROGRESS.md, DECISIONS.md and recent git log at session start.
Run app and tests to establish state before changing anything.
Finish one piece, test, update PROGRESS.md and commit immediately. Tick only tested work.
Keep these files concise and current. No other documentation. Change SPEC only for user changes.
In this sandbox export GIT_DIR="$PWD/.history" GIT_WORK_TREE="$PWD" before git commands if .history exists.
In normal clones use standard git.
Run python3 -m http.server 8080 --directory app then open http://localhost:8080
Test with node --test tests/*.test.js and node tests/ui.cjs (Playwright).
Build with python3 build.py (Python 3 and OpenSSL).
app contains the shared UI and metre-based engine. tests contains behavioral checks.
Keep signing material private and preserve it for updates.
