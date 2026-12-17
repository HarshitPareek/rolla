# Rolla

A pixel-art desktop pet for macOS, modelled on my real dog Rolla, a black-and-white
Indian street dog. He lives at the bottom of your screen: he walks around, naps, climbs
onto your windows, chases your cursor and barks when you click him.

![Rolla's animation frames: walking, lying down, sleeping and the happy front pose](art/preview.gif)

## Features

- **Lives on your desktop:** walks along the top of the Dock, lies down, blinks and naps,
  all in a floating window that never steals focus.
- **Walks on your windows:** jumps onto the top edges of open windows, walks along them,
  turns or hops down at the ends, and falls when a window closes. He never stands on an
  edge that's hidden behind another window.
- **Rides along:** drag a window he's standing on and he stays on top of it.
- **Reacts to the cursor:** turns to look at it, sometimes chases it along the floor,
  wakes up if you wiggle it near him while he sleeps, and looks happy if you rest it on him.
- **Click to pet:** he barks and sits up facing you with his tongue out. Drag him to pick
  him up; let go and he drops.
- **Keeps a schedule:** sleeps a lot more between 11 pm and 6 am.
- **Menu bar paw** (also on right-click): Show/Hide, Pause, Size (Small / Medium / Large),
  Follow Cursor, Walk on Windows, Bark Sound, Start at Login, Quit. Settings are remembered.
- **Light on your Mac:** about 2% CPU while walking and under 0.5% while resting. No
  special permissions: no Accessibility, no Screen Recording.

## Installing

1. Download `Rolla-1.0.zip` from the
   [latest release](https://github.com/HarshitPareek/rolla/releases/latest) and unzip it.
2. Drag `Rolla.app` into your **Applications** folder.
3. Open it. A paw appears in the menu bar and Rolla appears above the Dock.

Rolla needs **macOS 13 (Ventura) or newer** and runs natively on both Apple Silicon and
Intel Macs.

### "Apple could not verify Rolla is free of malware"

The first time you open it, macOS will probably refuse with a warning like this. That's
because Rolla **isn't notarized**. Notarization means Apple scans and approves the app,
and it requires a paid Apple Developer account (99 USD a year), which this hobby project
doesn't have. The app is only signed "ad hoc", so macOS doesn't know who made it. The
full source code is in this repository if you'd like to check it or build it yourself.

To open it anyway:

- **macOS 15 (Sequoia) and newer:** try to open Rolla once and close the warning. Then go
  to **System Settings → Privacy & Security**, scroll down to the message about Rolla and
  click **Open Anyway**. Confirm with your password. You only need to do this once.
- **macOS 13 and 14:** in Applications, **right-click** (or Control-click) `Rolla.app`,
  choose **Open**, then click **Open** in the dialog. (Apple removed this shortcut in
  macOS 15, so use the method above there.)

If you can't see the paw in the menu bar on newer macOS, check
**System Settings → Menu Bar** and allow Rolla.

## Building from source

You need Apple's developer tools (`xcode-select --install`). No Xcode project and no
third-party packages are needed; it's a plain Swift package.

```
git clone https://github.com/HarshitPareek/rolla.git
cd rolla
./scripts/build_app.sh          # builds build/Rolla.app (universal: Apple Silicon + Intel)
open build/Rolla.app
```

To install your own build, copy `build/Rolla.app` into `/Applications`.
`./scripts/build_app.sh --release` makes the zipped release build.

### Regenerating the art
The sprites are drawn by code in `art/make_dog.py` (needs Pillow). Homebrew's Python
blocks a plain `pip3 install`, so Pillow goes in a project-only virtual environment
(`.venv/`, ignored by git):
```
python3 -m venv .venv                              # one time
.venv/bin/pip install -r art/requirements.txt      # one time
.venv/bin/python art/make_dog.py                   # writes Resources/frames/*.png + art/preview_sheet.png
```
Delete `.venv/` to remove Pillow completely.

## How it works

- **The dog is a tiny window.** Rolla is a borderless, see-through floating window
  (`NSPanel`) that sits above normal windows on every Space and never takes keyboard focus.
  The app has no Dock icon, only the menu bar paw.
- **A small "brain" runs on a timer.** About 10 times a second (20 while he's running or
  in the air) it decides what he's doing (walking, lying down, sleeping, being happy,
  jumping), moves his window a little and picks the next animation frame. Moods switch
  at random every few seconds.
- **Windows become floors.** Twice a second Rolla asks macOS where the other windows are
  (positions only, never their contents or titles, which is why no permission is needed).
  Each window's top edge becomes a platform, minus any part covered by a window in front
  of it. His floor is the highest platform under his feet, or the top of the Dock.
  Gravity, jumps and falls are simple physics on top of that. While you hold a mouse
  button down with Rolla on a window, he tracks just that one window in step with the
  display, so he stays glued to it while you drag.
- **The cursor** is read each tick (`NSEvent.mouseLocation`), which also needs no permission.
- **The art is code.** Every frame is drawn by a Python script (`art/make_dog.py`) on a
  48×48 pixel grid using one fixed palette, then scaled 2×. The app scales only by whole
  numbers with nearest-neighbour filtering, so the pixels stay sharp at every size.

## Known limitations

- **Not notarized** (see Installing), so macOS warns the first time you open it.
- **Short delays:** when a window closes or moves without you holding the mouse button
  (for example a window that resizes itself), Rolla notices on the next scan, up to half a
  second later.
- **Riding lags by about one frame**, because Rolla reads a window's position after macOS
  has already moved it. Very fast drags can leave him a hair behind.
- **One screen at a time:** with several displays he stays on the one he's on and doesn't
  walk across to the others (you can drag him over).
- **Only windows on the current Space** count, and full-screen apps have no top edge to
  stand on. Windows whose top edge is too close to the menu bar are skipped, so he never
  pokes into it.
- **He only jumps onto edges up to about 250 px above him.** He can still land on higher
  ones if you drop him there.
- **The bark is a system sound** ("Pop") in the release build. To use a real bark, add
  your own recording and build from source. The ±8% variation changes speed, not pitch.
- **Start at Login remembers where the app is.** Move `Rolla.app` to Applications
  *before* turning it on.

## Tech used

- **Swift** and **AppKit**, built with **Swift Package Manager** from the terminal plus a
  small shell script that assembles the `.app` bundle (no Xcode project).
- **Core Graphics** window list (`CGWindowListCopyWindowInfo`) for the window platforms.
- **Core Animation** layers with nearest-neighbour filtering for sharp pixel art, and a
  display link for smooth window riding.
- **AVFoundation** for bark playback and **ServiceManagement** (`SMAppService`) for
  Start at Login.
- **Python** with **Pillow** to generate all sprite frames from code.

## License

[MIT](LICENSE) © 2026 Harshit Pareek
