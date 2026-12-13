# Performance: resolution, frame rate, pacing

> VR needs a high, steady frame rate at a high resolution, rendered once per eye or twice per frame. Most console-era
> games run at 30 FPS at 1080p.

## Frame rate **[ours]**
- **Look for a community frame-rate patch first.** The cap is often not vsync, timers or sleeps: in our case it was the
  game's fixed 1/30 s simulation step together with its request for a 30 Hz flip rate. Overriding the flip rate alone
  changed nothing; the community patch rewrote the time-step constants, the flip-rate request and kept some scenes at 30.
- **How we ruled out the usual suspects** (useful when no patch exists): the frame rate with vsync off; frames-ahead
  settings; kernel timer events (none); busy waits (thread sampler: no thread hot in game code); sleeps on the main thread.
  The main thread spent most of each frame in many short job-system waits: the cadence came from the game's own step
  pipeline.

## Resolution **[ours]**
- Console games often render a fixed internal resolution with an "enhanced console" branch at a higher one. Resolution
  patches that force that branch work without faking the console model (faking it crashed the game at start).
- Take the eye image from the game's own display buffer at the game's resolution, before your port or wrapper scales it
  to the window. Supersample down for lower-resolution headsets.
- Check byte order when copying display buffers into swapchain images (a BGRA buffer in an RGBA-typed image swapped red
  and blue).

## Frame pacing between game and headset **[ours]**
- Run the headset loop on its own thread **and its own GPU queue**, so the compositor never waits on the game's submit
  lock and vice versa.
- Copy a game frame to the headset only once its GPU work is done (bounded wait, a few ms); never make the headset queue
  wait on a game timeline value the game may never reach.
- The headset runs at its own rate (90 to 120 Hz) and reprojects game frames (30 to 60 FPS). Log both rates.

## Costs to expect
- Native stereo renders the scene twice; a widened FOV renders more pixels and more objects. A FOV lock set to the
  headset's own FOV is the most expensive and the most comfortable option.

## Reading the frame log before tuning **[ours]**
- Log per second: the pacing out of the runtime's wait call, the time spent waiting for the headset, the time copying,
  and the GPU time per eye. At a 10 ms frame (100 Hz) the GPU shares in the log showed 9.9 ms used: it fits, with no
  headroom. The same game showed 32 fps at a smaller render size in an earlier scene, so a single reading says little;
  note the scene.
- Raising the render size per eye to the headset's target (3600 here) was a one-line ini change; the first step down if
  frames drop is about 10 percent (3200).
- A runtime may run in a half-rate mode when late; check its own per-game stats before assuming the game is slow.

## From other projects **[source]**
- **Tie the pose to the frame by opening the XR frame before emulating it:** wait, locate and begin on the emulation
  thread, end on the render thread with the same poses (an alternative to a pose ring, valid only when emulation and
  present run in lock-step). `hrydgard/ppsspp@b00192d54b Core/EmuThread.cpp:140`.
- **A shared GPU queue needs a lock around every use**, including the runtime's own use in begin, end and swapchain
  calls (a recursive mutex). `hrydgard/ppsspp@b00192d54b Common/VR/VRRenderer.cpp:14`.
- **Run the emulated display at the headset's rate** (72 Hz vblank in VR). `hrydgard/ppsspp@b00192d54b Core/HLE/sceDisplay.cpp:1504`.
- **Request CPU and GPU boost and pick supersampling per headset** (emulation is "nearly always CPU-bound").
  `amwatson/CitraVR@f71bf657d5 src/android/app/src/main/jni/config.cpp:339`.
- **Runtime pitfalls:** an sRGB swapchain drawn through a UNORM view showed "snow along edges"; the negative-height
  image-flip trick is out of spec and newer compositors draw nothing (use the layer image-layout extension).
  `hrydgard/ppsspp@b00192d54b Common/VR/VRFramebuffer.cpp:50`, `amwatson/CitraVR@f71bf657d5 src/android/app/src/main/jni/vr/layers/GameSurfaceLayer.cpp:509`.
- **Submit depth** with the colour layers so the runtime can reproject positionally (grab the scene depth target when
  the engine allocates it). `praydog/UEVR@4ee5c6b616 src/mods/vr/RenderTargetPoolHook.cpp:64`, `Crementif/BotW-BetterVR@07abe22303 src/rendering/renderer.cpp:777`.
- **Let OpenXR own frame pacing:** patch out the game's own vsync waits; on an incomplete frame (pause, a mono capture)
  re-present the last good 3D frame with its own poses. `Crementif/BotW-BetterVR@07abe22303 resources/BreathOfTheWild_BetterVR/patch_RND_RemoveFrameWaits.asm:26`,
  `src/rendering/renderer.cpp:318`.
- **Carry the frame number across threads in the command stream:** tag the frame's last GPU command so the render thread
  knows which pose slot it belongs to; offer early or late synchronisation and a frame-delay compensation setting.
  `praydog/UEVR@4ee5c6b616 src/mods/vr/FFakeStereoRenderingHook.cpp:2840`.
- **Resolution by spoofing the window or view size** to the headset's eye size (with a +1 size nudge when the swap chain
  does not follow: the same trick as ours), or from the runtime's recommended size times a multiplier.
  `praydog/REFramework@22c713cef9 src/mods/VR.cpp:95`, `Crementif/BotW-BetterVR@07abe22303 src/cemu/host_module.cpp:29`.
- **Foveated rendering** where the renderer allows it, with an "exaggerated" mode that makes the regions visible for
  testing. `Crementif/BotW-BetterVR@07abe22303 src/cemu/host_module.cpp:29`.
- **Physics step at the headset's refresh rate** removed jitter in some games ("might break a lot of games").
  `Raicuparta/uuvr@de8e9218f8 Uuvr/VrCamera/VrCamera.cs:46`.
