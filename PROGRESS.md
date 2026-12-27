# Verification
- [x] Git and five session files, incremental updates and commits
- [x] Research FIBA dimensions, markings and WABC symbols, record differences and design before code
- [x] Scaled half/full courts with all markings, rims and boards
- [x] Unlimited numbered attackers and directional defenders with rotation, placement, drag, delete and renumber via mouse and touch
- [x] Fill, number style/color, shape, cones, other equipment, loose and owned ball
- [x] Move, dribble, pass, screen, handoff and shot symbols on straight and curved lines
- [x] Tap-through splines, two-point straight, switch modes and edit points
- [x] Add with inherited positions, delete, duplicate, reorder and optional hidden notes
- [x] Whole play, simultaneous timing, proportional and uniform arc speed automated tests
- [x] Moving catches, dribble then pass, possession continuity and both speed controls
- [x] Offline library opens first, create/open/rename/describe/delete/switch
- [x] Autosave, restart, recover pending routes and reopen in Firefox
- [ ] Android process kill and restore
- [x] Export and import between two browser profiles, compare playback at 3450 ms
- [ ] Native cross-device transfer
- [x] Responsive desktop, tablet and phone screenshots and usability fixes
- [x] Real 5v5 play, four slides, all actions and multiple times inspected
- [x] Fedora builds both packages. ZIP contents, Android signature and structural checks pass.
- [ ] Execute GitHub builds and verify with Android SDK
- [ ] Native installation and runtime on Windows, Android phone and tablet
- [x] Reviewed SPEC against tests and implementation. Unverified platform checks remain open.

Current — 11 Node tests, synthetic Firefox touch and mouse scenarios, desktop, tablet and phone screenshots and package checks passed.
Problems — read-only .git (use .history), offline shell, no remote, Windows host or Android SDK. Playwright launch denied by socket sandbox.
Next — run .github/workflows/build.yml in a connected repository. Verify native launch, Android process kill and document transfer on the target devices. Keep .signing for updates.
