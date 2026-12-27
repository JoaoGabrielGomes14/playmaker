Build a complete basketball play-designer app for coaches. It must run on Windows as an installable desktop app and on Android as an installable APK, for both phones and tablets. Do the whole project end to end, not a prototype or a mockup.

Think thoroughly before writing code. Choose the stack yourself, and plan the data model, drawing system and animation system first, because everything depends on them. Don't stop to ask me questions: make sensible decisions and record them. Make no mistakes: test your work as you go and fix what you find.

My development machine runs Fedora KDE and I use GitHub. Work out how to produce both the Windows installer and the APK from that setup.

WORKING ACROSS SESSIONS
This may not be finished in one session, and a new session will remember nothing from this one. Before writing any code, set up git if needed and create these files in the repository:
- SPEC.md: this entire prompt, word for word. It is the source of truth for what the app must do. Do not shorten or reinterpret it. Only change it if I change a requirement.
- PROGRESS.md: a checklist covering every requirement in SPEC.md, followed by what is being worked on, known problems and the exact next step. Only tick an item after testing that it works.
- DECISIONS.md: each important decision, with the reason in one or two sentences and any alternative you rejected. Include anything you tried that failed, so it isn't tried again.
- AGENTS.md: under 60 lines. The commands to run, test and build the app, a few lines on how the project is organized, any traps that are not obvious from the code, and the session rules below.
- CLAUDE.md: only the line @AGENTS.md, so there is one set of instructions and no duplication.

Session rules:
- At the start of a session, read SPEC.md, PROGRESS.md, DECISIONS.md and the recent git history, then run the app and tests to confirm the current state before changing anything.
- Work on one piece at a time. When it works, update PROGRESS.md and commit. I could run out of usage at any moment, so never leave a lot of work uncommitted or PROGRESS.md out of date.
- Keep these files short and accurate. Replace outdated information instead of adding to it, and don't create other documentation files.

Setting up these files is not a stopping point. Continue straight into building the app and keep going until it is finished.

RESEARCH FIRST
Look up the official FIBA court dimensions and markings, and the FIBA coaching standard for play diagrams. Use them as the main reference for the court, players and line symbols. If something I describe below conflicts with the FIBA standard, follow FIBA and tell me what you changed.

COURT
- Top-down view of a FIBA court, to scale, with every line, the hoops and the backboards.
- Full court or half court option.

PLAYERS AND OBJECTS
- Attackers are numbered circles.
- Defenders are circles with open, curved arms, as in normal coaching diagrams. Their arms face a direction, so defenders can be rotated.
- The user can place any number of attackers and defenders, from 1 upwards, with no fixed limit.
- The user can also place the ball, cones and the other usual coaching objects.
- A player can have the ball, and the ball then moves with them.
- Placing, moving, deleting and renumbering a player must be obvious without instructions, using both mouse and touch.
- The user can change the color of players and the color and style of their numbers. Changing the shape of players should also be possible, but can be a less prominent option.

DRAWING ACTIONS
Each slide can contain action lines. Every line has a start and an end. The types are:
- Movement without the ball: solid line
- Dribble: squiggly line
- Pass: dashed line
- Screen: line ending in a thicker perpendicular bar
- Handoff: I believe it is marked with a star or similar; check the FIBA standard
- Shot: check the FIBA standard

By default, the user draws a line by pressing several points, and the app fits a smooth curve through them, like a spline in SolidWorks or another CAD program. Two points give a straight line. The user can also choose to make a line straight or curved, and can edit its points after drawing it. Squiggly and dashed lines must look clean along curves too.

SLIDES
- A play is made of slides, like PowerPoint, each showing one stage of the play.
- The actions drawn on a slide describe what happens between that slide and the next one. A new slide should start with everyone where the previous slide's actions left them.
- Slides can be added, deleted, duplicated and reordered.
- A slide can optionally have a name and a description. These are hidden by default so the screen stays clean, and only appear if the user adds them.

ANIMATION (THE MOST IMPORTANT PART)
- The user can play the whole play as a smooth animation in which players and the ball follow the drawn paths, including the curves.
- Everything that happens between two slides happens AT THE SAME TIME. Most apps move player 1, then player 2. This app must not do that.
- All players moving between two slides start together and arrive together. Each one's speed depends on the length of their path: if player A's path is twice as long as player B's, player A moves twice as fast.
- Movement along a curve must have an even speed, without speeding up or slowing down around the points the user placed.
- Handle combined actions properly, such as a pass to a player who is still moving, or a player who dribbles and then passes in the same slide. The ball must never jump or arrive where the receiver isn't.
- The user can change the speed of the whole animation, and also the speed of each individual transition between slides.

MENU AND SAVING
- The app opens on a menu of saved plays, not directly in the editor. No accounts or login.
- Each play has a name and a description.
- The user can create, open, rename and delete plays, and move freely between them.
- Everything saves automatically. Leaving or closing the app, including Android killing it in the background, must never lose progress.

MOVING PLAYS BETWEEN DEVICES
The person using this will mostly create plays on a PC and then want to view them on a phone or tablet. Figure out the best way for them to do that. The user is a coach, not a technical person, so it must be simple and reliable. A play must look and animate the same on both devices.

DESIGN
The interface must be intuitive, clean and modern. It should work properly with a mouse on a large screen and with fingers on a small phone, rather than being one layout stretched to fit both. Common actions should be immediately visible and advanced options out of the way.

BEFORE YOU SAY IT IS DONE
- Run the app and look at it in screenshots at desktop, tablet and phone sizes. Fix anything ugly, cramped or broken.
- Create a real play with at least 5 attackers, 5 defenders and 4 slides, using every action type, and check its animation at several points in time.
- Write automated tests for the animation timing: simultaneous start and arrival, speed proportional to path length, and even speed along curves.
- Test saving, reopening, and moving a play between devices.
- Build the Windows installer and the APK.
- Go through SPEC.md one requirement at a time and confirm each is actually implemented.

At the end, tell me how to install it on Windows and Android, the main decisions you made, and honestly what you could not test or what is unfinished.

REVISED REQUIREMENTS — These take precedence over the original request above.

Rebuild Playmaker as a real native app for Fedora, Windows and Android, with a new interface based on my existing app Alcove.

Alcove's source code is at: /home/joao/Desktop/Discord Project

Read AGENTS.md, SPEC.md, PROGRESS.md and DECISIONS.md first. My requirements have changed, and this message takes priority over anything in those files that conflicts with it. Before coding, update SPEC.md with the new requirements, record the change of stack in DECISIONS.md, and set every item in PROGRESS.md back to unverified, because the new app must be tested from scratch.

Think thoroughly, make no mistakes, and don't stop to ask me questions unless you are truly blocked.

NATIVE APP
- Use Flutter, with release builds compiled ahead of time to native machine code.
- The final app must contain no HTML, JavaScript, WebView, Electron, Tauri, browser window, local web server or Python. This applies to all three platforms.
- It must work fully offline. It must never need Wi-Fi, an account or a server.
- Fedora KDE: an installable package that adds the app to the application launcher and opens it in its own window.
- Windows: a proper installer that installs a real executable. It must not depend on Edge or any other browser.
- Android: a signed release APK for phones and tablets.
- It must start quickly, and drawing, dragging and animation must stay smooth, including on a mid-range Android phone.

TOOLCHAIN
Check first that you have network access and can get the Flutter and Android SDKs. If something is missing, install it or request the permission you need. If you are still blocked, stop and tell me exactly what to run or enable. Do not work around a missing tool by switching to web technology, another stack or a homemade package builder.

A Windows build of a Flutter app needs a Windows machine, so set up GitHub Actions to build the Windows installer. If you cannot push or run the workflow yourself, give me the exact steps. Never describe a build as working if it has not run.

WHAT TO KEEP
The current web version is a reference for behavior, not code to wrap or embed. Keep what it got right: the FIBA court research, the diagram symbols, the animation rules, the example plays and the test cases. Reimplement them natively. Every requirement in SPEC.md still applies unless this message changes it.

The most important one is still the animation: everyone moving between two slides starts together and arrives together, each at a constant speed that matches the length of their path.

Once the native version covers everything the web version did, remove the web version and its build scripts from the project. It will remain in the git history.

INTERFACE
Playmaker must look and feel like it belongs to the same family as Alcove.
- Before designing anything, study Alcove's source code. If it can be run, run it and look at its real screens. Do not modify Alcove.
- Work out its visual language: colors, typography, spacing, corner shapes, surfaces, icons, buttons, menus, dialogs, animations, and light or dark themes. Write a short summary in DECISIONS.md.
- Apply that language to every screen of Playmaker: the menu of plays, the editor, the slides, the playback controls and all dialogs.
- Match the style, not the layout. Playmaker is a drawing tool, so the court should be the center of the editor, with tools easy to reach.
- Design properly for each device: mouse and keyboard on a computer, fingers on a phone or tablet.
- The court, players and lines must stay easy to read. Clarity comes before decoration.

SHOW ME THE RESULT
- As soon as the menu and editor have their real design, take screenshots of the actual running app, place them next to Alcove's in a comparison, show them to me, and continue working.
- Look at every screenshot yourself and fix anything that is ugly, cramped, inconsistent or unlike Alcove.
- At the end, show me final screenshots of the main screens at desktop, tablet and phone sizes.

WORKING METHOD
Follow the session rules in AGENTS.md: one piece at a time, test it, update PROGRESS.md and commit. Update AGENTS.md with the new commands and remove what is outdated. Commit to the real git repository. If .git is read-only, request permission instead of creating a separate history.

BEFORE YOU SAY IT IS DONE
- Build the release version for Fedora, install it, open it from the launcher and use it.
- Build the release APK. Test it on an Android emulator or connected device if possible, including closing the app from the background and reopening it without losing work.
- Run the Windows build and confirm it produces an installer.
- Rerun the animation timing tests against the native code: simultaneous start and arrival, speed proportional to path length, and even speed along curves.
- Test saving, reopening, and moving a play between devices.
- Confirm that no web technology is left in any of the packages.
- Go through SPEC.md one requirement at a time and confirm each is actually implemented.

At the end, tell me how to install and run it on Fedora, Windows and Android, and state honestly what you could not test or what is unfinished.

TOOLCHAIN FOLLOW-UP

The environment is ready. Flutter is in ~/development/flutter, Java 21 is in ~/development/jdk-21 and Flutter is configured to use it, the Linux build tools are installed, network access is on, and you can now ask me for permissions.

Verify this first. Then install the Android command-line tools, SDK and an emulator in ~/Android/Sdk, without Android Studio. Set JAVA_HOME to ~/development/jdk-21 when running the Android tools. When the Android licenses need accepting, give me the command to run myself. For .git writes, request my approval.

Then continue with the full native rebuild exactly as I described, starting with the SPEC.md updates. Do not stop again unless you are truly blocked.

PRIMARY PHONE TARGET

The phone you should be targetting at bes t is the Redmi Note 12 Pro+ 5G

HANDOVER REQUIREMENTS (restated by the user, all must hold)
- A real native app for Fedora KDE, Windows and Android, built with Flutter and compiled ahead of time to machine code.
- The finished app contains no HTML, JavaScript, WebView, Electron, Tauri, browser window, local web server or Python. The original web version is only a reference for behavior. Remove it once the native app covers everything it did.
- It works fully offline, with no account or server.
- Fedora gets an installable package that opens from the application launcher. Windows gets a proper installer with a real executable that does not depend on a browser. Android gets a signed release APK for phones and tablets.
- Everything moving between two slides moves at the same time: all players start together and arrive together, each at a constant speed that matches the length of their path.
- The interface looks and feels like it belongs to the same family as Alcove, located at "/home/joao/Desktop/Discord Project". Study its code and real screens, but do not modify it. Match its style, not its layout: the court is the center of the editor.
- Drawing, dragging and animation stay smooth, including on a mid-range Android phone.
- The phone model to target is the Redmi Note 12 Pro+ 5G.
