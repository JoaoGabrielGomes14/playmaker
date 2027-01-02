WHAT HOLDS TODAY

The user's briefs follow below, word for word, in the order they came. Where two differ, the later one wins. This list says what that means now.
- One native, offline Flutter app for Fedora, Windows and Android with three sections in one library: Plays, Footwork and Ball Handling. They look and work alike: the same cards with pictures, slides with a plus that is always in sight, sharing, video dialog and files.
- Two 3D styles, Classic and Cinema, in all three sections with the same switch. Classic is the default, and older files open in it.
- Plays and movements travel as .playmaker files, footwork moves as .footwork files. Every version of either still opens.
- In Ball Handling the floor of the main view is the editor: tap it or draw a curve. There is no separate map.
- The separation rules of the parallel branches (work only on this branch, keep Footwork apart, leave plays as they are) ended with the last brief, which unified them. "Never force push", private signing material and never touching Alcove still hold.
- The Windows installer is one file, Playmaker-Setup.exe, made by double-clicking Build-Windows.cmd on a Windows PC. It needs no administrator password, terminal, internet or other installation, adds Desktop and Start menu icons, opens .playmaker and .footwork files, keeps saved work on update and asks before deleting it on uninstall. It is never put in git. The GitHub workflow is tried for each beta; Build-Windows.cmd is the fallback.
- main is the last version the user approved. Nothing is merged into it until they write "approve" and the version number. Every version and feature has its own branch, betas are pre-releases of a separate app, Playmaker Beta, and no branch is deleted without asking (THE CLUB BRIEF, 31 December 2026). On 1 January 2027 the user approved everything up to 4.0 in one go: a commit BACKUP on main, then the merge with all its commits, and out of beta.
- The clubs feature (27. Club packs, 29. Shared club library) was removed at the user's wish on 1 January 2027, because it was strange and did not work. Never build it again in any form: no club screens, shared folders, packs or online version. Teams and player mode stay. A folder holds plays, footwork and ball handling, with a clear button to add them.
- Sharing by QR code (THE QR BRIEF, 1 January 2027) goes from screen to camera only. It never uses a network and adds no permission but the camera, asked for when Scan is pressed.
- The GitHub repository is public by the user's choice (30 December 2026, confirmed again for 2.7.0 although the finish brief asked to check it was private), so signing material and secrets must never enter it.
- The energy wall on screens and on-screen captions are options, off by default; nothing else about default behaviour changes. The better animations are the new default. Speed work must not change the picture (30 December 2026).
- Speed is measured in the installed release on the real GPU and never bought with lower quality; Cinema matches the screen's refresh rate on a capable PC. A large README explains the architecture with diagrams and pictures (30 December 2026).
- The coach's positions, paths, order and timing never change in 3D, and everyone arrives together. The timing of a slide changes only when the coach accepts a held end for a long caption.

THE FIRST BRIEF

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

ARMS, FLOORS, VIDEO AND 3D (added by the user, these win over older requirements and the FIBA standard)

Playmaker works very well and I like the style. Now add the features below. Keep the current look and everything that already works.

Read SPEC.md, PROGRESS.md and DECISIONS.md, then add these requirements to SPEC.md and PROGRESS.md. Where they conflict with older requirements or with the FIBA standard, these win. Work on a new git branch. Think thoroughly, make no mistakes, and only stop if you are truly blocked.

Do the parts in order. Test, update PROGRESS.md and commit after each one.

PART 1: ARMS
- Attackers also get arms, in the same style as the defenders' arms. They can be rotated in the same way.
- Arms can be turned on or off, separately for attackers and defenders. Both are on by default.
- The app settings hold the default for new plays, and each play's own settings can change it for that play.

PART 2: COURT FLOOR
- The user can change the floor of the court. The default stays exactly as it is now.
- Include a ready-to-use wooden floor, like the brown wood of real FIBA courts. Find a suitable image that is free to use and redistribute, or create one. Record its source and license in DECISIONS.md. It must be inside the app and work offline.
- The user can also choose any image from their device as the floor.
- The app settings hold the default floor for new plays. Each play's own settings can change its floor, including plays that already exist. Changing the default must not alter existing plays.
- Lines, players and actions must stay easy to read on any floor. Images must not be stretched out of shape.
- The floor and arm settings travel with a shared play, including a custom image, so it looks the same on the other device. Plays made with the current version must still open correctly.

PART 3: SHARE MENU AND MP4
- Pressing Share offers two choices: "Share play", the normal .playmaker file exactly as now, and "Share animation", an MP4 video.
- Share animation then offers a clearly labeled button for each version: the basic 2D animation and the 3D animation. Add the 3D button once Part 4 works, not as a button that does nothing.
- The video shows the whole play with its own colors, floor, arms and speeds. Render it frame by frame at exact times, not by recording the screen, so it is smooth even on a slow device.
- The MP4 must be sharp and play in ordinary phone and computer video players and chat apps.
- Show progress while it is being made and allow cancelling. The app must not freeze.
- On the phone, open the normal Android share menu. On a computer, let the user save the file.
- It must work offline on Fedora, Windows and Android, without the user installing anything else. Check which video encoders are really available on each platform, including Fedora's codec limits and the encoder's license, and record the choice in DECISIONS.md.

PART 4: 3D ANIMATION
The user makes any play, presses an "Animate" button that is easy to find in the editor, and watches it acted out by simple 3D characters, from an angle they choose.

Any play:
- Generate the 3D animation from the play's own data. Nothing is pre-made or tied to the example plays.
- It must work with any number of players, slides and objects, any path shape, any combination of actions, and both full and half court. Edits appear the next time Animate is pressed.
- Use the same timing and path calculations as the 2D animation, not a second version. At any moment, every player and the ball are at the same court position in 2D and 3D. Everyone still starts together and arrives together.

Court and characters:
- A 3D FIBA court to scale, with all lines, correct hoops, and the floor chosen for the play.
- Simple stylized mannequins with a head, body, arms and legs, made from basic shapes and animated in code. They use the play's colors and numbers. Attackers and defenders are easy to tell apart. The arms setting only affects the 2D symbols; 3D characters always have arms.
- Running matches the player's real speed, without sliding feet, and players turn smoothly to face where they are going.
- Dribbling keeps the bouncing ball in sync with the hand. Passes leave the passer's hands and reach the receiver's hands, even if the receiver is moving. Shots fly in an arc to the hoop. Handoffs go from hand to hand.
- Screens, defense and standing still each have a clear pose. Changes between movements are smooth. The ball never jumps, disappears or goes through the floor.

Camera and controls:
- The user can choose any corner of the court, below either hoop, or half court from either side. On a half court, offer only the angles that make sense.
- The angle can change during playback without restarting. The play stays in view on wide screens and phones.
- Include play, pause, restart, speed and a clear way back to the editor, in the same style as the rest of the app.
- When sharing the 3D animation as an MP4, the user chooses the camera angle.

Technology:
- It must run natively and offline inside the existing Flutter app, with no WebView or separate app. Research the current 3D options before choosing. Consider flutter_scene, but check its real support on all three platforms. Record the reason in DECISIONS.md.
- First build a small test: the court, one player dribbling along a curve, and every camera angle. Confirm that it renders in release mode on every platform you can run, and show me screenshots. Also confirm that its frames can be exported to MP4. If the engine fails, solve that or change engine before building the rest.
- Aim for smooth playback with 10 players on a mid-range Android phone. If a device cannot show 3D, say so clearly and keep the rest of the app working.

WINDOWS
The GitHub Windows build is blocked by a billing problem on my account. Do not make the repository public. Try the build once at the end. If it is still blocked, give me simple, exact steps to build the installer for free on a normal Windows PC, using one script that does as much as possible. Do not claim that anything works on Windows until it has run there.

BEFORE YOU SAY IT IS DONE
- Test plays you create yourself: one player alone, 5 on 5 with many slides, more than 10 players, half court, full court, sharp curves, every action type, and several actions in one slide.
- Write automated tests that confirm 2D and 3D positions match at many points in time.
- Export real 2D and 3D MP4 files on Fedora and Android. Check their length, resolution and format, and look at frames from the beginning, middle and end.
- Test arms and floors as defaults, per play, in shared plays, and in plays from the previous version.
- Look at screenshots from every camera angle and fix anything broken, such as players facing the wrong way, the ball away from the hands, or badly bent limbs.
- Confirm that everything that worked before still works, then build the Fedora package and APK again.

At the end, show me screenshots and the location of the sample MP4 files, tell me how to update the app on each device, and state honestly what you could not test. Android emulators may not support the 3D rendering, so tell me exactly what to check on a real phone.

WINDOWS FOLLOW-UP

The GitHub allowance is used up. The user will build the Windows installer on their own Windows machine, so make that quick and easy to pick up. Do not spend a GitHub run on it.

FIBA COURT REFERENCE

The user supplied a picture of how the FIBA court looks: light maple boards, solid blue lanes, light blue surround, white lines, filled lane blocks. Offer it as a floor. The default floor stays unchanged.

3D TECHNIQUE REVISION (takes precedence)

Improve the 3D animations in Playmaker, a native Flutter basketball play-designer app for coaches. The foundations are done. The goal now is to make the animations look really good: correct basketball technique, smooth movement and better characters.

BRANCH RULES (VERY IMPORTANT)
- Work only on the existing branch called ChatGPT. Confirm you are on it before changing anything and before every commit.
- Never change, merge into, rebase, reset, delete or push to any other branch. Never force push. You may push only the ChatGPT branch.
- Do not merge your work at the end, even if everything passes, and do not open a pull request. Claude leads this project and will review the branch and decide what is merged.
- Do not change project files anywhere outside this repository. Leave the "basketball app backup" folder and Alcove alone.
- If .git is read-only, ask for my approval. Do not create a separate history.

START
Read AGENTS.md, SPEC.md, PROGRESS.md and DECISIONS.md. Run the app and its tests, and watch the current 3D animations closely before changing them. Add the requirements below to SPEC.md and PROGRESS.md. Keep the existing architecture, features and visual style.

RESEARCH
Before animating each movement, investigate how real basketball players do it, using coaching material and photo or video references. Pay attention to feet, knees, hips, shoulders, elbows, wrists, hand direction, balance, timing and where the ball is. Don't animate from guesswork.

MOVEMENTS
1. Screens: the player setting the screen must get into a real screening position: arrive, stop, plant a wide stance with bent knees, keep the arms close to the body, face the correct way and hold it. It must be clear who is being screened.
2. Jump shot: at the moment players throw the ball from below, which is wrong. Make a proper shot: feet set, knees bent, ball raised to the shooting position, elbow under the ball, guide hand on the side, jump, release near the top with a wrist follow-through, and a balanced landing. The ball flies in a natural arc into the hoop. This is the default for every shot, from anywhere.
3. Layup: for shots from inside the 3-point line, the user can open the shot arrow's menu and change it from a jump shot to a layup. Use the correct two steps, take off from the correct foot, raise the ball and finish at the hoop. The layup moves the player, so handle this in the shared timing and path logic: the 2D view, 3D view and next slide must all agree on where the player is.
4. Passes and catches: they must make sense. The passer turns to the target, steps and extends the arms, and the ball leaves the hands at the right moment. The receiver turns to the ball, prepares the hands and catches it with a small natural reaction, including while running.
5. Bounce pass: passes are normal by default. The user can open a pass arrow's menu and change it to a bounce pass. The ball touches the floor at a realistic point, normally closer to the receiver than the passer, and rises to a comfortable catching height.
6. Handoffs: the hands currently look wrong because they are perpendicular to the floor, when they should be roughly parallel to it. Study real handoffs and make the hand positions, ball position, body angle and exchange correct for both players.
7. Running: make it look natural, with better strides, arm swing, body lean, acceleration, stopping and changes of direction. Feet must not slide.
8. Defenders: improve their stance and movement, including defensive slides. By default their arms stay still, as they are now. The user can open a defender's menu and turn on active arms, which makes that defender move their arms naturally during the animation.

These menus open with a right click on a computer and a long press on a phone or tablet.

CHARACTERS AND SMOOTHNESS
- Keep the faceless, mannequin look, which I really like. Do not add faces or try to be photorealistic.
- Improve the models themselves: smoother shapes, better proportions, cleaner joints and hands, and less jagged edges.
- Movements must flow into each other without snapping, freezing, popping or robotic changes. Players should prepare for the next action and recover from the last one.
- The ball must stay believable at all times and never jump, float, or pass through hands, bodies or the floor.
- Whole plays should look smooth and connected, not like separate animations placed one after another.
- You may add basketball details I have forgotten when they make these animations more correct or natural. Keep them within the animations, don't change what the coach drew, and list them in DECISIONS.md.

WHAT MUST NOT BREAK
- It must still work for any play the user makes, not only the examples.
- Everyone moving between two slides still starts together and arrives together. Player and ball positions on the court still match between 2D and 3D. Natural movement is added on top of the shared timing, without a second version of it.
- The new options are saved with the play, included when it is shared, and shown correctly in 2D and 3D and in exported MP4 files. Older plays must still open, using the defaults.
- The app stays native and offline, and playback stays smooth with 10 players on a mid-range Android phone.

HOW TO WORK
Think thoroughly and make no mistakes. Do one movement at a time: research it, build it, inspect it, fix it, update PROGRESS.md and commit it to the ChatGPT branch. The session could end at any moment, so never leave much work uncommitted. Only stop if you are truly blocked.

Passing tests is not enough, because this is about how it looks. For every movement, render a sequence of closely spaced frames from at least two camera angles and look at them yourself. Compare them with your references. Fix wrong poses, sliding feet, bent or crossing limbs, sudden jumps and a ball that is away from the hands, then check again.

BEFORE YOU FINISH
- Test every movement in full plays with different paths, speeds, distances, angles, court sizes and numbers of players, including several actions in one slide.
- Add tests for the new options, layup positions, saving, sharing and opening older plays. Run all the existing tests.
- Export sample MP4 files that show every movement, plus one full 5 on 5 play.
- Build the Fedora package and the APK.
- In PROGRESS.md, add a short "For review" section: what changed, which files matter most, what you are unsure about, and what is untested or unfinished.
- Commit everything to the ChatGPT branch and stop there. Do not merge.

At the end, give me the locations of the sample videos, show me screenshots, and tell me honestly what still does not look good.

LANGUAGE AND ABOUT (same working and branch rules)
Add a Language page in settings. Support European Portuguese, standard Mandarin in Simplified Chinese, German and Russian for the user-facing interface. Error messages may stay in English. Put About last in settings, with Made by João Gabriel Bexiga Gomes and GitHub JoaoGabrielGomes14.

DRAWING ORDER
The order in which actions are drawn is the order in which they happen. A pass drawn first leaves from where the passer stood, and later lines never reshape it. The passer waits about half a second after the pass, so that it does not look rushed, then starts moving, normally while the ball is still in the air, and still arrives with everyone else. A movement drawn before the pass still comes first. No extra option.

3D ANIMATIONS AND GRAPHICS (takes precedence)

Make Playmaker's 3D animations and graphics dramatically better. Playmaker is a native Flutter basketball play-designer app for coaches. The 3D view already works and I like its direction. Now I want it to look beautiful: fluid, believable and full of detail, with considerably better graphics.

BRANCH RULES (VERY IMPORTANT)
- Work only on the existing branch called ChatGPT-animations. Confirm you are on it before changing anything and before every commit.
- Never change, merge into, rebase, reset, delete or push to any other branch. Never force push. You may push only this branch.
- Do not merge at the end and do not open a pull request. Claude leads this project and will review the branch and decide what is merged.
- Do not change project files outside this repository.
- If .git is read-only, ask for my approval. Do not create a separate history.

START
Read AGENTS.md, SPEC.md, PROGRESS.md and DECISIONS.md. Run the app and its tests. Watch many different plays in 3D from every camera angle, and write an honest list in PROGRESS.md of everything that looks stiff, repetitive, wrong or cheap. Add the requirements below to SPEC.md, then work through both lists.

1. MOVEMENT THAT ADAPTS TO THE SITUATION
Players should move differently depending on what is happening, instead of repeating the same animation. Study real basketball movement and find as many of these situations as you can. For example:
- Speed: walking, jogging, running and sprinting have different strides, body lean, arm swing and foot contact, and blend smoothly as the speed changes.
- Stopping: it depends on the speed and what comes next, such as a gentle slowdown, a hard stop, a jump stop or a two-step stop, with bent knees and shifting weight.
- Starting and turning: pushing off, leaning into curves, planting a foot on sharp cuts, pivoting, and moving sideways or backwards when it makes sense.
- With the ball: dribbling changes with speed and direction, using the sensible hand.
- Before and after actions: moving into a shot, catching on the run, rolling after a screen, recovering after a pass, landing after a jump.
- Without an action: natural waiting, breathing, shifting weight, and watching the ball or the opponent.
- Defenders react to the player and ball near them through their stance, feet and body direction.
- Players of the same type should not all move in perfect unison.

These are examples, not the full list. Find the situations I have not mentioned and build them too.

2. CHARACTERS
- Improve the current mannequins, and keep them as the default.
- Add an option for more human-looking characters: natural body shapes, proper hands and feet, a jersey, shorts and shoes. They must still have no face and no skin color. Their bodies use the same grey as now, and team colors and numbers go on the clothing.
- Both types use the same movements and must look equally polished.
- Models need clean topology, good proportions, smooth surfaces and joints that bend without collapsing, stretching or crossing through each other.

3. GRAPHICS
Considerably improve lighting, shadows, materials, the court surface, the ball, hoop and net, edge smoothness and depth. The net should react when a shot goes in. It should feel like one beautiful, consistent style, and the play must always stay easy to read.

4. STANDS AND FANS
- In each play's settings, add an option to show an arena stand with animated, cheering fans in the background. It is off by default.
- Build the stands with clean topology and correct structure: realistic rows, steps, seats, proportions and distance from the court.
- Fans are simple, faceless characters in the same style. They sit, stand, clap, wave and cheer at different times, and react to important moments such as a made shot. They must not look copied and synchronized.
- They must never block the camera or distract from the play.

5. BE CREATIVE
Think about what I and a basketball coach would love but have not said, and add it when it makes the 3D animations more beautiful, natural or useful. Finish and polish everything you add. Prefer a few excellent details over many average ones. List your additions in DECISIONS.md.

WHAT MUST NOT CHANGE
- The coach's play is the truth. Never change positions, paths, actions or their order to make an animation look better.
- Everyone moving between two slides still arrives together, and court positions still match between 2D and 3D. The existing rule for passing and then moving in the same slide must keep working.
- Use the shared timing logic. Do not create a second version.
- It must work for any play, with any number of players, not only the examples.
- New settings are saved and shared with the play and appear in exported 3D MP4 files. Older plays must still open.
- The app stays native and offline. Any model or texture you did not create must be free to redistribute, with its source and license recorded in DECISIONS.md.

PERFORMANCE
Playback must stay smooth with 10 players on a mid-range Android phone, including with the fans on. Draw the crowd efficiently and automatically reduce background detail on slower devices before affecting the players. Measure performance and report real numbers.

HOW TO WORK
Think thoroughly and make no mistakes. Work on one thing at a time: study references, build it, watch it, improve it, update PROGRESS.md and commit. The session could end at any moment, so never leave much work uncommitted. Only stop if you are truly blocked.

Do not accept the first version that works. For every movement and visual change, render closely spaced frames from several angles and compare them with your references and the previous version. Fix sliding feet, snapping, stiff poses, bent or crossing limbs, floating players, and a ball that is away from the hands. Repeat until it is clearly better, not just different.

BEFORE YOU FINISH
- Test many different plays: slow and fast movements, short and long distances, sharp cuts, curves, sudden stops, crowded areas, one player, 5 on 5, more than 10 players, half court and full court.
- Test both character types, with the fans on and off, from every camera angle.
- Add tests for the new settings, saving, sharing and older plays. Run all the existing tests.
- Export sample MP4 files: a before and after comparison, the different runs and stops, both character types, and a full 5 on 5 play with fans.
- Build the Fedora package and the APK.
- In PROGRESS.md, update the "For review" section: what changed, which files matter most, what you added yourself, what you are unsure about, and what is untested or unfinished.
- Commit everything to ChatGPT-animations and stop there. Do not merge.

At the end, give me the locations of the videos, show me screenshots, and tell me honestly what still does not look good enough.

FOOTWORK (takes precedence on ChatGPT-footwork)

Start this only when the current animation work is completely finished, tested and committed to ChatGPT-animations. Then create a new branch from it called ChatGPT-footwork and switch to it. Do all the work below on that new branch.

Build a new section in Playmaker called Footwork: a place to study and create basketball footwork in close-up, detailed 3D.

The inspiration is the footwork of Hakeem Olajuwon, the 1990s Houston Rockets center who later taught other NBA players. I want a coach or player to see exactly how a move is done: every step, pivot, weight shift and fake, correctly and beautifully. Use our own faceless characters, not him or any other real person.

Think very deeply before building. Look at how Playmaker looks and works, and at everything I have asked for so far, and imagine how I would want this. Write the plan in SPEC.md and PROGRESS.md, then build it without waiting for my approval. I am away, so don't stop to ask questions. Make sensible decisions and record them in DECISIONS.md.

BRANCH RULES (VERY IMPORTANT)
- Once ChatGPT-footwork exists, work only on it. Confirm you are on it before changing anything and before every commit.
- From then on, never change, merge into, rebase, reset, delete or push to any other branch, including ChatGPT-animations. Never force push. You may push only ChatGPT-footwork.
- Do not change project files outside this repository. If .git is read-only, ask for my approval. Do not create a separate history.

KEEP IT SEPARATE
- Footwork is its own section in the sidebar, with its own library and editor. On phones, place it wherever the app's main navigation makes it natural.
- Leave the existing plays, editor and animations intact. Reuse the characters, rendering, timing and design where it makes sense, without changing how they behave elsewhere.

RESEARCH
Study real footwork from coaching material and photo or video references before animating it. For each move, understand which foot is the pivot, the order and direction of the steps, which part of the foot touches the floor, where the weight is, how the hips, shoulders, knees and head move, where the ball is, what the fake makes the defender do, and when the move works. Check every move against the current FIBA traveling rules, including the gather step.

READY-MADE MOVES
Include a polished library that is ready to use. Choose the best moves yourself, covering post moves such as the drop step, up and under, jump hook, turnaround and the Dream Shake with its counters, as well as pivots, jab steps, stops, finishing steps and defensive footwork. Quality and correctness matter more than quantity. Each move has a short explanation, its key points and common mistakes. Each can be shown starting from either side.

WATCHING A MOVE
- Show the player close up in detailed 3D. The user can rotate the camera freely and zoom smoothly from the whole body to a close view of the feet, using mouse or touch. Also include useful preset views, such as front, side, behind, above and feet.
- Play, pause, slow motion, move step by step, scrub to any moment and repeat a chosen part.
- Show clear footprints on the floor for the left and right foot, numbered in order, with the pivot foot, turning direction and weight easy to understand. The user can hide these guides.
- A defender can be shown or hidden, and reacts believably to the fakes.
- The feet are the most important part. Heels, toes, ankles and shoes must move naturally. A planted foot must not slide, a pivot foot must turn in place without lifting too early, and feet must never go through the floor.

FOOTWORK EDITOR
- The user can create a move from nothing, or copy a ready-made one and change it.
- It works in slides, like the play editor. Each slide is a moment of the move, and the app creates smooth, natural movement between them.
- In each slide, the user can place and rotate each foot, set whether it is planted, lifted or pivoting, and adjust weight, body direction, stance, ball position and timing.
- It must be easy for a coach who has never used 3D software. The user mostly positions the feet and chooses simple options, and the app works out a believable pose for the rest of the body. Finer body controls can be available but out of the way.
- Prevent impossible poses gently. If a move appears to be traveling, show a clear hint, but let the user continue.
- Each slide can have an optional name and note.
- Moves save automatically and can be named, described, duplicated, deleted, shared as a file and exported as an MP4, in the same way as plays.

QUALITY
- It must be beautiful, detailed, fluid and correct, and look like a natural part of Playmaker. Improve the detail of the shoes, feet, legs and hands for close-up views without slowing down normal plays.
- It must work natively and offline on Fedora, Windows and Android, and stay smooth on a mid-range Android phone.
- Be creative and add what a coach or I would want but have not said, as long as it helps people understand footwork. Finish everything you add and list it in DECISIONS.md.

HOW TO WORK
- First make one move excellent, from research to close-up viewing. Then build the editor and recreate that move in it, to prove that the editor is powerful enough. Then add the rest of the library.
- Think thoroughly and make no mistakes. Work on one piece at a time, test it, update PROGRESS.md and commit. The session could end at any moment, so never leave much work uncommitted. Only stop if you are truly blocked. If one part is blocked, continue with another.
- For every move, render closely spaced frames from several angles, including close views of the feet. Compare them with your references and fix anything incorrect, stiff, sliding or unnatural. Repeat until it is excellent.

BEFORE YOU FINISH
- Create at least three different moves in the editor yourself, using mouse and touch, and judge honestly whether a coach would find it easy.
- Test saving, reopening, sharing, MP4 export, mirroring to the other side, and unusual foot positions.
- Add automated tests for foot contact, pivots, timing and saved files. Run all the existing tests and confirm that the plays section still works exactly as before.
- Build the Fedora package and the APK.
- In PROGRESS.md, add a "For review" section: what changed, which files matter most, what you added yourself, what you are unsure about, and what is untested or unfinished.
- Commit everything to ChatGPT-footwork and stop there. Do not merge.

At the end, give me sample videos and screenshots, and tell me honestly which moves or parts of the editor are not good enough yet.

Plan
1. Prove a forefoot-anchored up-and-under from both sides with knee and arm reach, defender response and orbit views.
2. Build the isolated Footwork library, slide editor, guides, transport and file/video paths. Rebuild the first lesson using editor controls.
3. Add and verify post counters, pivots, stops, finishes and defense. Check contact sequences, both input methods, sharing, video and release builds.

FOOTWORK EXPORT AND ANIMATION REVISION

Add and improve the following in the Footwork section. Finish the piece you are working on and commit it first, then do these in order.

Follow the same rules as before: work only on the ChatGPT-footwork branch, never merge or change any other branch, and leave the plays section working exactly as it does now. Add these requirements to SPEC.md and PROGRESS.md. If part of this already exists, check that it really works and complete it instead of building it twice.

1. EXPORT THE VIDEO
- The user can export a footwork move as an MP4, in the same way as the 3D animation of a play. Reuse that export system.
- The user chooses the angle: any preset view, or the exact camera position and zoom they are currently using, including close-ups of the feet. Show a preview of the angle before exporting.
- The user can choose the playback speed, including slow motion, and whether the footprints, guides and defender appear.
- The video must be smooth and sharp, match what the app shows, and play in normal video players and chat apps. Show progress and allow cancelling.

2. EXPORT THE MOVE AS A FILE
- Pressing Share offers two choices, like in plays: "Share move" for the editable file, and "Share animation" for the MP4.
- The editable file has its own type, .footwork, which works like .playmaker does for plays. It contains the whole move: slides, feet, body, ball, defender, timing, names, notes and settings.
- Opening or tapping the file on Fedora, Windows or Android opens it in Playmaker's Footwork section, ready to watch and edit. It can also be imported from inside the app.
- The move must look and animate the same on every device. Sharing a newer version of a move offers to update the old one, as plays do.
- A damaged or wrong file shows a clear message and never affects the saved library.

3. BETTER, MORE REALISTIC AND MORE BEAUTIFUL ANIMATIONS
- Watch every footwork move again, from the whole body and up close. Compare each one with real references and list honestly what looks stiff, wrong, simplified or ugly. Then fix it.
- Feet: natural heel, toe and ankle movement, clear push-offs and landings, correct pivots, and no sliding, floating or going through the floor.
- Body: weight visibly moves from one foot to the other. Hips lead turns, shoulders and head sell the fakes, knees bend and absorb force, and the arms and ball move with the body.
- Rhythm: real moves have changes of speed, short pauses, explosive steps and follow-through. They must not move at one constant, robotic speed.
- Defender: reacts slightly late and believably to each fake, with proper defensive footwork.
- Appearance: improve the shoes, legs, hands, clothing, materials, lighting, shadows and floor, especially in close-ups. Keep the faceless characters, the grey bodies and the app's style.
- Moves created by the user in the editor must get the same quality, not only the ready-made ones.

Think thoroughly and make no mistakes. Render closely spaced frames from several angles, inspect them yourself, and repeat until each move is clearly better, not just different.

TEST IT
- Export videos from several angles, zoom levels and speeds on Fedora and Android. Check frames from the beginning, middle and end against what the app shows.
- Share a move from the desktop, open it on the Android emulator, edit it and send it back. Confirm that nothing is lost.
- Test ready-made moves, moves created in the editor, mirrored moves and damaged files.
- Add automated tests for the .footwork file, run all the existing tests, and confirm that .playmaker files and play exports still work.
- Confirm that playback is still smooth, and report real numbers.

Update PROGRESS.md and commit after each part. When everything is done, build the Fedora package and the APK, and commit to ChatGPT-footwork without merging. Then give me before and after videos and the location of all the files, and tell me honestly what still does not look good enough.

BALL HANDLING REVISION

Add a section called Ball Handling directly below Footwork. It is about the whole body moving with the ball.
- Build one player's complete movement step by step from a library of moves and watch it in 3D as one continuous, realistic motion. The example (dribble forward, between the legs, behind the back, two dribbles, layup) takes under a minute.
- Every move looks right with no adjustment. Reorder, duplicate, replace, delete, undo and redo. A few simple settings per move. Hand, feet, direction and speed carry over. Add a natural transition or show the problem clearly. Set the path on the court.
- Open any move and change feet, legs, hips, torso, shoulders, arms, hands, head, ball, bounce and timing at its key moments, by dragging handles on the 3D character or with exact values. The body follows, limbs never stretch, the ball adapts. Reset a part, a moment or the move. Save an edited move under an own name.
- Movement: walk, jog, sprint, protected and backwards dribble, change of pace, stops, pivots. Dribbles: stationary, low, high, speed, either hand. Moves: crossover, between the legs, behind the back, in and out, hesitation, spin, step back. Finishes: layup with either hand, reverse, euro step, floater, pull-up, pick up to pass or stop. New moves are easy to add.
- Planted feet never slide, the ball never passes through the body, the hand meets the ball in time with the steps, finishes use the correct foot and hand, no pops between moves.
- Alcove style in light and dark, no clutter, no technical terms, no scores or game features. Ready-made movements to start from. Comfortable on a PC, good by touch.
- Play, pause, loop, slow motion, frame by frame, free camera and useful angles. Save, reopen, rename, duplicate and export MP4 with the existing exporter.

FOOTWORK REDESIGN, RESEARCH AND DRILLS

My usage limit has reset, and you have internet access and live web search. Continue on ChatGPT-footwork with the same rules: work only in this folder and on this branch, never merge or touch other branches, and leave the plays section as it is. Check git status and PROGRESS.md first, and add everything below to SPEC.md and PROGRESS.md.

Really think about this one. I want the Footwork section to be beautiful, extremely detailed and correct.

1. FINISH THE REDESIGN FIRST
Finish what I already asked for: moving the player directly on the floor by tapping or with a curved path, always-visible slides with a clear plus button, and a simpler interface. Do not move on until it no longer feels janky.

2. INVESTIGATE REAL FOOTWORK VIDEOS
- Search for real footage and detailed breakdowns of great footwork, starting with Hakeem Olajuwon: the Dream Shake, his post moves, counters and the sessions where he taught other players. Then find other excellent players and coaches for the moves he does not cover.
- Also study my own reference videos, in: /home/joao/Desktop/basketball app/reference_videos/references links.txt
- Look at the actual movement, not only titles and descriptions. If you cannot play a video, study closely spaced frames, photo sequences and written breakdowns. If a site blocks access, do not work around it. Give me the links and tell me which clips to put in the folder, and continue with other sources.
- Never claim you watched something you could not see.
- For each move, write down frame by frame: foot order, angle and contact, pivot, weight, knees, hips, shoulders, head, arms, hands, ball, rhythm, speed changes, the fake, and the defender's reaction. Save these notes and the source links in a research file, and use them while animating.
- Use the footage only to learn the movement. Do not add videos to git or the app, and do not recreate real people, names, logos or team brands.

3. MAKE THE ANIMATION BEAUTIFUL AND DETAILED
- Build whatever system is needed to reach this quality, for both ready-made and user-made moves. Do not only adjust the numbers of the current one if it is not good enough. Research the best approach first and record the decision.
- Detail the entire body, not only the feet: ankles, knees, hips, spine, shoulders, neck, arms, wrists, fingers, breathing, balance and small corrections.
- Clothing, shoes, ball, shadows, floor contact and lighting must also look excellent, especially up close.
- Every part of a move flows into the next with believable weight, momentum and rhythm.
- The characters stay faceless, with grey bodies.
- Another agent is building a new graphics style for plays on the branch Claude-animations. Put your visual improvements in separate Footwork files, without changing shared models, materials or lighting. Keep movement separate from appearance, so that style can also be applied here later.

4. EXAMPLE DRILLS
- Create a large, polished collection of ready-to-use footwork moves and drills, based on your research. Organize it clearly, for example by post moves, pivots, fakes, stops, finishes, perimeter and defense, and by difficulty.
- Drills are practice routines, with repetitions, both sides, or several moves linked together. They are not just single moves with another name.
- Each one has a clear name, purpose, key points and common mistakes, and follows FIBA traveling rules.
- Every example must be excellent. Finish a few perfectly before adding more, and do not add weak ones to increase the number.

5. THUMBNAILS
- Every example has its own beautiful thumbnail, showing a recognizable moment of that move, not a generic default image.
- The user's own moves automatically get a good thumbnail from the move. The user can choose another moment and angle, use an image from their device, or go back to the automatic one.
- Thumbnails look consistent and sharp in the library, load quickly, and are included when a move is shared.

HOW TO WORK
Do one move at a time: research, animate, compare with the references side by side from several angles and up close, fix, and repeat until it is truly good. Be your own harshest critic. Work on one thing at a time, test it, update PROGRESS.md and commit. Only stop if you are truly blocked.

BEFORE YOU FINISH
- Run all the tests, and add tests for thumbnails, drills and older saved moves. Confirm that sharing, MP4 export and plays still work, and that playback stays smooth on a mid-range Android phone.
- Build the Fedora package and the APK. Commit to ChatGPT-footwork and do not merge.

At the end, show me the library, before and after videos, and the sources you used. Tell me honestly which moves are excellent, which still look weak, and which videos you could not actually see.

BALL HANDLING, SECOND BRIEF (takes precedence for that section)

Work only on the ball-handling branch, never merge, keep changes to shared files small, leave plays exactly as they are. Rethink the parts below instead of patching them.
- Moving the player: tap the main floor where the player should go. Press several points for a smooth curve, like movement lines in plays. Points can be dragged afterwards. The app works out natural steps (number, length, order, direction, first foot) and any foot can be dragged. Show the start, the way and where each foot lands. No detours, crossed legs, tiny shuffles or sudden turns. A small map is never the main way to work and never covers the view.
- Slides: always visible with an obvious plus, while watching too, which leads straight into editing. Changing a ready-made movement makes the user's own copy automatically and says so. Selecting, adding, duplicating, reordering and deleting work as in plays. Watching and editing need not be two places.
- Interface: a simple movement in under a minute without instructions. Common actions first, details out of the way. Smooth on a computer, tablet and phone.
- Animation: one continuous action. Momentum, weight and rhythm carry through the slides, also in movements made with a few taps. Pauses only where the move needs them. Compare with real references.
- Finish: five movements from nothing with mouse and touch (straight, curved, pivot, fake, many slides), number of actions, everything old still works, Fedora package and APK, before and after pictures and videos.

SECOND 3D STYLE FROM REFERENCE VIDEOS (branch Claude-animations, takes precedence)

Add a new animation and graphics style to the 3D view, based on the user's two reference videos. The user can switch between the style we have now and the new one at any time.
- Work only in the separate worktree on Claude-animations. Another agent works on the Footwork section in the main folder. Never edit its folder or any other branch, never merge, rebase or force push. Prefer new files and small changes to shared ones, and list every shared file changed, with the reason, in PROGRESS.md. Use an own emulator and separate test data. Never create a signing key or commit the existing one.
- A clear, easy switch in the 3D view. It works instantly, even during playback, and keeps the same moment and camera angle.
- The current style stays exactly as it is and remains the default for existing plays.
- The new style must truly have the feel, smoothness and graphics quality of the videos, not be the current style with small changes. Do not copy real people, logos, team brands or characters. Characters stay faceless and without skin color.
- Any way of animating is allowed, including motion capture and blending. Downloads must be free to use and redistribute, with source and license in DECISIONS.md. Never add the reference videos to git.
- Both styles work for any play, with any number of players, slides, paths and actions. Positions, paths, order and timing come from the shared logic and match 2D. Everyone still arrives together and passing then moving still works.
- Every feature works in both styles: all actions, layups, bounce passes, active arms, character types, floors, fans, cameras, speeds, saving, sharing and MP4 export.
- Modular: styles share the play logic, and another can be added later without rewriting it.
- Native, offline and smooth on a mid-range Android phone. Reduce detail automatically on slower devices and report real performance numbers.
- First make running, stopping, catching and shooting excellent, compare closely spaced frames with the videos from the same kind of angle, then expand to every movement. Fix stiffness, sliding feet, snapping, bad joints, poor lighting and a ball away from the hands.
- Test many plays from every angle in both styles, switching during playback. Test the switch, saving, sharing and older plays. Export MP4s of the same plays in both styles and comparisons with the videos. Build the RPM and APK in this folder. Add a "For review" section with changes, likely conflicts and what is unfinished. Commit, do not merge.

UNIFYING THE BRANCHES (takes precedence)

Three agents worked on Playmaker overnight on separate branches, and I don't remember everything they were doing. Find out, tell me, and then unify it all into one finished app.

THE WORK
Run git worktree list and git branch -a. I expect:
- Claude-animations: a second, switchable 3D animation and graphics style based on my reference videos.
- ChatGPT-footwork: the Footwork section, with its editor, drills, thumbnails, .footwork files and video export.
- ball-handling: a section for building ball movements such as dribbles, crossovers and finishes.
- ChatGPT-animations: earlier 3D improvements that the others may already contain.
Check for anything I forgot.

1. UNDERSTAND
- For each branch, read its PROGRESS.md, DECISIONS.md, commits, differences and uncommitted changes. Run it and its tests. Check what really works instead of trusting the notes.
- Commit finished but uncommitted work on its own branch. Never discard anything.
- Send me a short, simple summary: what each branch added, what is good, what is unfinished, and where they conflict. Then continue without waiting.

2. UNIFY
- Create a branch called unified from main and merge the branches one at a time, starting with the one the others depend on. Run the app and tests after each merge.
- Resolve conflicts by understanding both sides. Keep every feature. Never simply choose one side.
- Remove duplicates: shared characters, movement, camera, slides, export and file handling should have one good version that every section uses.
- The app must feel like one product. Plays, Footwork and Ball Handling should look and work alike, including libraries, slides, thumbnails, sharing and video export.
- Both animation styles should be available in all three sections, with the same switch.
- Combine SPEC.md, PROGRESS.md and DECISIONS.md into one accurate version of each.

3. FIX
- When I tried Ball Handling, the map in the bottom right was awkward, the paths were janky, and it was not clear how to add a slide. If this is still true, fix it: let the user tap the floor or draw a curved path like in plays, and always show the slides with a clear plus button.
- Fix other bugs, unfinished parts and visual inconsistencies you find. Do not add unrelated features.

4. TEST
- Test every section with mouse and touch, both animation styles, saving, older files, sharing, .playmaker and .footwork files, and MP4 export.
- Look at screenshots and closely spaced frames yourself. Check performance on a mid-range Android phone configuration.
- Run only one heavy build or emulator at a time, because my PC froze before.

5. FINISH
- When everything works, merge unified into main, run all the tests again, and build the Fedora package and signed APK with a higher version number, so they update my current app without losing my saved plays.
- Never force push. Check for secrets, confirm that the GitHub repository is private, then push. Keep all branches and folders until I say they can be deleted.

Think thoroughly, make no mistakes, commit often, and only stop if you are truly blocked. At the end, tell me briefly what is in the app now, how to install it, what I should try first, and what is still weak.

THE WINDOWS RELEASE BRIEF

This replaces my previous instructions. Keep any useful work you have already done. Do everything below in one go, in this order: bring in ChatGPT's work, adapt and merge it, make the complete app work on this Windows PC, build the installer, and install it here.

You are on my real Windows PC, in a copy of Playmaker, a native Flutter basketball app developed on Fedora. You have my permission to merge into main and push. Don't stop to ask me between steps.

RULES
- Think thoroughly, make no mistakes, commit often and keep PROGRESS.md up to date.
- Never discard work, force push or delete branches. Never put keys, passwords, tokens or installers in git.
- Only stop for something I must do myself, such as an administrator prompt, a license or a restart. Then tell me exactly what to click, and continue afterwards.

1. FIND EVERYTHING
- Commit or safely keep any current changes, then run git fetch --all and list every branch on GitHub.
- Find all work that is not in main. I expect ChatGPT-performance (speed, memory and size), and possibly ChatGPT-polish (bug fixes), ChatGPT-plays (real plays), screen-wall (a visual effect for screens) and others.
- Read AGENTS.md, SPEC.md, and each branch's PROGRESS.md, DECISIONS.md, commits and differences. Tell me in a few lines what each contains and whether it is finished. Then continue.
- If an expected branch is not on GitHub or already in main, its work may still be on my Fedora system. Tell me which one and continue with the rest.

2. PREPARE THIS PC
Install what is missing to build the app, from official and free sources only: the Flutter version the project expects, the Visual Studio C++ build tools and an installer creator. If the Desktop is inside OneDrive, or its path causes problems, work in a simple folder such as C:\playmaker and tell me.

3. REVIEW, ADAPT AND MERGE CHATGPT'S WORK
- Merge the branches one at a time into a branch called release, starting from main. Build, run the app and run all the tests after each one.
- Do not trust the reports. Confirm that fixes work, watch the plays, repeat the performance measurements, and compare the images and animations before and after.
- Adapt the work so that everything fits together. When two branches changed the same thing, keep every feature and fix as well as the speed improvements. Never simply choose one side.
- If a branch is unfinished, finish it when that is reasonable. Reject only the parts that remove a feature, lower the visual quality or cannot work, and tell me why.

4. MAKE THE COMPLETE APP WORK ON WINDOWS
- Test everything in the release version: Plays, Footwork, Ball Handling, 2D and 3D, every animation style and effect, camera angles, floors, fans, saving, sharing, importing and MP4 export.
- Fix every problem properly without breaking Fedora or Android. Look at screenshots yourself, with different window sizes and display scaling.

5. BUILD THE INSTALLER
- Create one file, Playmaker-Setup.exe, that I can send to a friend who knows nothing about computers. It contains everything, including Windows runtime files and the video encoder. No terminal, internet connection or other installation is needed and, if possible, no administrator password.
- It adds Playmaker to the desktop and Start menu with its icon, opens Playmaker files with a double-click, keeps saved plays when updating, and uninstalls cleanly.
- Make building it again a single double-click.

6. INSTALL IT ON THIS PC
- Run the real installer and open Playmaker from its shortcut. Make and save a play, watch it in 3D, export an MP4, close the app and open it again. Test updating and uninstalling too, then leave the final version installed and ready for me to use.
- Check that the installed app does not depend on the developer tools on this PC. Use Windows Sandbox if it is available.
- Copy Playmaker-Setup.exe to my Desktop.

7. FINISH
- Run all the tests, merge release into main and push both. Confirm that the GitHub repository is private.
- Combine the documents into one accurate SPEC.md, PROGRESS.md and DECISIONS.md, and update the README.
- Note in PROGRESS.md that the Fedora package and the signed APK must be rebuilt from this version on my Fedora system.

Do not say something works unless you saw it work here. At the end, tell me briefly: which ChatGPT work was merged, what you adapted or left out, the real speed improvements, where Playmaker-Setup.exe is, what my friend will see when installing it, and anything I still need to do.

THE FINISH BRIEF (30 December 2026)

This replaces my previous instructions. Keep any useful work you have already done. Finish Playmaker completely on this Windows PC, in one go: four improvements, then the Windows app, then the phone app, then clean up GitHub. You have my permission to merge into main and push. Don't stop to ask me between steps.

RULES
- Think very deeply and make no mistakes. Work on one thing at a time, test it, commit it and update PROGRESS.md, so another session can continue if this one ends.
- Never lose a feature, a saved play or existing work. Never force push or rewrite history.
- Only stop for something I must do myself, such as an administrator prompt, a license or a restart. Tell me exactly what to click, then continue.
- Never say something works unless you saw it work.

START
Commit any current work, run git fetch --all, and read AGENTS.md, SPEC.md, PROGRESS.md and DECISIONS.md. Another agent, ChatGPT, was working on some of the improvements below. Look for its work in every GitHub branch, such as ChatGPT-performance, ChatGPT-polish, ChatGPT-plays and screen-wall. Where it exists, review it critically, adapt it, finish it and merge it instead of starting again. Where it does not exist, do the work yourself and tell me, because it may still be on my Fedora system.

REFERENCE VIDEOS
My reference videos are in: [PUT THE PATH TO THE VIDEOS FOLDER HERE, IF YOU HAVE THEM]
Watch them before starting, because the first three improvements are based on them. If you cannot play video, extract closely spaced frames. If the videos are not on this PC, use the research notes in the project, my descriptions below and other real basketball references, and tell me what still needs comparing with the videos. Never claim you saw something you did not. Do not add the videos to git.

1. ANIMATIONS
- Make the 3D animations in Plays, Footwork and Ball Handling beautiful, fluid and realistic, with the feel and smoothness of the reference videos.
- Actions flow into each other with believable weight, momentum and rhythm. Runs, stops and turns adapt to speed and direction. Shots, layups, passes, catches, handoffs, screens, dribbles and defense use correct technique.
- No sliding feet, snapping, stiff poses, broken joints, or ball away from the hands.
- Keep the faceless characters, grey bodies and both animation styles. The coach's positions, paths, order and timing never change, and everyone moving between two slides still arrives together.

2. ENERGY WALL ON SCREENS
- Add an option in each play's settings, plus a default for new plays in the app settings. It is off by default. When it is on, a transparent wall, almost like an energy wall, appears in 3D whenever a player sets a screen.
- One of the reference videos shows it. Find it and match its look and behavior.
- It follows the direction of the screener's body and clearly shows the blocked path. It appears smoothly as the screen is set, stays while it is held, and fades when the player leaves.
- It never hides the players or ball, or changes the play. It works with several screens, every camera angle, both styles, all floors, and MP4 export. It is saved and shared with the play.

3. ON-SCREEN CAPTIONS
- In the reference videos, text sometimes appears on the screen explaining what is happening. It is not a subtitle of someone speaking. It is a short explanation of the action. Find those moments and study the position, size, font, background, colors, timing, and how the text appears and disappears.
- Add this as an option for each slide. The coach writes a short text, and it appears during that part of the animation, in the 2D view, the 3D view and the exported MP4. By default a slide has no caption, and nothing about it clutters the editor.
- It is separate from the slide's name and notes, but the coach can copy one of them into the caption with one tap.
- Match the look of the videos while fitting Playmaker's style. The text appears and disappears smoothly, and is easy to read on a phone and on every floor.
- It never covers the important part of the play. Place it well automatically, and let the coach choose another position.
- If the text is too long to read before the slide ends, warn the coach and offer to hold the end of that slide for longer. Never change the timing without asking.
- The coach can show or hide all captions while watching, and choose whether to include them when exporting a video.
- It works in the same way in Plays, Footwork and Ball Handling. It is saved and shared with the file, supports accents and long words, and older files still open.

4. MAKE IT 100 TIMES FASTER AND 90% LIGHTER
Treat this as a real target, on both computer and phone, for speed, memory and storage.
- Do not remove or limit any feature. Do not reduce the quality of the animations, graphics or videos. No cheating with hidden lower settings, changed defaults or misleading measurements.
- Measure first, in release mode: opening, editing, 2D and 3D with 10 players and fans, slowest frames, memory, MP4 export, and the size of the app and its files.
- Find the biggest waste and rebuild it with a better solution: algorithms, redrawing, memory, models, textures, animation data, crowd, loading and packages. Then attack the next biggest one.
- After each change, run the tests, compare images and animations with the original, and measure again. Undo anything that does not help or looks worse.
- Continue until what remains is a real limit of the hardware or Flutter. Report honest numbers: if something is 8 times faster, say 8.

5. FINAL CHECK
Merge everything into one version. Use the whole app as a new coach would, with mouse and touch: every section, setting, animation style, the energy wall and captions together, saving, older files, sharing, importing and MP4 export. Fix bugs, confusing parts and inconsistencies. Add tests for the new features and run all the tests.

6. WINDOWS APP
- Build one file, Playmaker-Setup.exe, that I can send to a friend who knows nothing about computers. It contains everything, needs no internet or other installation and, if possible, no administrator password. It creates shortcuts, opens Playmaker files with a double-click, keeps saved plays when updating, and uninstalls cleanly.
- Test the real installer, check that it does not depend on the developer tools on this PC, leave the final version installed, and copy Playmaker-Setup.exe to my Desktop.
- Make building it again a single double-click.

7. PHONE APP
- Install the free Android tools if they are missing. Build the release APK and test it on an emulator or connected phone, including touch, 3D, captions, sharing and closing it in the background.
- The original signing key may only exist on my Fedora system. Never create a replacement, because an APK signed with another key cannot update the installed app. If the key is missing, do everything else, give me a clearly named test APK, and prepare one simple command that builds the final signed APK on Fedora.

8. CLEAN UP AND GITHUB
- Remove dead code, temporary files, duplicated tests, outdated notes and build files that should not be in the repository. Keep one short, accurate version of each document and a simple README.
- Check for keys, passwords and tokens, and confirm that the repository is private. If a secret is in the history, stop and tell me before pushing.
- Give the app a new version number, commit everything, merge into main, push, and add a version tag.
- Delete a GitHub branch only when you have confirmed that all its commits are already in main. Keep and list any other branch.

At the end, tell me briefly: what was done for each of the four improvements, the real numbers before and after, where the Windows and Android files are, what my friend will see when installing, and exactly what is left for me to do. Also give me one sample MP4 that shows the new animations, the energy wall and the captions together.
reference videos link: https://www.instagram.com/reels/DfvqXNUkrrc/     | https://www.instagram.com/reels/DgPu3tdueZ1/

Then, in two short messages:
i forgot to say, do not change the default behavior, these should come as options, find a way to make them lool in place, and well but dont change the default behavior as is(except for the performance of course)
no the animations are better by default as well

THE SPEED BRIEF (30 December 2026)

Playmaker is painfully slow on this PC, especially in Cinema mode. This laptop has an RTX 5060, 32 GB of RAM and a fast Intel i7, is plugged in, and runs demanding games at hundreds of FPS. The hardware is not the problem. Find the real cause and fix it before finishing anything else.

1. DIAGNOSE WITH EVIDENCE
Reproduce it in the installed release version, with no other heavy build running. Do not guess. Measure and tell me:
- Whether I am running a debug or a release build.
- Which GPU is really drawing the app: the RTX 5060, the integrated Intel graphics, or software rendering on the processor.
- For Cinema and the normal style: FPS, average and slowest frame times, processor use per core, use of each GPU, and memory.
- How long each frame spends on animation, bodies and joints, shadows, lighting, effects, reflections, fans, court, interface, and sending work to the GPU.
- What happens when each of these is temporarily turned off, one at a time.
- Whether something waits, copies data between the processor and GPU, or rebuilds the scene, models, textures or shaders every frame.

2. FIX THE REAL CAUSE
- Make the app use the powerful GPU automatically on laptops with two GPUs, including after a normal installation. I should not have to change Windows settings.
- Move work that belongs on the GPU to the GPU. Create models, materials, textures and shaders once and reuse them. Draw repeated things, such as fans and seats, together. Calculate things only when they change.
- If the 3D engine itself is the limit on Windows, prove it with a small test, then use a better rendering path or engine. Do not just accept it.
- Do not lower the quality, remove effects, reduce the crowd or limit features to make the numbers look better. Cinema must look the same or better.

3. TARGET
On this PC, full screen, with 10 players, fans, shadows, energy wall and captions on, Cinema must match my screen's refresh rate without visible stutters. The normal style must have plenty of power to spare. The rest of the app must respond instantly.
Also check that the changes help on a mid-range Android phone and do not break Fedora.

4. PROVE IT
Repeat the same measurements in the installed version, compare images before and after, and run all the tests. If you earlier reported that performance was good, explain why that measurement missed this problem, and add a repeatable benchmark for Cinema so it cannot happen again.

Then rebuild and reinstall the Windows app, update Playmaker-Setup.exe on my Desktop, commit and push. Tell me in simple words what was wrong, what you changed, and the real FPS before and after.

at the end add a beutifful big README using graphs connections example images , explainng the arquitecture and so on, kinda like this one, but obviously bigger considering the scale of this projecty https://github.com/JoaoGabrielGomes14/Fundamentos-da-Programa-o-Projeto-FInal/commit/b5e34b175e902a4dd6670f3ca2c58456129866d5

Then, in a short message:
i saw the most lag specially in the footwork and in the ball handling, ther it is litterally unusable

THE CLUB BRIEF (31 December 2026)

Turn Playmaker into a finished, polished product that a coach happily spends hours in and a whole club can use. The 3D and the drawing are already strong. What is missing is everything around a coach's week: prepare, teach, share, repeat. Build everything below, in order, as four versions: 3.0, 3.1, 3.2 and 4.0.

BRANCH RULES (THE MOST IMPORTANT PART)
Protecting what already works matters more than finishing. These rules win over everything else in this brief.

Before starting:
- Run git fetch --all and git worktree list, and commit any loose work on its own branch. Never discard anything.
- Confirm that main works and matches GitHub. Mark it with the tag before-3.0 and the branch stable/2.x, and push both. Never change them, except for an urgent fix I ask for.

Structure:
- main is always the last version I approved. Never commit to it directly.
- Each version has one branch: version/3.0, version/3.1, version/3.2 and version/4.0. version/3.0 starts from main, and each later one starts from the version before it.
- Each numbered item is built on its own branch from its version branch, such as feature/3.0-trash. Work on one at a time.
- Merge a feature into its version branch only when it is finished, tested and looks right. Use a merge commit (--no-ff), so the whole feature can be removed later with one revert. Run all the tests again after merging.
- If a feature is not good enough, leave it unmerged, explain why in PROGRESS.md, and continue.

Merging into main:
- Only I decide this. Never merge a version into main until I write "approve 3.0", or the number of that version. Silence, passing tests or an earlier approval do not count.
- When a version is ready, publish it as a beta, tell me what to test, and continue with the next version on its own branch.
- If I report problems, fix them first, on the version where they belong, then merge that fix forward into the later versions.
- After I approve: merge with a merge commit, run all the tests on main, tag it, such as v3.0.0, and publish the final release.

Never:
- Never force push, rebase or rewrite pushed commits, move or delete tags, reset away work, or delete a branch or folder without asking me.
- Never use git clean or bulk deletes. dist/ and other folders may contain the work of another agent.
- Never touch branches you did not create, such as those starting with ChatGPT. If they contain work that is missing from main, only tell me.
- If a merge has conflicts, understand both sides and keep both features. If you are not sure, stop that merge and ask me.

Commits:
- Make small, clear commits with one purpose each, and push the branch after every finished step, so nothing exists only on this PC.
- Keep cleanups and renames separate from features. Do not rewrite working code without a real need.
- The repository is public. Check every push for keys, passwords, personal data and large built files.

PROTECT SAVED WORK
- Every older file must still open. Before changing how anything is stored, write tests with real files from older versions, and back up the user's data automatically before the first change.
- Betas install as a separate app called Playmaker Beta, with its own icon mark, application ID and data folder, next to the normal app. A beta must never read, change or replace the normal app's data. Let the user import a copy of their plays into it.
- Only the approved version uses the normal application ID and updates the installed app.
- Never use my real saved plays for testing.

HOW TO WORK
- Save this whole brief in SPEC.md and turn it into a checklist in PROGRESS.md, including the current version, feature branch and exact next step. Any session can end suddenly. At the start of each session, check the branch, git status and PROGRESS.md before touching anything.
- Think very deeply and make no mistakes. For each item: design it, build it, use it with mouse and touch, look at screenshots, improve it, test it, and only then tick it.
- First use the current app as a coach who has never seen it, and check the claims below against it. If something already exists, improve it instead of building it twice.
- Simple first. The app must become easier as it grows. Show common actions, keep advanced ones out of the way, and make every new part look and behave like the rest.
- Never lose a feature, lower the visual quality or slow the app down. Repeat the benchmarks for each version.
- The app stays native and fully usable offline, without accounts. Anything that uses the internet is optional.
- Translate every new text into all the app's languages.
- Do not spend money, create accounts, start an online service, change repository settings or accept licenses for me. Prepare the work and tell me what I need to decide.
- Run only one heavy build or emulator at a time, because my PC froze before.

VERSION 3.0: EASY TO USE
1. New play: one tap creates "Untitled" and opens the editor, with naming later. Offer starting formations with realistic positions, such as empty, 5-out, 4-out 1-in, Horns, Box, 1-4 high and low, and baseline and sideline inbounds, plus man, 2-3, 3-2, 1-3-1 and press defenses. The coach can save their own.
2. Coaching plays: the ten plays in the plays folder are hidden from users. Add an obvious place in the app to preview them and add one or all, without adding them automatically.
3. Visible options: jump shot or layup, normal or bounce pass, and steady or active arms are hidden behind right click and long press. Show them clearly when a line or player is selected. Keep the old shortcuts.
4. Safe deleting: an immediate Undo, and a trash that keeps items for 30 days, in all three sections.
5. Full backup: one file with all plays, Footwork, Ball Handling, folders, pictures and settings. Restoring shows what will happen and never silently overwrites anything. Remind the user gently if they have no recent backup.
6. First-time guide: a short, skippable, interactive guide in which the user makes and animates a first play, plus short introductions the first time 3D, Footwork and Ball Handling are opened. Rewrite "How it works" as searchable help.
7. Folders and tags: such as U16, against zone, or last 10 seconds. Add filters, search inside notes, and moving or tagging many items at once. It must stay fast and clear with 500 items.
8. Update notice: an optional check of the GitHub releases, with a quiet message and a link. It sends no personal data, can be turned off, ignores betas in the normal app, and does nothing without internet.
9. Error reports: if something fails, save a report on the device. The user can read it and choose to share it. Never send it automatically.

VERSION 3.1: USEFUL EVERY WEEK
10. Practice plans: a new main section that connects everything. The coach drags plays, footwork, ball handling and custom activities into a session, with minutes, notes, equipment and groups. Show the total time, allow reordering, duplicating and templates, and run it courtside with a large timer, the next activity and sound.
11. Presentation mode: full screen for a TV, projector or tablet, with large controls, step by step playback, and temporary drawing on top while it plays or is paused.
12. Courtside mode: open a starred play in two taps, or a blank board, and draw quickly with one finger. Large targets, readable in bright light, quick clear, and saving only if the coach wants.
13. Print and PDF: one play per page with all slides and notes, compact playbook cards, a whole folder as a playbook, and a practice plan. Readable in black and white, with correct A4 and Letter pages.
14. Pictures and videos: export a slide or a whole play as an image. Offer vertical, square and wide MP4, framed so that nothing important is cut off.

VERSION 3.2: DEEPER BASKETBALL
15. Options in a play: a slide can branch into named options, such as "if they switch". They are easy to see, edit, play one at a time or in sequence, share, print and export. Plays without options stay as simple as now.
16. Editing several things: select several players, lines or cones to move, copy, paste, align and delete. Mirror a slide or the whole play, including paths, screens and hands.
17. Zones, arrows and text on the court, with color, size and transparency, per slide, in 2D, 3D and exports.
18. Automatic defense: suggest believable positions and movement for man and zone defenses, reacting to the ball, cuts and screens. It creates normal, editable defenders and never changes the attackers or overwrites what the coach did.
19. Missed shots: choose made or missed, with a believable bounce, box-outs, a rebound by a chosen player, and what follows.
20. Gentle hints: poor spacing, impossible speed, players in the same place, unclear possession and common rule problems. They never block the coach, can be hidden, and rarely appear without a good reason.
21. Footwork: add the missing traveling hint, based on current FIBA rules including the gather step. Add a synchronized side by side comparison of two moves, such as correct and mistake, with good ready-made examples of common mistakes.
22. Footwork with real video: place a video from the device next to a move, with separate start points, slow motion, frame by frame and synchronized playback. The video stays on the device unless the user shares it.
23. Ball Handling: add an optional defender with believable reactions, balance and reach. Add reads, such as "defender steps left, so go right", where the coach defines the reaction and the correct answer.
24. Ball Handling drills: repetitions, sets, time, rest and both hands, usable in practice plans.
25. Known visual flaws: hook and turnaround releases, shorts stretching at high knees, and limbs entering the body in extreme poses. Then review every ready-made move and play closely, and fix anything stiff or incorrect.

VERSION 4.0: FOR A WHOLE CLUB
26. Teams and roster: names, numbers and positions. Assign players to a play, so it can show "Miguel" instead of "4" in 2D, 3D, prints and videos. Names stay on the device, and sharing asks whether to include them, because players may be children.
27. Club packs: one file with chosen folders, plays, moves, practice plans and optionally the roster. Importing a newer version shows what changed and never overwrites personal edits without asking.
28. Player mode: a simple view for watching and learning, where nothing can be changed by accident. Add quizzes made from the coach's own plays, such as "Where does 3 go next?", with progress kept on the device.
29. Shared club library: let several coaches use a common folder that they already sync with a service of their choice, with safe handling of simultaneous changes and no server of ours. Also write a short plan for a real online version, with its cost, privacy, security and maintenance. Do not build or publish that server.
30. iPhone and iPad: research what is needed for 3D, video, files and sharing, make the shared code ready and add an iOS version. If GitHub offers a free Mac machine for this public repository, build and test it in a simulator. Do not claim it works on a real iPhone. Tell me what Apple requires to install it and what it costs.

POLISH, IN EVERY VERSION
- Good empty, loading and error states, clear wording, keyboard shortcuts, good touch targets, readable contrast, and support for large text and screen readers.
- Test very small, very large, damaged and older content, low storage, interruptions and different screen sizes.
- Prepare short checklists for a real coach to check the plays and moves, native speakers to check the translations, and my friend to test on his Redmi Note 12 Pro+ 5G. Never tick these yourself.
- Check that the licenses of everything used also allow a club to use the app, including the installer tool. Tell me about any problem.

WHEN A VERSION IS READY
- Use the whole app again as a new coach, simplify anything confusing, and run all the tests and benchmarks.
- Merge the current main into the version branch if main changed, and test again.
- Build the beta for Android and Fedora, and try the GitHub Windows workflow. If it does not run, prepare everything so that I only need to run Build-Windows.cmd once.
- Publish it on GitHub as a pre-release, such as v3.0.0-beta.1. It must never be marked as the latest release, so my friend's normal download link keeps giving the approved version.
- Send me: screenshots, what is new, what to test first, what is still weak, any feature you left out, and how to go back if I don't like it.
- Remind me that you are waiting for "approve" for that version, then continue with the next one.

Quality matters more than speed. No half-finished parts, fake buttons or placeholders. If something cannot be done well, tell me honestly why and propose what to do instead.

THE QR BRIEF (1 January 2027)

Add sharing by QR code to Playmaker. One person shows a code, the other scans it with the camera, and everything is copied. It must work with no internet, Wi-Fi, Bluetooth, hotspot, server, account or pairing. All the data travels through the screen and the camera.

BEFORE STARTING
- Check git status, the current branch and PROGRESS.md, and follow the branch rules in SPEC.md. Commit any loose work on its own branch and never discard it.
- Work on a new branch called feature/qr-share, created from the version branch we are using now, or from main if there is none. Never force push, and do not merge into main until I approve it.
- I asked for the clubs feature to be removed, because it was strange and did not work. Confirm that no club screens, buttons, network code, permissions, texts or stored data are left, without touching anything else. Update SPEC.md so it is not built again.

1. SHARING
Put an obvious "Share with QR code" button in the library and in the Share menu. It opens one simple screen with:
- Quick options, one tap each: Everything, All plays, All Footwork, All Ball Handling. Show how many items each has.
- "Choose what to share": one list with the three sections, pictures, search, select all, and folders if the app has them. The user ticks any mix of items.
- From inside a play, footwork move or ball movement, the button goes straight to the code for that item.
Then show the code large, with the brightness raised and the screen kept on. Show what is being shared and a short instruction: "Open Playmaker on the other device and press Scan".

2. SCANNING
- Put an obvious "Scan QR code" button in the library. It opens the camera immediately, with a clear progress ring and percentage.
- When it finishes, show what arrived, for example "12 plays, 4 footwork, 3 ball handling", with one large "Add all" button. Details are available but not required.
- For items the person already has, ask once for all of them: Update or Keep both. Never silently overwrite or delete anything.
- Everything arrives complete: slides, notes, captions, settings and options. Ready-made content that is already in the app is not sent again.

3. HOW IT TRANSFERS
- Compress the data well. A single play is only 1 to 2 KB compressed, so use one normal QR code whenever it scans reliably.
- For more data, show a sequence of changing codes. Use a proven method, such as fountain codes, so the scanner can start at any moment, and missed or repeated frames do not matter. The sender repeats until the user closes it.
- Find the best size, error correction and speed by measuring, not guessing. Prefer reliable scanning on an ordinary phone over a theoretical maximum speed. Show an honest time estimate.
- Custom floor photos and chosen thumbnails are much larger. Leave them out by default, say so clearly, and use the normal look on the other side. Offer to include them only with the estimated time, and suggest normal file sharing if it would take too long.
- Include a version and an integrity check. Add items only when everything has arrived correctly. Damaged, unrelated or newer-format codes show a clear message and change nothing.

4. DEVICES
- Android can show and scan. Fedora and Windows can show codes, and scan with a webcam if there is one. Without a webcam, explain it simply and suggest sharing a file instead.
- Ask for the camera only when Scan is pressed. Handle refusal kindly. Never save or send camera images.
- Use native, offline libraries whose licenses allow redistribution. Do not add internet permission for this feature.
- Keep the existing file sharing and MP4 export exactly as they are.

5. TEST IT PROPERLY
- Automated tests: every type of content, one item, 10, 100 and 500 items, accents, missing, repeated and out of order frames, damaged codes, duplicates and older data. What arrives must be identical to what was sent.
- Test the real images too: generate the codes, blur, tilt, resize and darken them, and confirm that the scanner reads them. Use a virtual camera or webcam where possible.
- Check light and dark themes, small phones, large screens and all languages.
- An emulator cannot prove that a real phone camera works well. Say so clearly, and give me a short list of tests to do with two real devices: one play, ten plays, everything, a dark room, and phone to PC.

FINISH
Use it as someone who has never seen it. Sharing everything must take no more than three taps, and receiving it no more than three. Simplify anything that takes longer. Run all the tests, update PROGRESS.md, commit and push the branch, and build a beta for Android and Fedora. Then show me screenshots, the measured time for one play, ten plays and everything, and tell me honestly what could not be tested. Wait for my approval before merging into main.

THE 4.2 BRIEF (2 January 2027)

You are on my Windows PC. Do everything below in order, in one go: release the current Playmaker for Windows, redesign Practice, make the animations far more human, redo all the examples with them, make everything fast and light, rewrite the README, and then merge and release it if it is truly good.

RULES
- Run git fetch --all --tags first. Keep any local work safe on its own branch. Read AGENTS.md, SPEC.md, PROGRESS.md and DECISIONS.md, and follow the branch rules there, except where this brief gives you permission.
- Never force push, rewrite history, delete branches or use my real saved plays for testing.
- Save this brief in SPEC.md and a checklist in PROGRESS.md. Do one thing at a time, test it, commit it and push it, because the session can end at any moment.
- Think very deeply and make no mistakes. Never say something works unless you saw it work. Don't stop to ask me between parts unless you are truly blocked.

SPEED IS A RULE, NOT A LAST STEP
This app once fell to 1 to 6 FPS on this RTX 5060 laptop, because the close views painted themselves again and again and the app used the Intel graphics. That must never happen again.
- Before changing anything, measure the installed release: FPS, slowest frames, paints per frame, memory, which GPU is used, opening times and app size, in every 3D view, including Footwork and Ball Handling.
- Measure again after every animation change. If something makes a view clearly slower or heavier, fix it before continuing. Never leave it for later.
- Add automatic tests that fail if a view repaints more than once per frame, or if memory keeps growing.

PART 1: RELEASE 4.1.0, OUT OF BETA
- I approve merging feature/qr-share into main. Merge it with a merge commit, run all the tests, and set the version to 4.1.0, without beta.
- Build and install the real Windows app with Build-Windows.cmd. Test what was never tried on a real Windows PC: QR scanning with the webcam, practice sounds, keeping the screen on, full screen presentation, printing, video beside a move, file opening, and updating from the older version without losing plays. Fix what fails.
- Publish v4.1.0 as a normal release, marked as latest, with Playmaker-Windows.exe and simple installation steps. Remove "Windows is coming soon" from the README.
- Build the Fedora package from the same commit on GitHub's free Linux machine, if that works, and add it.
- The Android signing key is only on my Fedora system. Never create another one. On the release page, link to the last signed Android version and say that the new one is coming.

Then tag main as before-4.2, push the tag, and create the branch version/4.2 for everything below.

PART 2: REDESIGN PRACTICE
I don't like it. It is cluttered, and even one practice feels like too much. Use it yourself first, write down everything that competes for attention, and rethink it instead of moving buttons around.
- The Practice page is a calm library: clear cards with name, date or team, total time and a few small pictures. Folders work as in the other sections and are easy to find. At the moment I could not even tell that practices can have folders.
- Opening a practice shows one clean list of activities, the total time, and one main button: Start. Each row shows only a picture, a name and the minutes.
- One clear Add button opens the library when needed. It should not fill the screen all the time.
- Notes, equipment, groups, drills and other options appear only after tapping an activity. Undo, print, share, duplicate and templates stay available without always being visible.
- Changing minutes and order is direct and quick, with mouse and touch.
- While a practice runs, show only the current activity, the time left, what comes next and very few large buttons.
- A coach must be able to build a 60-minute practice in under two minutes without help. Keep every existing practice and function.

PART 3: MORE HUMAN AND FLUID ANIMATIONS
This is one serious push based on real movement, not more small corrections by hand. Cinema now uses only 10 short captures, and dribbling and passing are mostly calculated.

Real movement:
- On my Desktop there is a mocap folder or a zip file with Anderson Rohr's free basketball pack: 23 clips at 60 fps, including dribbles, passes, defense, layups and shots. Find it, and unzip it outside the repository if needed. If it is missing, tell me and continue with the other sources.
- Its terms allow commercial use but not redistributing the pack. Never put its original files in git or in a release. Ship only the small, processed data our characters need, and record the source and terms in DECISIONS.md.
- Add more clips from the CMU Motion Capture Database, which we already use, including its basketball dribbling (subject 06) and other basketball and sports subjects. Use other sources only if their license clearly allows this use.
- Install free tools such as Blender if you need them to read the files.
- Clean every clip: remove shaking and sliding feet, mark foot and ball contacts, and adapt it to our body.

Make it flow:
- Choose the best matching clip and moment for what the player does: speed, direction, turn, stop, ball hand and next action. Research motion matching, inertialized transitions, foot locking and motion warping, and choose the simplest and lightest approach that gives excellent results. Avoid patented local-phase methods.
- Each action prepares the next one: slow down before a stop, drop the hips before a change of direction, look before a pass, and recover after a shot.
- Use the whole body. The head and eyes lead, the hips and shoulders follow, arms and clothing settle slightly later, and the weight is always over the correct foot.
- Add variety, so players never move like copies.
- Make the ball feel heavy and real: hand contact, spin, bounce height and timing.
- Dribbling, passing and catching, defensive slides, starts, stops, cuts and shots need the most attention.

Limits:
- The coach's positions, paths, order and timing never change, feet never slide, and 2D and 3D still match.
- In Footwork and Ball Handling, correct technique and exact foot placement come first. Use the captures for hips, trunk, arms, head and rhythm.
- First make one sequence excellent: dribble, stop, pass, cut, catch and shoot. Compare closely spaced frames and video with the real clip and the old version. Expand only if it is clearly better. Where the old movement is still better, keep it and tell me.
- Use the same movement in Classic where it fits its look.

PART 4: MAKE THE EXISTING FEATURES FEEL BETTER
Do not add new sections. Improve what is there:
- Smooth, quick transitions between screens, slides, 2D and 3D, and camera angles.
- A camera that moves gently with the play and never cuts off the action, with the fixed angles still available.
- Smooth scrubbing, including backwards, and true slow motion.
- Natural sounds for the ball, shoes and net, off by default.
- Every drag, tap and menu responds immediately, and loading never freezes the screen.
- Find other rough edges in every section, list them by how much they would annoy a coach, and fix the worst ones first.

PART 5: REDO ALL THE EXAMPLES
Remake every ready-made example so that it shows the new animations at their best: the example plays, the coaching plays, all Footwork lessons, drills and common mistakes, and all Ball Handling movements.
- Review each one from several angles and up close. Improve its paths, timing, spacing, technique, notes and captions, not only its appearance. Replace weak examples with better ones, and remove duplicates.
- The technique must be correct and follow FIBA rules. Check it against real coaching references.
- Choose the style, camera and floor that make each one look best, and make new, beautiful thumbnails from the best moments.
- Never change or overwrite examples that a user already has in their library or has edited. Offer the new ones separately.
- Translate every new text into all the app's languages.

PART 6: MUCH FASTER AND LIGHTER
Now make a dedicated pass over the whole app, with the new animations included.
- Targets on this PC, full screen, in Cinema, with 10 players, fans, shadows, energy wall and captions: the full refresh rate of the screen, no visible stutters, exactly one paint per frame, and the RTX GPU in use. Every other view must have plenty of power to spare.
- Use clearly less memory than the version measured at the start, even with more movement data. Return the memory when a 3D view closes. Nothing may grow during an hour of use.
- Keep the movement data compact, load it only when needed, and share it between players. Do the heavy work once, in advance, instead of on every frame.
- Also measure an Android configuration similar to a Redmi Note 12 Pro+ 5G, opening the app, large libraries, practices, searching, suggested defense, comparing moves, video beside a move, QR sharing and video export.
- The branch ChatGPT-performance has unmerged work, such as lighter shaders and faster dragging. Bring over only the parts that are still useful, proven and safe.
- Find the biggest cost, fix it, measure again, and repeat until only real limits remain. Never reduce visual quality, movement, features or tests to improve the numbers.
- Show honest numbers before and after.

PART 7: README AND ARCHITECTURE
- Move everything technical out of the README into ARCHITECTURE.md: architecture, data model, diagrams, rendering, performance, project structure, building, tests and how to extend the app. Keep it accurate for this version, and link to it once at the end of the README.
- Rewrite the README as a beautiful showcase of everything the app can do, for a coach who knows nothing about programming. Use mostly pictures with very few words.
- Start with the name, one sentence, large download buttons for each system, and one impressive picture or short animation.
- Then show every feature with real, new images from the finished app: drawing plays, formations, options, automatic defense, highlights, Classic and Cinema, the energy wall, captions, Footwork, comparing moves, video beside a move, Ball Handling, reads and drills, Practice, Present, Courtside, teams, player mode and quizzes, printing, videos, folders, QR sharing and backup, on PC and phone.
- Use short looping animations where movement matters. Keep the page fast to load and the files reasonably small.
- Every image must be sharp, well composed, consistent and from the real app, in light and dark. Use invented names only. Check the finished page on GitHub.

PART 8: MERGE AND RELEASE, ONLY IF IT IS GOOD
You may merge version/4.2 into main without asking me, but only if all of these are true:
- The new animations are clearly better than the old ones in side by side videos, and nothing looks worse.
- All the speed and memory targets are met in the installed Windows release, not only in tests.
- All tests pass, older plays and files open, and no feature is missing.
- You used every section as a new coach and found no serious problem.

If they are all true, merge with a merge commit, run all the tests on main, tag it v4.2.0, build and install the Windows version, and publish it as the latest release in the same way as 4.1.0. If any is not true, do not merge. Publish it as a pre-release and tell me exactly what is missing. If only one part is not good enough, leave that part out and merge the rest.

AT THE END
Send me:
- Videos of the same play, lesson and ball movement before and after.
- The new Practice screens and the README link.
- A simple table of FPS, memory and size before and after.
- What was merged and released, what was left out, and how to go back to the version before.
- The exact commands to build and add the signed Android app and, if needed, the Fedora package from my Fedora system.
- What still looks weak, and your honest opinion on whether more animation work is worth it.
