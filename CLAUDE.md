# Rolla — a desktop pet of my real dog, for macOS

Rolla is my dog (a black-and-white Indian street dog). This project turns him into a
little pixel-art pet that lives on my Mac screen: he walks around, sleeps, climbs onto
windows, follows my cursor and barks when I click him.

## About me (the user) — how to work with me
- I'm a final-year CS student, still learning Swift and macOS development.
- After each milestone, explain what you did in **simple language, step by step**.
  When you use a technical term (e.g. NSPanel, run loop, code signing), explain it in one
  plain sentence the first time.
- If I'm asking for something that's a bad idea, tell me straight. Don't sugarcoat it.
- Ask me before big decisions (new dependencies, changing the art style, deleting files).
- Work **one milestone at a time**. When a milestone is done, show me how to test it,
  then stop and wait for my OK before starting the next one.

## What's in this folder right now

```
Rolla/
├── CLAUDE.md               ← this file (the plan)
├── README.md               ← notes for me, the human
├── prototype/
│   └── DesktopDog.swift    ← working-idea prototype (single file, run with `swift`)
│                              NOT tested on a real Mac yet — expect small compile fixes
├── Resources/
│   ├── frames/             ← 16 sprite frames, 96x96 PNG, transparent, dog FACES RIGHT
│   │   walk_0..3.png       ← side view walking
│   │   idle_0..3.png       ← lying down, head up (idle_2 = blink)
│   │   sleep_0..3.png      ← lying, eyes closed, "z" floating up
│   │   happy_0..3.png      ← FRONT-facing, sitting, tongue out, head tilt (shown on click)
│   └── Sounds/             ← put bark sound(s) here (see Sounds/README.md)
├── art/
│   ├── make_dog.py         ← generates ALL frames from code (Pillow). Source of truth for the art.
│   ├── slice_sheet.py      ← cuts a sprite sheet into separate frame PNGs
│   ├── preview.gif, preview_sheet.png
└── reference/              ← real photos/video stills of Rolla (side, front, top, behind)
```

### How the prototype works (keep this design, just make it proper)
- A borderless, transparent, non-activating `NSPanel` at `.floating` level shows the dog.
  `collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]`.
- A `Timer` ticks 10x/second: moves the window a few pixels and shows the next frame.
- Simple state machine: `walk`, `idle`, `sleep`, `happy`. Random switching every few seconds.
- Frames are drawn facing right; facing left = mirrored copy made in code.
- Click = happy (front pose). Drag = pick up; release = he falls back down ("gravity").
- Right-click = Quit. App has no Dock icon (`.accessory` activation policy).

## Rules for the art (important)
- **Don't change how Rolla looks** (markings, colours, proportions) unless I ask.
  His look: black head with a white blaze that widens into a white, grey-freckled muzzle;
  big black nose; amber droopy eyes; black floppy ears with folded tips; white neck/chest;
  black saddle running down his side; separate black rump patch; thin white sickle tail;
  white speckled legs. See `reference/`.
- **New frames must be made by extending `art/make_dog.py`**, reusing its palette `C`,
  48x48 canvas, 2x scale (96x96 output), auto-outline and shading in `Pic.finish()`,
  dog facing right. Never hand-paint frames in a different style, and never use AI images.
- After changing the art, run `python3 art/make_dog.py` and show me `art/preview_sheet.png`.
- Keep pixel art **sharp**: draw with nearest-neighbour scaling only. Note: setting
  `magnificationFilter` on an `NSImageView`'s layer may NOT work. Use a plain `NSView`
  with `wantsLayer = true`, set `layer.contents` to a `CGImage`, and set
  `layer.magnificationFilter = .nearest`. Only scale by whole numbers (1x, 2x, 3x of 48px).

## Tech choices
- Swift + AppKit (no Electron, no SwiftUI needed for the pet window; SwiftUI is OK for a
  settings window if useful). Target macOS 13+.
- Build with **Swift Package Manager** from the terminal + a script that wraps the binary
  into a real `.app` bundle. No Xcode project file needed (I may not have full Xcode).
  Check what's installed first (`xcode-select -p`, `swift --version`).
- No third-party dependencies unless you ask me first.
- Don't request Screen Recording or Accessibility permissions; nothing below needs them.

---

## Git & GitHub — follow these the WHOLE time
This is a **public** GitHub repo and part of my portfolio, so keep the history clean.

**Commit rules**
- Commit after every small step that **builds and works** (not only at the end of a
  milestone). Never commit code that doesn't build.
- Commit messages: short, present tense, say what changed — e.g.
  `Add menu bar icon with Quit item`, `Fix blurry sprites with nearest-neighbour scaling`.
- **Push to GitHub after every commit** (`git push`).
- When a milestone is done and I've said OK: commit, then tag it
  (`git tag milestone-1 && git push --tags`).
- Never commit: `build/`, `.build/`, `*.app`, `.DS_Store`, `__pycache__/`, `.swiftpm/`,
  passwords, tokens or API keys.
- Never force-push, rewrite history, or delete branches without asking me first.
- Before each commit, tell me in one line what you're committing.

## Milestone 0 — Set up git and GitHub (do this first)
1. If this folder isn't a git repo yet, run `git init -b main`.
2. Create `.gitignore` with the "never commit" list above.
3. Check the GitHub CLI: `gh --version` and `gh auth status`. If it's missing or I'm not
   logged in, tell me the exact commands (`brew install gh`, then `gh auth login`) and wait.
4. **Before anything goes public, show me the list of files that will be uploaded and
   ask for my OK.** Point out especially:
   - `reference/` — real photos of my dog that also show my house and street,
   - anything in `Resources/Sounds/`.
   I'll decide whether those go public or into `.gitignore`.
5. Ask me which license I want (suggest MIT, and explain in one line what it means),
   then add a `LICENSE` file.
6. First commit (`Initial commit: prototype, sprites, art generator`), then create the
   repo and push: `gh repo create rolla --public --source=. --remote=origin --push`.
7. Give me the repo link.

## Milestone 1 — Turn the prototype into a proper Mac app
1. Run the prototype first: `swift prototype/DesktopDog.swift Resources/frames`. Fix any
   compile errors so I can see the dog working before restructuring.
2. Create a Swift package `Rolla` (executable target). Split the code into files, e.g.
   `main.swift`, `AppDelegate.swift`, `PetController.swift` (state machine + movement),
   `PetView.swift` (drawing + mouse), `Sprites.swift` (loading/mirroring frames),
   `Settings.swift` (UserDefaults).
3. `scripts/build_app.sh` → produces `build/Rolla.app`:
   - `Contents/MacOS/Rolla`, `Contents/Resources/frames/*`, `Contents/Resources/Sounds/*`
   - `Info.plist`: name Rolla, bundle id `com.harshit.rolla`, `LSUIElement = true`
     (no Dock icon), minimum macOS 13.
   - App icon: make `Rolla.icns` from `happy_0.png` (scale up with nearest-neighbour,
     then `iconutil`).
   - Ad-hoc sign it: `codesign --force --deep -s - build/Rolla.app`.
   - Load frames from `Bundle.main.resourceURL` (not the current directory).
4. Menu bar icon (`NSStatusItem`, SF Symbol `pawprint.fill`) with:
   Show/Hide Rolla · Pause · Size (Small 48 / Medium 96 / Large 144) ·
   Follow cursor (on/off) · Walk on windows (on/off) · Bark sound (on/off) ·
   Start at login (`SMAppService.mainApp`) · Quit.
   Save all settings in `UserDefaults`.
5. Keep right-click on the dog → same menu.

**Test:** `./scripts/build_app.sh && open build/Rolla.app` → Rolla walks along the bottom
of the screen, paw icon in the menu bar, every menu item works, settings survive a restart.

## Milestone 2 — Bark when I click him
- On click (not drag): play a bark + show `happy` for ~2 s.
- Play any `Resources/Sounds/bark*.{m4a,wav,mp3,aiff}`. If there are several, pick one at
  random. Use `AVAudioPlayer`; vary the pitch/speed slightly (±8%) so it doesn't feel robotic.
- If no bark file exists, fall back to a built-in system sound (`NSSound(named: "Pop")`).
- Cooldown ~0.6 s so spam-clicking doesn't stack sounds. Respect the "Bark sound" toggle.

**Test:** click him → bark + happy face; with no sound files → system sound; toggle off → silent.

## Milestone 3 — Follow / react to the cursor
Read the mouse position each tick with `NSEvent.mouseLocation` (no permission needed).
- **Looks at it:** when idle or sitting and the cursor is within ~300 px, face toward it.
- **Chases it:** if "Follow cursor" is on and the cursor sits roughly at his level (within
  ~150 px above his floor) and more than ~60 px away, he sometimes (not every time) starts
  a `run`: walk animation at faster frame rate and ~2x speed toward the cursor. Stops ~20 px
  away and does `happy`. Gives up after ~6 s. Cooldown between chases so he isn't annoying.
- **Wakes up:** if he's sleeping and the cursor wiggles close (within ~80 px), he wakes
  (idle, then walks).
- **Hover = pet:** cursor resting on him for ~1 s → `happy` (no bark).

**Test:** each behaviour above, plus turning "Follow cursor" off stops chasing.

## Milestone 4 — Walk on top of windows
- Every ~0.5 s read window positions with `CGWindowListCopyWindowInfo([.optionOnScreenOnly,
  .excludeDesktopElements], kCGNullWindowID)`. Window bounds are available **without**
  Screen Recording permission (only window titles need it — we don't use titles).
- Keep only normal windows: `kCGWindowLayer == 0`, alpha > 0, not Rolla's own process,
  width > 100 px.
- Convert coordinates: CoreGraphics uses top-left origin of the main display; AppKit uses
  bottom-left. `appKitY = mainScreenHeight - cgY`. Each window's **top edge** becomes a
  "platform" (a horizontal line segment he can stand on).
- The list is ordered front-to-back: cut away the parts of each top edge that are hidden
  behind windows in front of it, so he never stands on a covered edge.
- His floor = the highest visible platform directly under him that is at or below his feet;
  otherwise the bottom of the screen (`visibleFrame.minY`, i.e. top of the Dock).
- **Gravity:** if his platform disappears (window closed, minimised, moved away) he falls
  with acceleration and lands.
- **Riding:** if the window he's standing on is dragged, he moves with it.
- **Edges:** at the end of a platform he either turns around or jumps down (random).
- **Jumping up:** sometimes, when a window's top edge is near him and not too high
  (≤ ~250 px), he jumps onto it in an arc.
- New art needed: add `jump_0` (crouch), `jump_1` (stretched in the air) and `fall_0`
  (legs down, ears up) **by extending `art/make_dog.py`** in the same style. Show me
  the preview sheet before using them.
- Multi-monitor: use the screen he's currently on.

**Test:** open a few windows: he lands on them, falls when a window closes, rides a
dragged window, jumps up and down, never stands on a hidden edge. "Walk on windows" off →
bottom of the screen only.

## Milestone 5 — Polish
- Smooth animation speeds per state (walk faster frames, sleep slow).
- Sleeps more at night (local time 11pm–6am).
- CPU check: idle CPU use should stay low (< 2–3%). Don't redo window scans every tick.
- Rewrite `README.md` as a portfolio-quality project page: the `art/preview.gif` at the
  top, what Rolla does, a features list, how to build/run/install (copy to /Applications),
  how it works (short "architecture" section in plain words), and tech used.
  Move my personal "how to use Claude Code" notes to `docs/DEV_NOTES.md`.
- Final commit, tag `v1.0`, push, and create a GitHub release with the zipped `Rolla.app`
  (`gh release create v1.0 ...`). Ask me before publishing the release.

## Done means
`Rolla.app` opens with a double-click, lives in the menu bar, starts at login if enabled,
and does everything above without asking for any special permissions. The public GitHub
repo has a clean commit history, a tag for each milestone, a good README and a v1.0 release.
