# Cut-scenes, menus and movies

> Not everything should be in 3D around the player. Menus, title screens, comics, pre-rendered movies and many
> cut-scenes are better on a flat screen in front of the player, and the mod needs to know which state it is in.

## State detection **[ours]**
- **3D-frame counter:** count uploads of the main camera's constant buffer per second (around the game's frame rate in
  gameplay, 0 in menus, comics and movies). Cheap, reliable, no game knowledge beyond one buffer layout.
- **Camera-mode detection by FOV:** distinct camera modes often use distinct FOV ranges (flight markedly narrower than
  walking in our case). Use thresholds with hysteresis.
- Use the state to switch the layer (3D projection vs flat quad), to turn transforms and skip lists on only in gameplay,
  and to recentre on the way back into 3D.

### A stereo image can still be a menu **[ours]**

- For a port with a [TV stereo mode](stereo.md#reuse-a-stereoscopic-tv-mode-ours), track two facts separately.
  Does the frame contain two valid views? Has the player look routine recently accepted tracked input?
  Use a projection layer during active
  control with valid poses. Otherwise show a screen, using one eye-specific quad per view when a pair exists
  or the same image for both eyes for a flat movie. Clear stale look deltas when control resumes.
- **Pitfall.** A paused or scripted scene can still draw the world twice. A short input timeout can also
  mistake a GPU stall for a cut-scene. Log control age with layer changes. Test a movie, menu, spawn, pause
  and resume, then repeat under load. We exercised a flat movie fallback. Check actual stereo video separately.

### Go flat automatically below N 3D draws **[source]**
- A decaying count of 3D draws per frame (halved every frame); below a threshold (15) the frame is shown on a flat
  curved screen. Menus, movies, loading and 2D sections need no detection at all. A per-game list forces flat for games
  that break in VR, and a key toggles it.
- Source: `hrydgard/ppsspp@b00192d54b Common/VR/PPSSPPVR.cpp:584`, `:635`.

### A theatre on compositor layers with its own loop **[source]**
- Render the game unchanged into a swapchain the emulator treats as its window, show it as quad or cylinder layers,
  and run the VR loop on its own thread, resubmitting the latest image: head tracking stays at the display rate whatever
  the game's frame rate, and text stays sharp (layers are sampled once by the compositor).
- Placement: the screen follows head yaw but not pitch (a pitched canvas "stayed at an angle for the session"); a drag
  with the controller over a sphere around the viewer; depth on a stick; a horizontal-axis lock.
- Source: `amwatson/CitraVR@f71bf657d5 src/android/app/src/main/jni/vr/layers/GameSurfaceLayer.cpp:278`, `hrydgard/ppsspp@b00192d54b Common/VR/VRRenderer.cpp:146`.

## Flat screen **[ours]**
- A quad layer at a comfortable distance, showing the game frame as is. Keep it from stage 1 of the project.

## Movies **[ours]**
- A looping movie froze the game: on end of file the player seeked each stream to its start, the next pass delivered no
  packets, and the demuxer spun forever (seek, end, seek: millions of file reads) without a frame or an end event, while
  the game waited for the end. Fix: one whole-file seek to the start; plus a guard that ends the movie when a loop pass
  delivers no packets.
- Log every movie open, loop and end: a "freeze during a cut-scene" is then diagnosable from the user's log.

## From other projects **[source]**
- **A per-cut-scene policy table** (first or third person, panning, camera input) keyed by the cut-scene's name from an
  event-system hook, with a button that overrides it per cut-scene. "In game" = the camera hook fired in the last few
  frames and no pause screen is open. `Crementif/BotW-BetterVR@07abe22303 src/game/botw/game_state.cpp:117`.
- **A stereo cinema screen:** render at window size with a fixed projection and no head motion but keep the eye
  separation, and show it on the UI layer as a 3D screen. `praydog/UEVR@4ee5c6b616 src/mods/vr/FFakeStereoRenderingHook.cpp:5134`.
- **Render-twice designs must exclude movie updates**, or movies play at double speed ([stereo](stereo.md)).
- **A 3D theatre from depth:** cut-scenes rendered by the engine (not movies) could get depth-based stereo on the flat
  screen for the cost of one post pass ([stereo](stereo.md)). Not tried.
