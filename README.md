# Rolla 🐕 — how to build him with Claude Code

## One-time setup on your Mac
1. Install Apple's developer tools (gives you Swift):
   `xcode-select --install`
2. Install Claude Code if you haven't (see https://docs.claude.com → Claude Code).
3. Optional, to regenerate the art: `pip3 install pillow`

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

## Quick commands (once Milestone 1 is done)
- Build: `./scripts/build_app.sh`
- Run: `open build/Rolla.app`
- Install: drag `build/Rolla.app` into Applications
