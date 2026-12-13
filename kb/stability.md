# Stability, logging and crash triage

> A VR layer adds a second real-time loop (the headset) to a game that never expected one. Most freezes and crashes
> come from waits that never end, resources freed under the other loop, and timing the simulator never produces.

## Headset loop hardening **[ours]** (from the OpenXR spec and freezes we chased)
- Its own thread and GPU queue ([performance](performance.md)).
- **Every wait bounded:** copy fences (about 50 ms, then skip the frame and log), swapchain image waits (retry, then
  drop and recreate the swapchain after about 2 s).
- If `xrBeginFrame` fails after `xrWaitFrame`, retry the begin **without** a new wait (a second wait without a begin can
  block forever).
- Destroy old swapchains a few frames after replacing them (the compositor may still show them); never pass a null
  swapchain to `xrEndFrame`.
- Free rings and images only when the game's GPU work and every copy using them is done; defer, never wait idle on the
  game's thread (that deadlocked: the headset waited on a game tick that was only submitted after the wait returned).
- Sanitise poses (finite, normalised quaternion) before using them.
- On session exiting or loss, stop submitting and let the game continue flat.
- **A watchdog thread** that logs which stage the headset loop has been stuck in, for how long, with the session state.

## Freezes the simulator never showed **[ours]**
- A loading-screen freeze on a fast PC with a real runtime was a lock semantics mismatch in the port, not the VR layer:
  the console's read-write locks prefer readers, the host's implementation queued new readers behind a waiting writer,
  and the game nested reads. The port's freeze report (which thread waits on which lock, holders) was what found it.
  Lesson: a freeze report listing every thread's wait object is worth building.

## Starting VR at a title or menu screen **[ours]**
- **Mechanism:** a mod that creates the VR session as soon as the game presents its first frame resizes the game's back
  buffer and views while the game is still loading its front end. A game started without its normal launcher (a direct
  single-player start argument, say) sits at a "press a key" screen for a long time, and the resize crashed it at the
  same instruction every run, about 20 s after injection.
- **Fix:** do not create the session (and do not resize anything) until a "gameplay is live" signal exists: the player's
  own entity is present, or a level-loaded flag. Until then draw the flat game untouched.
- **How to verify:** start the game, do nothing at the title screen for a minute (no crash), then enter a level (VR
  starts then). The log should say when the signal arrived.
- **Pitfall:** a launcher-started game may reach gameplay so quickly that the bug never shows; test the bare start too.

## Telling a VR-start crash from the mod's own patches **[ours]**
- Build one switch (an environment variable is enough) that turns off every game-memory read and patch while keeping
  VR running. If the crash is unchanged with it set, the cause is the VR start, not a patch.
- The same crash (instruction, registers) after changing the render size and after turning off each optional feature
  one by one means it is deterministic and independent of them; stop bisecting features and look at *when* VR starts.
- First run the game with no mod at all to the same point ([approach](00-approach.md): compare with the unmodded game).

## Crashes caused by "disabling" things **[ours]**
- Zeroing an effect parameter freed render targets that a later pass still used ([post](post.md)).
- In a D3D game, after a window size change the mod made, the game never resized its swap chain because no real size
  change message arrived (the window already had the size): nudge the window by a couple of pixels and back so the game
  runs its own resize.

## Logging **[ours]**
- **Two levels.** *Basic* (default): start-up, versions, settings, runtime and headset (FOV, resolution, refresh), state
  changes, warnings, freezes, crashes, an exit summary; almost no lines while playing. *Debug* (opt-in): periodic
  telemetry and statistics.
- **Per-frame or per-second flushed lines are not free:** a steady stream of them, flushed each time, choked a USB drive
  until it reported an error and the game froze.
- A run log that ends without the exit summary is a crash or a hang: check the last lines and the watchdog.
- Name logs by start time; always check you are reading the latest one.

## Crash triage **[ours]**
- Same faulting address in every dump, under every setting, never without the mod: deterministic, bisect the features
  ([testing](01-testing-without-a-headset.md)).
- A crash after the exit summary at the same offset in the unmodded game is pre-existing: do not chase it.

## From other projects **[source]**
- Replace invalid poses with identity before submitting: the runtime rejects layers with bad poses. A swapchain that
  never released an image cannot be used in a layer. `hrydgard/ppsspp@b00192d54b Common/VR/VRFramebuffer.cpp:226`.
- **Stall telemetry:** lock-free counters for shader compiles at draw time (the dominant cause of one-off stalls), slow
  game frames and missed VR frames (a gap between frame ends over 1.5x the display period, split into a long wait or a
  long render; gaps over 1 s ignored as pause). `amwatson/CitraVR@f71bf657d5 src/common/stall_telemetry.h:13`.
- **Guard the hooks:** stack canaries around a hooked engine function catch a wrong hook signature; check a virtual
  table under an exception handler before replaying a call; write a crash dump. `praydog/UEVR@4ee5c6b616 src/mods/vr/FFakeStereoRenderingHook.cpp:381`.
- **Every cross-thread wait has a timeout,** and on timeout the frame is rendered normally instead of hanging.
  `praydog/REFramework@22c713cef9 src/mods/VR.cpp:3008`.
- **Known-bad environments to warn about:** HDR output, overlays (frame-rate counters, recording and streaming
  overlays, vendor present layers), frame generation, hardware GPU scheduling. `praydog/UEVR@4ee5c6b616 README.md:48`,
  `Crementif/BotW-BetterVR@07abe22303 src/cemu/host_module.cpp:115`.
- **Wait for the GPU on loading screens** before recording the next frame. `Crementif/BotW-BetterVR@07abe22303 resources/BreathOfTheWild_BetterVR/patch_RND_StereoReplay.asm:671`.
- **Wrapper pitfalls:** an overlay can hand back an unwrapped COM object, so keep a back-pointer in the device's private
  data; never implement one graphics API entry point by calling another (it caused infinite recursion with another
  wrapper and bypassed an overlay's hook). `bo3b/3Dmigoto@b52b130412 DirectX11/HookedContext.cpp:12`, `DirectX11/D3D11Wrapper.cpp:975`.
- **Deadlock detection on your own locks** and a hot key that writes a minidump during a hang; buffered logging by
  default. `bo3b/3Dmigoto@b52b130412 Dependencies/d3dx.ini:41`.
