# Input and recentre

> The player keeps a gamepad (or gets motion controllers); the head adds a second camera input. The two must not fight,
> and the player must be able to recentre at any time.

## Recentre **[ours]**
Offer all of these:
- a button chord held for under a second (both sticks pressed: rarely used by games);
- a keyboard key;
- the runtime's own recentre (OpenXR reference-space-change event; apply it a fraction of a second later, once the
  runtime has moved the space);
- automatically when coming back into 3D from a menu.

## Head and stick together **[ours]**
- With the head composed into the render camera ([camera](camera.md)), the right stick keeps turning the game camera
  exactly as in the flat game; the head adds on top. Nothing to merge.
- With a head-to-stick loop, the player's stick must be folded into the loop's reference, otherwise they fight; and
  movement direction follows the head.

## Scripted input for testing **[ours]**
A pad file the input layer reads (tokens held for N ms) drives the game from the harness, even with the screen locked
([testing](01-testing-without-a-headset.md)).

## Motion controllers
Not done by us.

## From other projects **[source]**
- **Two recentres:** "recentre view" stores the inverse of the head's yaw only; "recentre horizon" the inverse of the full
  rotation; the runtime's reference-space-change event resets the standing origin. `praydog/UEVR@4ee5c6b616 src/mods/vr/FFakeStereoRenderingHook.cpp:4745`.
- **Mod-owned turning:** snap or smooth turn adds to the mod's own yaw (or to the controller's control rotation).
  `Crementif/BotW-BetterVR@07abe22303 src/game/botw/camera/camera.cpp:390`.
- **Motion controllers into a gamepad game:** write controller state into the pad structure the game reads; turn the
  controller's pose into the gamepad's gyro and accelerometer values; hook the game at its decision points ("can this
  weapon hit") for motion melee and throwing. `Crementif/BotW-BetterVR@07abe22303 resources/BreathOfTheWild_BetterVR/patch_CTRL_ButtonInput.asm:8`.
- **Pointer input** from the controller ray crossing an aim plane at a set distance. `CarlKenner/dolphin@b457afd609 Source/Core/VideoCommon/VRGameMatrices.cpp:428`.
- Pitfall: input is not updated on frames the mod skips to render the second eye. `praydog/UEVR@4ee5c6b616 src/mods/VR.cpp:1383`.
