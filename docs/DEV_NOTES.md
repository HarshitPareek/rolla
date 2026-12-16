# Dev notes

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
