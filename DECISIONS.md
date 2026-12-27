# Design
- Use local HTML, SVG and JS in Edge app mode and Android WebView for identical touch geometry and offline playback. Two separate native renderers would risk drift.
- Store versioned JSON with ordered slides, stable object IDs, positions in metres, ball owner, action anchors, target IDs and speed. Export one play per file instead of requiring a server or login.
- Interpolate Catmull–Rom through taps and resample by accumulated distance for zigzags and playback. Equal time per segment causes speed changes.
- Use one normalized transition clock and build all player routes before resolving ball flights. A moving passer releases partway through and a receiver is sampled at catch time, avoiding stale coordinates.
- [FIBA Rule 2](https://assets.fiba.basketball/image/upload/documents-corporate-fiba-official-rules-2024-v10a.pdf#page=6) governs the 28 × 15 m floor and 5 cm lines. [WABC glossary](https://assets.fiba.basketball/image/upload/documents-corporate-wabc-coaches-manual-eng.pdf#page=15) uses dotted pass and shot arrows, zigzag dribbles and crossed handoffs. Combine x numbers and direction with the requested colored markers and arms, and show a small ball for possession.
- git init failed on the protected empty .git, so use .history as Git directory here. No prior history existed. DNS failed for npm and Android SDK, JDK compiler and NSIS are absent, so prefer offline packaging.
- Uniform Catmull–Rom failed the clustered-knot speed test. Switched to chord-scaled Hermite tangents with an arc-length table.
- Preload six editable examples in a new library to teach diagramming. Save synchronously on completed edits and import into a fresh ID so transfers cannot overwrite existing plays.
