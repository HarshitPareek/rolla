# Dev notes

Personal notes for working on Rolla. The public project page is the [README](../README.md).

## Building Rolla with Claude Code

### One-time setup on your Mac
1. Install Apple's developer tools (gives you Swift): `xcode-select --install`
2. Install Claude Code if you haven't (see https://docs.claude.com → Claude Code).
3. Optional, to regenerate the art: see "Regenerating the art" in the README.

### Starting a session
```
cd ~/Developer/Rolla
claude
```
`git` saves a snapshot after every step, so if something breaks you can go back.

### First message (how this project started)
> Read CLAUDE.md carefully, look at the files in Resources/frames and reference/,
> then start **Milestone 1 only**. First tell me your plan in simple steps,
> then do it. When it's done, tell me exactly how to test it and wait for my OK.

### After each milestone
- Test it yourself the way Claude Code tells you.
- Something wrong? Describe what you SEE ("he floats above the dock", "the dog is blurry").
- Happy? Say: "Looks good, commit it and start the next milestone."

### Quick commands
- Build: `./scripts/build_app.sh`
- Run: `open build/Rolla.app`
- Release build (no bark files, zipped): `./scripts/build_app.sh --release`
- Install: drag `build/Rolla.app` into Applications

## Adding Rolla's real bark

No code changes needed: the app picks up any bark file at build time.

1. Record Rolla barking on your phone.
2. Trim it to about 0.5–1 second: only the bark, no silence before it.
3. Copy it to your Mac (AirDrop works).
4. Save it in `~/Developer/Rolla/Resources/Sounds/` as **`bark.m4a`**.
   - Allowed formats: `.m4a`, `.wav`, `.mp3`, `.aiff`.
   - Use a lowercase name starting with `bark` and a lowercase extension. The build
     script only copies files named like that.
   - More than one bark? Name them `bark1.m4a`, `bark2.m4a`, …; he picks one at random
     on each click.
5. Quit Rolla (menu bar paw → **Quit Rolla**).
6. Rebuild and open:
   ```
   cd ~/Developer/Rolla
   ./scripts/build_app.sh && open build/Rolla.app
   ```
7. Check the file made it into the app:
   ```
   ls build/Rolla.app/Contents/Resources/Sounds
   ```
8. Click Rolla. You should hear the bark, slightly faster or slower each time (±8%).
   No sound? Check that **Bark Sound** is ticked in the menu.
9. If you installed Rolla in /Applications, copy the new `build/Rolla.app` there again.

### Keeping it private or making it public
`.gitignore` has the line `Resources/Sounds/bark*`, so git ignores your recordings and
they never go to GitHub. Check with `git status`: the bark file should **not** be listed.

To publish them later, delete that line from `.gitignore`, then:
```
git add Resources/Sounds && git commit -m "Add Rolla's real bark" && git push
```
