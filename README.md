# Rolla 🐕 — how to build him with Claude Code

## One-time setup on your Mac
1. Install Apple's developer tools (gives you Swift):
   `xcode-select --install`
2. Install Claude Code if you haven't (see https://docs.claude.com → Claude Code).
3. Optional, to regenerate the art: see "Regenerating the art" below.

## Start
```
cd ~/path/to/Rolla
git init && git add . && git commit -m "Starting files for Rolla"
claude
```
`git` saves a snapshot, so if Claude Code breaks something you can go back.

## First message to paste into Claude Code
> Read CLAUDE.md carefully, look at the files in Resources/frames and reference/,
> then start **Milestone 1 only**. First tell me your plan in simple steps,
> then do it. When it's done, tell me exactly how to test it and wait for my OK.

## After each milestone
- Test it yourself the way Claude Code tells you.
- Something wrong? Describe what you SEE ("he floats above the dock", "the dog is blurry").
- Happy? Say: "Looks good, commit it and start Milestone 2."

## Optional: his real bark
Record Rolla barking → put it in `Resources/Sounds/` (instructions in that folder).

## Regenerating the art
The sprites are drawn by code in `art/make_dog.py` (needs Pillow). Homebrew's Python
blocks a plain `pip3 install`, so Pillow goes in a project-only virtual environment
(`.venv/`, ignored by git):
```
cd ~/Developer/Rolla
python3 -m venv .venv                              # one time
.venv/bin/pip install -r art/requirements.txt      # one time
.venv/bin/python art/make_dog.py                   # writes Resources/frames/*.png + art/preview_sheet.png
```
Delete `.venv/` to remove Pillow completely.

## Quick commands (once Milestone 1 is done)
- Build: `./scripts/build_app.sh`
- Run: `open build/Rolla.app`
- Install: drag `build/Rolla.app` into Applications
