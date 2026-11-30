---
name: f2v-harness
description: Drive the Windows game PC from this repo's harness (harness/f2v) to build, launch, give input, move the simulated headset, capture eye images and read logs. Use for any task that runs, tests or inspects the game on the game PC.
---

# Using the harness

1. **Pick the profile.** `ls harness/hosts/*.env` (not `example.env`). If there is none, ask the user for the game PC's
   SSH target and paths and write one from `harness/hosts/example.env`; it is git-ignored.
2. **Check before acting.** `harness/f2v -p <profile> doctor`, then `gpu`.
   - GPU busy, or the user said they are playing: **only** `log` and `scan`. Stop there.
   - Desktop locked: screenshots, keys and mouse fail; use `pad` if the mod has a pad file, or ask the user to unlock.
3. **Before input:** `shot` and look at it. Anything other than the game in front, or the player in the middle of
   something: ask first. `focus` brings the game forward without input; `key` and `mouse` refuse (`nofocus`) when
   Windows will not let the game come forward, so nothing lands in another application. `pad` needs no focus.
4. **Before `launch`, `kill` or `deploy`:** tell the user, in one line, what you are about to start or stop.
5. **Typical loop:**
   ```
   f2v -p P sync && f2v -p P build          # send changed sources, build on the PC
   f2v -p P deploy                          # stops the game, backs up once a day, installs
   f2v -p P launch --sim MYMOD_VR=1         # simulator runtime for the game process only
   f2v -p P daemon start                    # once per logon, for shot/key/mouse
   f2v -p P key Space; f2v -p P state       # or pad "cross" 150
   f2v -p P head 30 0; f2v -p P xrshot out/yaw30.png
   f2v -p P scan 'warning|error|WATCHDOG' 40
   ```
6. **Evidence:** check the log's timestamp (`log` prints its name); compare captures with
   `harness/analysis/imgmetric.py`; report what was built, what was simulator-verified, and what needs the headset.

Protocols and setup details: `harness/README.md`. Testing practice: `kb/01-testing-without-a-headset.md`.
