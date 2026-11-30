# Comfort

> What makes a technically correct VR mod pleasant or sickening.

## Lessons **[ours]**
- **Magnification amplifies head motion.** A picture zoomed by *z* turns the world *z* times faster than the head. Keep
  the rendered FOV close to what the headset shows ([fov-culling](fov-culling.md), FOV lock).
- **Third-person orbit moves the camera when the head turns.** Turning the head swings the camera around the character:
  natural for most players, inherent to centring the character. Offer an orbit amount setting (1 = full orbit, 0 = turn
  in place) for yaw and pitch separately.
- **Do not let the camera go under the character** (clamp the orbit's pitch to a minimum elevation); orbiting under the
  floor is disorienting.
- **Unusual camera modes need extra care.** In flight or after gravity changes, the game's own camera rolls and tumbles;
  a loop that assumes world up turned the view the wrong way. Use the camera's own up.
- **The game steering its own camera** (falls, scripted moments) fights the head: let the game win and recentre once it
  settles.
- **Level horizon** as an option: drop the game camera's up/down angle so only the head pitches.
- **Head translation** (leaning) should move the camera; scale it with the world scale.
- **Motion blur off** by default ([post](post.md)).

## From other projects **[source]**
- **Camera adjust mode, saved per game:** while a key is held, game input is blocked and the sticks move the
  third-person camera's side, height, distance and pitch; a chord resets. `hrydgard/ppsspp@b00192d54b Common/VR/PPSSPPVR.cpp:223`.
- **Flat screens follow yaw, never pitch**; a horizontal-axis lock keeps them level. `hrydgard/ppsspp@b00192d54b Common/VR/VRRenderer.cpp:146`,
  `amwatson/CitraVR@f71bf657d5 src/android/app/src/main/jni/vr/layers/GameSurfaceLayer.cpp:125`.
- **Passthrough as the background** of flat modes on headsets that have it. `amwatson/CitraVR@f71bf657d5 .../GameSurfaceLayer.cpp:427`.
- **Damp shaky game cameras:** low-pass the game camera's pitch, yaw and roll (with angle wrap); optionally freeze its
  position or rotation; skip camera-shake updates and vignettes. `praydog/UEVR@4ee5c6b616 src/mods/VR.cpp:1390`, `praydog/REFramework@22c713cef9 src/mods/FirstPerson.cpp:1801`.
- **Align to the horizon:** project the camera's forward vector onto the ground plane. `Raicuparta/uuvr@de8e9218f8 Uuvr/VrCamera/VrCameraOffset.cs:42`.
- **Motion-sickness aids:** a sky that never rotates (skybox lock), a narrower FOV or a black screen above a speed
  threshold, a magnified "telescope" eye when the game zooms, and a "keyhole" that lets the yaw float within a window.
  `CarlKenner/dolphin@b457afd609 Source/Core/VideoCommon/VR.cpp:188`, `CarlKenner/dolphin@b457afd609 Source/Core/VideoCommon/VertexShaderManager.cpp:2235`.
- **Audio follows the head:** move the audio listener with the head pose like the camera. `praydog/REFramework@22c713cef9 src/mods/VR.cpp:1740`.
- **Window violation:** content that pops out of the screen plane and touches the screen edge is uncomfortable on a flat
  3D screen; push the zero-parallax plane back when it happens (a concern for a 3D theatre mode).
- **A first-person weapon** has its own near plane and FOV; it needs its own depth or scale in stereo.
- **A virtual nose** overlay is a known motion-sickness aid. `BlueSkyDefender/Depth3D@18144f178c Other  Shaders/VirtualNose.fx:7` (CC BY 3.0).
