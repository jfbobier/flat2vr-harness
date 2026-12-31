# Developing and testing without a headset

> Most of the work can be done and checked with a simulated headset, scripted input and image captures. Keep the
> real headset for comfort, feel and the timing bugs the simulator never shows.

## The loop **[ours]**

```
orchestrator (Linux / WSL, the agent)  --SSH-->  game PC (Windows, GPU, the game, an OpenXR simulator)
   build, deploy, launch, input, head pose, captures, logs, metrics
```

- **OpenXR simulator runtime, chosen per process.** Set `XR_RUNTIME_JSON` to the simulator's manifest in the game's
  environment only. Nothing is written to the registry, no admin rights, and the user's real runtime stays the system
  default. Check the manifest names the right DLL.
- **Drive the simulator through its file protocol, no MCP server.** The simulator we used reads a head-pose command file
  (position in metres, angles in **radians**) and a screenshot request file, and writes the projection layer's eye images
  to a BMP. A shell wrapper converts degrees and fetches the image.
- **The simulator runs inside the game process.** Its preview window belongs to the game's process, so "the main window
  of the process" may be the simulator's. Find the game window by its title.

## Driving a Windows desktop from SSH **[ours]**

- **SSH sessions have no desktop** (session 0): fine for files, builds, logs and off-screen GUI rendering, useless for
  screenshots and input.
- **A resident daemon in the interactive session** does screenshots and input (`SendInput`). Start it once with a
  scheduled task that runs in the logged-on session; it watches a request file. One resident process, so no new window
  steals focus per request.
- **A locked screen blocks screenshots and `SendInput`.** Input through a file the game's input layer reads (a pad
  file: tokens like `cross`, `r1`, `rx=200`, held for N ms) works even when the screen is locked, and does not depend on
  focus. Build one in when you own the input layer.
- **Two remote shells, two quoting rules.** `cmd` and PowerShell SSH shells differ: send scripts as files (scp) rather
  than long one-liners. In `cmd`, `echo 30 0> file` treats `0>` as a redirect, and `|` inside an SSH string becomes a pipe.
- **Scheduled-task command lines are limited to about 260 characters**: launch through a batch file when you need many
  environment variables.
- **Exclusive fullscreen minimises on focus loss.** Use windowed or borderless on the test PC.
- **On Windows 11 a console started from a scheduled task opens in Windows Terminal**, even with `-WindowStyle Hidden`:
  a visible window on the user's desktop. Start desktop tasks through `conhost.exe --headless <command>`.
- **A background process often cannot take the foreground.** `SetForegroundWindow` can fail silently, and input then
  goes to whatever window is in front: one key press of ours landed in the user's file manager. Attach to the
  foreground window's input thread for the switch, **check the foreground window afterwards and send nothing if it is
  not the game**.
- **Verify that each environment variable reached the game.** A launcher chain passed some variables and silently
  dropped another (the mod's own per-game prefix got through). Log env-driven settings at start-up.
- **Control files polled by time and size:** changes written with scp were not noticed by such a reader (the same files
  written by a command on the PC were). Write control files with a command on the PC, or have the reader use a sequence
  number in the content.

- One harness profile per variant (dev build, packaged build through the player's launcher). The desktop daemon learns
  the game window's process name when it starts: restart it after switching to a profile whose executable has another
  name, or focus and keys miss the window. The pad file needs no focus at all.

## Telling game states apart **[ours]**

- Count 3D frames: a per-second counter of the uploads of the main camera's constant buffer is about 30 or 60 in gameplay
  and 0 in title screens, menus, comics and movies. Combine it with screenshot stability (static or not) for a reliable
  `state` command.
- A scripted path from the title screen to gameplay (title, Continue, skip cut-scene) is the base of every scenario.
  Mark each step with the current telemetry line count so you can cut the log per step.

## Captures and metrics **[ours]**

- **Capture what the headset gets** (the compositor's eye images), not the desktop mirror.
- **Desktop screenshots are downscaled and noisy**; for A/B tests of sharpness use native-resolution dumps of the eye
  image with a static camera.
- Metrics that were enough: mean luminance, mean gradient (sharpness) of the game area, mean absolute difference between
  two images. A pass that halves luminance when skipped is a bloom/exposure chain; a pass that only changes images while
  the camera turns is motion blur.

## Testing independent aim **[ours]**

Use an offline spawn with a wall, a separate save profile and a weapon with a visible ammunition count.
Record head, weapon and view angles, pointer position and a capture from the same step. Let tracking settle.
The example below uses degrees of yaw, positive right, with a **head-relative** simulator hand command.

| Step | Head | Relative hand | Expected change from neutral |
|---|---:|---:|---|
| Centre | 0 | 0 | Baseline for both angles |
| Point and fire | 0 | +18 | Weapon +18, view 0, ammunition drops and impact near the pointer |
| Hold aim and look right | +10 | +8 | Weapon still +18, view +10 |

- Leaving the relative hand at +18 in the last step moves the simulated weapon with the head. For an absolute
  pose API, keep the hand fixed instead. Check the weapon's world heading, since the pointer should move on screen.
- **Measured.** A simulated 10° head turn moved the view from −88.42 to −78.42 degrees with weapon yaw
  near −70.42. Repeat on the other hand, include pitch and pause/resume, then drop hand tracking to check
  head aim. Keep the first test away from the game's turn limits. This checks [aim logic](camera.md#independent-hand-aim-ours),
  leaving physical tracking, latency and comfort for a headset.

## Testing stereo with image patches **[ours]**

- On a stationary frame, compare equal-sized eye images before any asymmetric lens crop. Match small textured
  patches along a scanline. Record the signed displacement on a nearby object, a distant surface and flat UI.
  Confirm eye order with a known left/right pattern. Movement between alternating eyes can masquerade as depth.
- **Measured.** In a 1440 × 405 side-by-side preview, disparity magnitudes were 16 pixels on the weapon, 3 on
  the floor and 0 on the score. These values depend on resolution and scene. Identical eye counters can hide a
  duplicated mono image. For [centred sights](stereo.md#delayed-flips-and-centred-sights-ours), expect the
  images to agree until the weapon is lowered, then check that depth returns. Avoid particles and repeated
  textures that give ambiguous matches.

## Dev hooks inside the mod **[ours]**

Build these in early; they turned days of guessing into minutes:

- **Pass log**: on a flag file, log the next N draws and dispatches with shader hashes, render-target size, MRT count
  and depth state. It gives the frame structure (shadow maps, G-buffer, lighting, post, UI canvas, composite).
- **Skip list**: a file of shader hashes whose draws or dispatches are not executed, re-read every second.
- **Constant-buffer and camera dumps** on a flag: compare dumps at two camera poses to find view matrices, light
  directions and camera fields.
- **Gate dev hooks behind one environment variable** and keep them off the hot path in release builds (no mutex or file
  check per draw).

## Bisecting **[ours]**

A crash that appears with the mod: confirm the unmodded game never crashes there, then turn features off one at a time
in the simulator (the user can advance the game by hand while you flip settings). The faulting address staying the same
across settings and dumps says it is deterministic; the feature whose removal makes it disappear is the lead.

## What the simulator did not show **[ours]**

- A deadlock that only a faster PC plus a real runtime triggered (timing).
- Comfort: amplified head motion, disorientation in unusual camera modes, HUD readability at the headset's edges.
- The headset's real field of view and its asymmetry. Ask the user for the runtime's numbers in the log.

Make the default log good enough to diagnose these from a user's run (see [stability](stability.md)).

## Etiquette **[ours]**

The game PC is usually the user's own. Say before you launch or stop the game; a scripted run that restarts the game
looks like a crash to someone watching the headset.

## Checking what really reaches the runtime **[ours]**
- Do not rely on "does it look right to the user?": copy the image just before it is released to the runtime into a
  staging texture, map it, write a small BMP every couple of seconds (decimated 4x is enough) and log its average
  brightness. It shows at once whether frames are black, whether both eyes are there, and the fade-in at a level start.
- Convert a BMP for viewing with any converter (ffmpeg reads it). Keep this behind a flag file or a variable, off by
  default.
- A mirror of the headset picture in the game's own window gives a free screenshot through the harness
  (`f2v shot`); it shows one eye, which is enough to judge overlays.

## From other projects **[source]**
- **A "VR maths without a headset" switch** runs the VR shaders and transforms with no runtime at all: a quick desktop
  check. `hrydgard/ppsspp@b00192d54b GPU/Vulkan/GPU_Vulkan.cpp:236`.
- **A button that writes a greppable marker into the log** with a telemetry snapshot ("press when you see it") ties a
  tester's observation to the log. `amwatson/CitraVR@f71bf657d5 src/android/app/src/main/jni/vr/vr_main.cpp:598`.
- **Live knobs:** layer density, radius and angle polled from system properties every 500 ms, tuned while wearing the
  headset; a file polled the same way does it on PC. `amwatson/CitraVR@f71bf657d5 src/android/app/src/main/jni/vr/layers/GameSurfaceLayer.cpp:39`.
- **Step through hypotheses in the headset:** one button press moves the camera injection to the next candidate
  register until the view follows the head. `amwatson/CitraVR@f71bf657d5 src/android/app/src/main/jni/vr/vr_main.cpp:1310`.
- **Automated hypothesis search with a savestate:** patch one candidate, load the savestate, render, count primitives,
  screenshot when the count changes, next candidate; restart on crashes. `CarlKenner/dolphin@b457afd609 Source/Core/Core/ARBruteForcer.cpp:1`.
- **Make one thing flash:** select a projection or layer index and make its draws flash, to identify it on screen.
  `CarlKenner/dolphin@b457afd609 Source/Core/VideoCommon/VertexShaderManager.cpp:402`.
- **Kill switches per override** (projection, view, each matrix) to bisect a misrender in the headset.
  `praydog/UEVR@4ee5c6b616 src/mods/VR.cpp:2655`, `praydog/REFramework@22c713cef9 src/mods/VR.cpp:3819`.
- **Debug drawing in the headset:** eye frusta, aim rays, the HUD box, the game camera's frustum.
  `CarlKenner/dolphin@b457afd609 Source/Core/VideoCommon/VertexShaderManager.cpp:1108`.
- **Validation layers in the simulator runs:** run configurations that add a graphics debugger, the Khronos validation
  layer or an API-dump layer next to the simulator runtime. `Crementif/BotW-BetterVR@07abe22303 .idea/runConfigurations`.
- **Interactive shader hunting:** keep a sorted set of the shaders used in the current scene (cleared after 60 s
  without input, so it reflects the location but stays stable while stepping); step through it and give the selected
  shader a marking mode: **skip**, **pink** (solid colour, for passes whose skipping would blank everything downstream),
  **mono** (no eye separation for that draw; in VR: centre-eye matrices in both eyes) or **original**. `bo3b/3Dmigoto@b52b130412 DirectX11/HackerContext.cpp:749`.
- **Mark to disk, hot reload, hold to compare:** marking writes a decompiled `<hash>` override file next to the game;
  one key recompiles and reloads all overrides live; holding another shows the unfixed game. `bo3b/3Dmigoto@b52b130412 DirectX11/Hunting.cpp:1101`.
- **Frame analysis:** log every call of one frame and dump chosen resources after each draw, files named by draw
  number and shader hashes; a usage report lists each shader's partner shaders, textures and targets.
  `bo3b/3Dmigoto@b52b130412 DirectX11/FrameAnalysis.cpp:1948`. A draw reading a freed resource shows up in such a dump.
- **State from screen pixels:** comparing a few pixels at fixed positions against stored values detects menus or
  cut-scenes when no game flag is available (engine-independent, fragile against UI changes).
