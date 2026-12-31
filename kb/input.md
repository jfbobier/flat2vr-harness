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

## Motion controllers through an existing pad layout **[ours]**

- **Where it works.** A port already polls a pad for menus and gameplay. Bind OpenXR actions at that boundary.
  One port initialised its legacy motion library successfully but always reported zero connected controllers.
  Check that the player input routine actually receives a changing pose before investing in that path.
- **Bindings.** Use the selected hand's `/input/aim/pose` for [independent aim](camera.md#independent-hand-aim-ours).
  In this example the right hand fires by default. Left-handed aim changes the pose source and swaps the two
  trigger actions. Movement, turning, grips and face buttons stay on their original hands.

| Quest Touch input | Example action | Original pad prompt |
|---|---|---|
| Right A / B | Confirm or jump / back or interact | Cross / Circle |
| Left X / Y | Reload or pick up / switch weapon | Square / Triangle |
| Left / right stick | Move / turn | Left / right stick |
| Left / right stick click | Sprint / melee | L3 / L1 |
| Right / left trigger | Fire / sights | R1 / R3 |
| Left / right grip | Cover / grenade | L2 / R2 |
| Both grips + right stick | Directional pad | D-pad |
| Left Menu or A + B | Pause | Start |
| Both stick clicks | Recentre | Mod shortcut |

- **Pitfalls.** Suppress the individual buttons or turn axis during a chord. On Index, left A/B fill the X/Y
  roles. A simple controller profile may only navigate menus. Keep the ordinary pad usable. Merge buttons and
  favour the stronger stick deflection over an idle axis. Expire stale input on focus loss.
- **Slow game ticks.** A trigger tap can fall between two game polls. We held its logical press for at least
  100 ms in a slow simulator run. A longer press can fire extra rounds. Check short taps and held fire separately.
- **Verify.** Trace the translated button state, confirm and back out of a menu, fire with each selected hand
  and check ammunition. Check the pause and recentre chords for stray actions. Simulator shots verify the game
  path. Check each physical controller profile and button feel separately.

## A headset with no controllers: merge the real gamepad **[ours]**
- **Symptom:** with a tracked-hands headset the mod's move and turn come from controller thumbsticks that do not exist;
  the game's own gamepad still fires (triggers go straight to the game) but its sticks do nothing, and the mod's own
  "walking stick" value overwrote the pad's left stick with zero.
- **Fix:** where the mod reads its move and turn values, if the VR controller gives nothing use the first real gamepad's
  left stick for move and right stick for turn (read the game's original XInput function, radial dead zone about 0.24,
  rescaled), so the pad drives the mod's existing head-relative movement and turn code.
- **Verify:** walk and look with the pad in the headset; with a VR controller present its stick must still win.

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
