Read SPEC.md, PROGRESS.md, DECISIONS.md and recent git log at session start.
Run app and tests to establish state before changing anything.
Finish one piece, test, update PROGRESS.md and commit immediately. Tick only tested work.
Keep these files concise and current. No other documentation. Change SPEC only for user changes.
In this sandbox export GIT_DIR="$PWD/.history" GIT_WORK_TREE="$PWD" before git commands if .history exists.
In normal clones use standard git.
Run by opening app/index.html directly. On Fedora run python3 tests/firefox.py for offline UI tests and screenshots (Firefox and ImageMagick).
Install browser tests with npm install --no-save playwright@1.56.1 and npx playwright install chromium.
Test with node --test tests/*.test.js and node tests/ui.cjs (Playwright).
Build with python3 build.py (Python 3 and OpenSSL), then python3 tests/packages.py.
app contains the shared UI and metre-based engine. tests contains behavioral checks.
Keep signing material private and preserve it for updates.
GitHub Actions uses temporary Android keys unless PLAYMAKER_SIGNING contains a base64 tar.gz
of key.pem and cert.der from .signing. Store only as a private GitHub Actions secret.
The Android activity is emitted by packaging/activity.py and dex.py. Test on a real WebView.
