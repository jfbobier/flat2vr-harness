# Harness: drive a Windows game PC from Linux or WSL

```
orchestrator (Linux / WSL: you or an agent)              game PC (Windows: GPU, game, OpenXR simulator)
  f2v  ── ssh / scp ──────────────────────────────────▶  OpenSSH server (session 0: files, builds, logs, tasks)
                                                          scheduled task /IT ──▶ desktop session
                                                             daemon.ps1: screenshots, keyboard, mouse
                                                             the game (+ the simulator inside its process)
```

No MCP server and nothing resident besides one hidden PowerShell daemon: everything is SSH, scp and small files.

## Set up the game PC (once)
1. **OpenSSH server** (Windows optional feature) with key-based login for your user. Either default shell works
   (`cmd` or PowerShell): `f2v` wraps every command in `cmd /c`.
2. **An OpenXR simulator** for headset-free testing: a desktop OpenXR runtime that shows both eyes in a window and accepts
   head poses and capture requests through files. The one we use is
   [elliotttate/OpenXR-Simulator](https://github.com/elliotttate/OpenXR-Simulator): take an official build there, or
   the exact build we tested (with its C++ runtime and a relocatable manifest) from this repository's
   [releases](https://github.com/jfbobier/flat2vr-harness/releases). Do **not** register it as the
   system runtime: `f2v launch --sim` selects it for the game process only (`XR_RUNTIME_JSON`), so the player's real
   runtime stays untouched and no admin rights are needed.
3. Stay logged on: the desktop session is where the game, screenshots and input run. A locked screen blocks
   screenshots and keyboard/mouse input (`doctor` tells you); a pad file still works.

## Set up the orchestrator
- `ssh`, `scp`, `awk`, `tar`; `ffmpeg` to convert captures; `python3` with `numpy` for `analysis/`.
- Copy `hosts/example.env` to `hosts/<name>.env` (git-ignored) and fill it in. Select it with `-p <name>` or
  `F2V_PROFILE=<name>`.
- `f2v -p <name> doctor` checks SSH, the remote shell, the work folder, the desktop lock, the game, the simulator, the
  daemon and the GPU load.

## Commands
Run `harness/f2v --help`. The main ones:

| Command | What it does |
|---|---|
| `doctor` | health check (read-only apart from creating the work folder) |
| `gpu` | GPU load and memory: is somebody playing? |
| `launch [--sim] [VAR=VAL ...]` / `kill` | start the game in the desktop session with extra environment / stop **only** the profile's game processes |
| `daemon start\|stop\|ping` | the desktop daemon |
| `focus`, `shot`, `key NAME [MS]`, `mouse DX DY` | bring the game forward, screenshot, key press, mouse motion (input goes only to the game window, and only once it is verified to be in front) |
| `pad "TOKENS" [MS]` | write gamepad tokens to the mod's pad file (works with the screen locked) |
| `head YAW PITCH [ROLL [X Y Z]]`, `xrshot` | simulator head pose (degrees, metres) and the eye images it composes |
| `log`, `scan REGEX [N]`, `state` | newest log, matching lines, static/moving plus a telemetry line |
| `sync`, `build`, `deploy` | send changed sources, build on the PC, install the result (backing up once a day) |
| `run "CMD"`, `bat < file`, `put`, `get`, `desk script.ps1` | escape hatches |

## Protocols (for mods and tools)
- **Daemon:** one request line in `<F2V_DIR>\req.txt` (written as `req.tmp`, then renamed), answer in `done.txt`
  (`ok`, `nogame`, `nofocus`, `err ...`). Requests: `shot <png>`, `focus`, `key <Name> [ms]`, `mouse <dx> <dy> [steps]
  [ms]`, `ping`, `quit`. Desktop tasks start through `conhost.exe --headless`, so no console window appears.
  It reads the game window's process name and title prefix from `daemon.cfg`.
- **Simulator:** `head_pose_command.json` (`x y z` metres, `yaw pitch roll` **radians**) and `screenshot_request.json`
  (`{"eye": "both", "layer": "projection"}` -> `screenshot.bmp`) in its data folder (`%LOCALAPPDATA%\OpenXR-Simulator`).
- **Pad file (build it into your mod's input layer):** one line of tokens, read every input sample; empty = released.
  `f2v pad` writes it **on the PC** (`>file echo tokens`), not with scp: a reader that polls the file's time and size
  missed scp-written changes. Pass the variable that names the file under the name the game really receives (a
  launcher may drop some variables: log the value at start-up).
  Tokens we used: `cross circle square triangle l1 r1 l2 r2 l3 r3 options up down left right` and axes `lx= ly= rx= ry=`
  (0..255, 128 = centre). It is the most reliable input path: no focus, no desktop, no lock-screen problems.

## Analysis
- `analysis/imgmetric.py A [B]`: luminance, gradient, Laplacian variance, top-1 % edges, difference (A/B tests).
- `analysis/matfind.py DUMP...`: rotation matrices, projections and camera-dependent fields in buffer dumps.

## Rules
The operating rules for agents are in [`../CLAUDE.md`](../CLAUDE.md): screenshot before input, say before launching
or killing, logs only when the PC is busy, back up before overwriting.

## Status
Every command has been run against a real game PC (Windows 11, cmd SSH shell) with this version: `doctor`, `gpu`,
`daemon`, `focus`, `shot`, `key`, `mouse`, `pad`, `launch --sim`, `kill`, `head`, `xrshot`, `state`, `log`, `scan`,
`sync`, `build`, `deploy`, `desk`, `run`, `bat`, `put`, `get`. Not yet run against a PowerShell SSH shell.
