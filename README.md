# 🏀 Playmaker

### ⬇️ [Download the latest version](https://github.com/JoaoGabrielGomes14/playmaker/releases/latest)

For **Windows**: download `Playmaker-Windows.exe`, open it and press Install.

**A basketball app for coaches.** Draw plays on a FIBA court, then watch them in 3D. Study footwork step by step, build dribble moves, and export everything as MP4 videos. It works offline and runs natively on **Windows, Fedora Linux and Android**. It is built with **Flutter** and a real-time 3D engine.

> 🎯 Three sections, one library: **Plays**, **Footwork** and **Ball Handling** share the same cards, slides, 3D views, sharing and video export.
> ⚡ The 3D views run at the screen's refresh rate: **165 fps** on a 165 Hz laptop screen, with ten players, fans, shadows, the energy wall and captions on.

<p align="center">
  <img src="media/plays-cinema.jpg" width="88%" alt="A play in the Cinema style, with the energy wall in front of the screener and a caption">
</p>

---

## 📑 Table of Contents

- [✨ What it does](#-what-it-does)
- [🖼 A tour in pictures](#-a-tour-in-pictures)
- [🚀 Install](#-install)
- [🏗 Architecture](#-architecture)
- [🧾 The data model](#-the-data-model)
- [🎬 From a drawing to a 3D picture](#-from-a-drawing-to-a-3d-picture)
- [🎨 Two 3D styles](#-two-3d-styles)
- [👟 Footwork and Ball Handling](#-footwork-and-ball-handling)
- [💬 Captions and the energy wall](#-captions-and-the-energy-wall)
- [📼 Video export](#-video-export)
- [⚡ Performance](#-performance)
- [🖥 Platforms and builds](#-platforms-and-builds)
- [🧪 Tests and tools](#-tests-and-tools)
- [📁 Project structure](#-project-structure)
- [➕ Extending Playmaker](#-extending-playmaker)
- [📝 Notes](#-notes)

---

## ✨ What it does

| | Section | What a coach does there |
|---|---|---|
| 📋 | **Plays** | Draws attackers, defenders, the ball, cones and a coach on a FIBA half or full court. Adds moves, dribbles, passes, screens, handoffs and shots, slide by slide. Watches the play in 2D, or in 3D from any of eight seats. |
| 👟 | **Footwork** | Studies 22 ready-made moves (post, counters, face-up, defence, stops, finishing) or builds new ones. Guides show the pivot foot, weight and each step. |
| 🤾 | **Ball Handling** | Builds dribble movements by tapping or drawing on the floor. Picks moves such as a crossover, between the legs, a spin or a euro step, and watches a player perform them. |

Shared by all three:

- 🗂 **One library**: cards with pictures, stars, search, tags, and folders that hold plays, footwork and ball handling together.
- 🎞 **Slides**: a strip with an always-visible ➕.
- 🎥 **3D**: in **Classic** or **Cinema** style.
- 📋 **Practice**: plans with a timer, a full-screen Present mode, a board for time-outs, and printing.
- 👕 **Teams and player mode**: real names on the court, and quizzes for the players.
- 🛟 **Safe**: a trash, and backups in one file.
- 📤 **Sharing**: as `.playmaker` / `.footwork` files or as **MP4 videos**.
- 💬 **Captions** per slide, and a 🧱 **energy wall** for screens. Both are options, off by default.
- 🌍 **Languages**: English, Portuguese, Chinese, German and Russian.
- 📴 **Offline**: no account. The internet is only used to look for a new version, which can be turned off.

---

## 🖼 A tour in pictures

<table>
  <tr>
    <td width="50%"><img src="media/library.jpg" alt="The library of plays"><br><sub>📚 <b>Library</b>: every play as a card, drawn from its first slide.</sub></td>
    <td width="50%"><img src="media/plays-editor.jpg" alt="The play editor"><br><sub>✏ <b>Editor</b>: FIBA court, tools on the left, slides along the bottom.</sub></td>
  </tr>
  <tr>
    <td><img src="media/plays-classic.jpg" alt="A play in the Classic 3D style"><br><sub>🎥 <b>Classic 3D</b>: bright and clear, with rings under each player.</sub></td>
    <td><img src="media/plays-cinema.jpg" alt="A play in the Cinema 3D style"><br><sub>🎬 <b>Cinema 3D</b>: captured motion, sculpted bodies, an arena under lamps.</sub></td>
  </tr>
  <tr>
    <td><img src="media/footwork-cinema.jpg" alt="Footwork close view"><br><sub>👟 <b>Footwork</b>: a close view with the pivot, steps and weight shown on the floor.</sub></td>
    <td><img src="media/ball-handling-cinema.jpg" alt="Ball Handling close view"><br><sub>🤾 <b>Ball Handling</b>: the movement's path is the floor of the view itself.</sub></td>
  </tr>
</table>

<p align="center"><img src="media/footwork-library.jpg" width="80%" alt="The Footwork library"><br><sub>👟 The Footwork library: 22 moves sorted by level and kind.</sub></p>

---

## 🚀 Install

The files are on the [latest release](https://github.com/JoaoGabrielGomes14/playmaker/releases/latest) page.

| Platform | How |
|---|---|
| 🪟 **Windows** | Double-click `Playmaker-Windows.exe`. If Windows shows *"Windows protected your PC"*, click **More info**, then **Run anyway**, then **Install**. No administrator password is needed. Saved plays are kept when you update. |
| 🐧 **Fedora** | `sudo dnf install ./Playmaker-Fedora.rpm`. It pulls in `openh264` for video. |
| 🤖 **Android** | Open `Playmaker-Android.apk` on the phone and allow the installation when Android asks. It works on any phone and keeps saved plays when you update. |

---

## 🏗 Architecture

Playmaker is a single Flutter app. Each of the three sections has its own **model and motion engine**, and all three share the **3D scene**, the **interface pieces**, **storage**, **sharing** and **video**.

### 🔄 The big picture

```mermaid
flowchart TB
  subgraph UI["🖥 Interface (Flutter widgets)"]
    LIB["main.dart<br/>library, theme"]
    ED["editor.dart<br/>Plays editor"]
    PR["practice.dart<br/>Footwork editor"]
    WS["workshop.dart<br/>Ball Handling editor"]
    SH["strip, caption, animate,<br/>film_dialog, shelf, cover"]
  end

  subgraph MOTION["🧠 Motion engines"]
    MOD["model.dart<br/>Play → Movie → TransitionPlan"]
    ACT["acting.dart<br/>Acting: bodies, steps, passes"]
    FW["footwork.dart<br/>Exercise → Study"]
    HD["handling.dart<br/>Routine → Motion"]
  end

  subgraph SCENE["🎥 3D scene (flutter_scene)"]
    AR["arena.dart<br/>Arena = Classic style"]
    CI["cinema.dart + performer.dart<br/>Cinema style"]
    ST["stands.dart<br/>fans"]
    CU["closeup.dart<br/>Closeup: Studio, Courtside"]
  end

  subgraph OUT["📤 Out of the app"]
    STO["storage.dart<br/>.playmaker / .footwork"]
    SHR["share.dart"]
    VID["video.dart + native/video<br/>H.264 MP4"]
  end

  LIB --> ED & PR & WS
  ED --> MOD --> ACT --> AR
  PR --> FW --> CU
  WS --> HD --> CU
  CU --> AR
  AR -. "style = cinema" .-> CI
  CI --> ST
  AR --> VID
  ED & PR & WS --> STO & SHR
  SH --- ED & PR & WS
```

### 🧱 Layers

| Layer | Files | Job | Never does |
|---|---|---|---|
| 📄 **Data** | `model.dart`, `footwork.dart`, `handling.dart` | Plain objects that read and write JSON | Draw anything |
| 🧠 **Motion** | `acting.dart`, `Movie` and `TransitionPlan` in `model.dart`, `Study`, `Motion` | Turns coach drawings into timed body motion | Change the coach's positions, paths or timing |
| 🎥 **Scene** | `arena.dart`, `cinema.dart`, `performer.dart`, `stands.dart`, `closeup.dart` | Builds meshes and materials once, poses them every frame | Read widgets or files |
| 🖥 **Interface** | `main.dart` and its `part` files | Library, editors, dialogs, playback | Compute motion |
| 📤 **Output** | `storage.dart`, `share.dart`, `video.dart`, `native/` | Files, sharing, MP4 encoding | Know which section made the content |

> ⚠ **Rule of the motion layer:** 3D never changes what the coach drew. Positions, paths, order and timing are the same as in 2D, and everyone arrives together. The tests check that the 3D ball equals the plan's ball exactly.

---

## 🧾 The data model

```mermaid
classDiagram
  direction LR
  class Play {
    String name
    bool full
    double rate
    Look look
    List~Stage~ slides
  }
  class Stage {
    List~Piece~ items
    List~Line~ lines
    double rate
    Caption caption
  }
  class Piece {
    String kind
    Offset pos
    double angle
  }
  class Line {
    String kind
    List~Offset~ points
  }
  class Look {
    String style
    bool fans
    bool wall
    String floor
  }
  class Caption {
    String text
  }
  class Exercise {
    List~Moment~ steps
  }
  class Moment {
    List~Shoe~ feet
  }
  class Routine {
    List~Part~ parts
  }
  Play "1" *-- "many" Stage
  Play *-- Look
  Stage *-- Piece
  Stage *-- Line
  Stage o-- Caption
  Exercise *-- Moment
  Moment o-- Caption
```

| Object | Holds |
|---|---|
| `Piece.kind` | Attack, Defense, Ball, Cone, Coach or Marker |
| `Line.kind` | Move, Dribble, Pass, Screen, Handoff or Shot |
| `Look.style` | empty for Classic, `cinema` for Cinema |

| Section | Saved as | Root object | One step |
|---|---|---|---|
| 📋 Plays | `.playmaker` | `Play` | `Stage` (a slide) |
| 👟 Footwork | `.footwork` | `Exercise` | `Moment` |
| 🤾 Ball Handling | `.playmaker` | `Routine` | `Part`, made of `Take`s |

> ✅ Every file version ever written still opens. Older plays open in the Classic style.

---

## 🎬 From a drawing to a 3D picture

```mermaid
sequenceDiagram
  autonumber
  participant C as 👤 Coach
  participant E as editor.dart
  participant M as Movie / TransitionPlan
  participant A as Acting
  participant S as Arena / Cinema
  participant G as 🎮 GPU
  C->>E: draws players and lines on a slide
  E->>M: Movie(play): one TransitionPlan per slide
  Note over M: tracks, passes, screens,<br/>everyone arrives together
  C->>E: Animate
  E->>A: Acting(play): steps, turns,<br/>passes, catches at 60 Hz
  A->>S: Arena.open(play): meshes and<br/>materials built once
  loop every screen refresh
    E->>S: paint(time, camera)
    S->>S: pose the bodies, ball, wall, fans
    S->>G: render the scene once
  end
```

What happens on each frame:

| Step | Where | Cost on an RTX 5060 laptop |
|---|---|---|
| 🦴 Pose bodies, joints and ball | `Arena._pose` | 0.03–0.3 ms |
| 👥 Move the fans | `_crowd.update` | under 0.01 ms (the GPU animates them) |
| 🎥 Send the scene to the GPU | `Scene.render` | 0.4–1.0 ms |
| 🖼 Draw everything else | Flutter raster thread | 1.1–1.8 ms |

---

## 🎨 Two 3D styles

```mermaid
flowchart LR
  P["Play + Acting<br/>(the same motion)"] --> C1["🎥 Classic<br/>Arena"]
  P --> C2["🎬 Cinema<br/>Cinema extends Arena"]
  C1 --> X1["simple shapes, rings,<br/>soft round shadows"]
  C2 --> X2["captured motion (motion.bin)<br/>sculpted figure (figure.bin)<br/>shadow map, bloom, MSAA,<br/>tone mapping, lamps, fans"]
```

| | 🎥 Classic | 🎬 Cinema |
|---|---|---|
| Bodies | Built from simple parts | One sculpted mesh with bone weights (`tool/sculpt.dart`) |
| Motion | Procedural steps and turns from `Acting` | `Acting` blended with captured movement (`Performer`, `tool/capture.dart`) |
| Light | Flat, bright | Lamps, image lighting, 4096 shadow map, ACES tone mapping, bloom, vignette |
| Default | ✅ Yes | Chosen per play or move |

Both styles show **the same moment of the same poses**, so switching is instant.

---

## 👟 Footwork and Ball Handling

Both sections use the same **close view** (`Closeup`): one or two players, a lens that follows them, guides drawn on the floor, and both 3D styles.

```mermaid
flowchart LR
  subgraph F["👟 Footwork"]
    L["lessons.dart / drills.dart<br/>22 moves"] --> EX["Exercise"] --> STU["Study<br/>(footwork.dart solver)"]
  end
  subgraph B["🤾 Ball Handling"]
    SK["skills.dart<br/>a Take per move"] --> RO["Routine"] --> MO["Motion<br/>(handling.dart)"]
  end
  STU --> STD["Studio"]
  MO --> CS["Courtside"]
  STD & CS --> CL["Closeup<br/>two styles, one lens"] --> AR["Arena / Cinema"]
```

- 🦶 **Footwork solver:** a planted foot never slides, a pivot turns on the ball of the foot, and a step brakes before taking weight.
- 🏀 **Ball Handling:** each move is one `Take` for the right hand, mirrored for the left. The floor of the view is the editor: tap it or draw a curve.

---

## 💬 Captions and the energy wall

Both are **options, off by default**. With them off, nothing about the app changes.

| Feature | How it works |
|---|---|
| 💬 **Captions** | A short line per slide, in Plays, Footwork and Ball Handling, in 2D, 3D and MP4. One painter (`caption.dart`) draws them everywhere, in heavy condensed capitals with an optional second line in the accent colour. A long caption **never changes timing by itself**: the dialog offers to hold the end of the slide, and only an accepted hold adds time. |
| 🧱 **Energy wall** | A clear glass pane in front of a screener (`assets/wall.fmat`). It rises as the screen is set, stays while it holds, and fades as the screener leaves. It never hides players or the ball. |

---

## 📼 Video export

```mermaid
sequenceDiagram
  participant U as 👤 Coach
  participant D as film_dialog.dart
  participant SC as Scenes (video.dart)
  participant I as encoder isolate
  participant N as native encoder
  U->>D: Share → animation, seat, style, captions?
  D->>SC: prepare(): open the scene for film
  loop each frame at 30 fps
    SC->>SC: draw(t) at its exact time
    SC->>I: RGBA pixels
    I->>N: encode H.264
  end
  N-->>U: MP4, then the system share sheet
```

| Platform | Encoder |
|---|---|
| 🪟 Windows | Media Foundation (`native/video/windows.cc`) |
| 🤖 Android | MediaCodec and MediaMuxer |
| 🐧 Fedora | Cisco's OpenH264 from Fedora's repository (`native/video/linux.cc`), which keeps Cisco's patent cover |

The video is 1920 × 1080 for 3D and full court, 1152 × 1080 for half court, at 30 frames a second.

---

## ⚡ Performance

### 📈 Before and after 2.7.1 (frames per second, installed app, 165 Hz screen)

```mermaid
xychart-beta
  title "Frames per second: 2.7.0 (bars) and 2.7.1 (line)"
  x-axis ["Footwork Classic", "Footwork Cinema", "Ball H. Classic", "Ball H. Cinema", "Plays Classic", "Plays Cinema"]
  y-axis "fps" 0 --> 180
  bar [6, 2, 5, 2, 75, 57]
  line [165, 165, 165, 166, 166, 165]
```

The Plays Cinema measurement had 10 players, fans, shadows, the energy wall and captions on. In 7 seconds it had **22 stutters before and 0 after**.

### 🔍 What was wrong

```mermaid
flowchart LR
  A["light() set a floor material<br/>on every frame"] --> B["the scene saw a change<br/>and asked for a repaint"]
  B --> C["...in the middle of<br/>Flutter's paint"]
  C --> D["the view was queued<br/>once more every frame:<br/>1, 2, 3 … 59 paints"]
  D --> E["💥 2–6 fps,<br/>memory up to 6.8 GB"]
  F["no GPU preference"] --> G["Windows chose the<br/>integrated Intel graphics"]
  G --> E
```

| Fix | Where |
|---|---|
| 💡 `light()` changes the material only when the light changes | `arena.dart` |
| 🛡 `Redraw` moves a repaint request made during a frame to the frame's end, so this can never compound again | `arena.dart`, tested by `test/redraw_test.dart` |
| 🎮 The app asks Windows for the high-performance GPU (DXGI preference plus the NVIDIA and AMD exports), so it works after a normal install | `windows/runner/main.cpp` |
| 📱 Android keeps the engine's limit of one GPU frame in flight | `arena.dart` |

### 🧮 What Cinema costs the GPU (RTX 5060 laptop, full scene at 165 fps)

```mermaid
xychart-beta
  title "RTX busy (%) with one feature switched off"
  x-axis ["all on", "fans", "MSAA", "bloom", "lighting", "grading", "wall", "shadows"]
  y-axis "% busy" 0 --> 50
  bar [38, 25, 28, 29, 30, 32, 33, 37]
```

Every feature stays on. Even with all of them on, the GPU is busy only about 40% of the time.

### 📏 Measure it yourself

The installed app writes a frame log when asked:

```powershell
$env:PLAYMAKER_FRAMES = "$env:TEMP\frames.log"     # optional: $env:PLAYMAKER_OFF = "fans"
& "$env:LOCALAPPDATA\Programs\Playmaker\playmaker.exe"
# play a 3D view for a few seconds, close the app, then:
python tool/frames.py "$env:TEMP\frames.log"
```

```text
165 fps; frame interval ms: average 6.0, median 6.1, 99th 7.8, slowest 8.4; stutters 0
per shown frame: 1.1 UI frames, 1.1 3D paints
UI thread build 2.00 ms (3D view 1.30: bodies 0.28, fans 0.00, scene to GPU 1.01 …); raster 1.15 ms
```

> ✅ **"3D paints" per shown frame must stay close to 1.** That number is the one that exposed the bug.

---

## 🖥 Platforms and builds

| Target | Command | Output |
|---|---|---|
| 🪟 Windows installer | double-click `Build-Windows.cmd` (runs `native/windows.ps1`) | `Playmaker-Setup.exe` in the project folder and on the Desktop: a per-user installer with no admin prompt |
| 🐧 Fedora RPM | `native/fedora.sh` | `dist/native/playmaker-<version>.rpm` |
| 🤖 Android | `sh native/android.sh` on the machine that holds the signing key | `dist/android/Playmaker-<version>.apk` and `-phone.apk` |
| 🧪 Debug-signed test APK | `PLAYMAKER_TEST_SIGNING=1 flutter build apk --release` | a test build, never for sharing |

The first Windows build installs the free tools it needs, shows one administrator prompt for Visual Studio, and asks you to turn on Developer Mode in Settings. Smart App Control blocks Flutter's build tools, so turn it off first.

```mermaid
flowchart LR
  SRC["📦 one Flutter code base"] --> W["🪟 Windows<br/>Impeller via ANGLE / D3D11<br/>Media Foundation"]
  SRC --> L["🐧 Fedora<br/>GTK runner<br/>OpenH264"]
  SRC --> AN["🤖 Android<br/>Impeller on Vulkan<br/>MediaCodec"]
```

> 🔐 Signing material is never in git. The Android build stops if the key is missing, instead of quietly signing with something else.

---

## 🧪 Tests and tools

```bash
flutter analyze lib test tool
flutter test            # 273 tests
```

| Test file | Checks |
|---|---|
| `motion_test`, `acting_test` | 3D follows the plan exactly; no whip turns, flung hands or sliding feet |
| `footwork_test`, `technique_test`, `drills_test` | Planted feet stay planted; every ready-made move is valid |
| `handling_test` | Every Ball Handling move and ready-made movement |
| `caption_test`, `redraw_test` | Captions, holds, and one paint per frame |
| `storage_test`, `order_test`, `play_library_test` | Files, every old version, library order |
| `interface_test`, `practice_test`, `workshop_test`, `film_dialog_test` | The editors and dialogs |

| Tool | What it makes |
|---|---|
| `tool/still.dart` | Still 3D frames of a play from a job file |
| `tool/moves.dart`, `tool/feet.dart` | Close-up frames in either style |
| `tool/films.dart` | One MP4 per section |
| `tool/covers.dart` | The packaged card pictures |
| `tool/performance.dart` | Frame rates of each scene |
| `tool/frames.py` | Reads the installed app's frame log |
| `tool/capture.dart`, `tool/sculpt.dart` | Build `motion.bin` and `figure.bin` for Cinema |

---

## 📁 Project structure

```text
playmaker/
├── 📂 lib/
│   ├── main.dart            🏠 app, theme, library (+ its part files below)
│   ├── editor.dart          ✏ Plays editor and playback
│   ├── practice.dart        👟 Footwork library and editor
│   ├── workshop.dart        🤾 Ball Handling library and editor
│   ├── strip.dart · caption.dart · animate.dart · film_dialog.dart · shelf.dart · cover.dart
│   ├── model.dart           📄 Play, Stage, Piece, Line, Look, Movie, TransitionPlan
│   ├── acting.dart          🧠 bodies, steps, passes and catches
│   ├── arena.dart           🎥 the 3D scene and the Classic style
│   ├── cinema.dart · performer.dart · stands.dart   🎬 Cinema style and fans
│   ├── closeup.dart · studio.dart · court_side.dart 🔎 close views
│   ├── footwork.dart · lessons.dart · drills.dart   👟 solver and moves
│   ├── handling.dart · skills.dart                  🤾 engine and moves
│   ├── storage.dart · share.dart · video.dart       📤 files, sharing, MP4
│   ├── language.dart · phrases.dart · words.dart    🌍 translations
│   └── bench.dart           ⚡ opt-in frame log
├── 📂 assets/               fonts, materials (*.fmat), motion.bin, figure.bin, pictures
├── 📂 plays/                🏀 ten coaching plays to import
├── 📂 native/               installers, RPM spec, Android build, video encoders
├── 📂 test/                 🧪 273 tests
├── 📂 tool/                 🛠 renderers, benchmarks, asset builders
├── 📂 media/                🖼 the pictures in this README
├── SPEC.md · PROGRESS.md · DECISIONS.md · AGENTS.md
└── windows/ · linux/ · android/   platform runners
```

---

## ➕ Extending Playmaker

**Add a Ball Handling move:**

1. In `lib/skills.dart`, write one `Take` for the **right hand**; the left hand is mirrored.
2. Add it to the `catalogue`.
3. Add its name to `lib/words.dart` for each language.
4. Run `flutter test test/handling_test.dart`, which checks every move.

**Add a Footwork move:** write its `Moment`s in `lib/lessons.dart` (or `drills.dart`), then run `flutter test test/footwork_test.dart`.

**Add a coaching play:** draw it in the app, share it as a `.playmaker` file and put it in `plays/`.

---

## 📝 Notes

- 📜 `SPEC.md` holds every brief word for word, `PROGRESS.md` what has been tested, and `DECISIONS.md` why things are built this way.
- 🔤 Fonts: Figtree and Bricolage Grotesque (SIL OFL). Icons: a subset of Lucide (ISC). Their licences ship in `assets/`.
- 🪪 The Windows installer is not code-signed, so SmartScreen shows a warning the first time.
- 🤝 Built with Flutter 3.50 and flutter_scene 0.25.
