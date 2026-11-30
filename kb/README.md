# Knowledge base

Organised by problem; every page applies to any game. Entries marked **[ours]** were built or measured by us
(including dead ends); **[source]** entries come from reading other projects' code, cited as `owner/repo@commit
path:line` (see [sources](sources.md)).

| Page | The question it answers |
|---|---|
| [new-game-triage](new-game-triage.md) | what to find out before writing VR code |
| [00-approach](00-approach.md) | where to get in: source port, emulator, proxy DLL, engine injector, shader wrapper |
| [01-testing-without-a-headset](01-testing-without-a-headset.md) | the simulator, scripted input, captures, metrics, dev hooks |
| [camera](camera.md) | making the head move the view, third-person orbit, finding the camera |
| [stereo](stereo.md) | multiview, alternate-eye, mono, depth-based |
| [fov-culling](fov-culling.md) | FOV, projection, culling, FOV lock, asymmetric headsets |
| [post](post.md) | motion blur, depth of field, TAA, screen-space effects |
| [hud-ui](hud-ui.md) | finding UI draws, screen-fixed and world-locked HUD |
| [lighting-shadows](lighting-shadows.md) | lighting and shadows tied to the camera |
| [cutscenes-menus](cutscenes-menus.md) | state detection, flat screen, movies |
| [performance](performance.md) | frame rate, resolution, pacing between game and headset |
| [input](input.md) | recentre, head and stick, motion controls, scripted input |
| [comfort](comfort.md) | what makes it pleasant or sickening |
| [stability](stability.md) | hardening the headset loop, logging, crash triage |
| [packaging](packaging.md) | installing, restoring, configuration, release hygiene |

Page format: problem, symptoms, how to confirm it, techniques (most robust or generic first), dead ends, how to verify.
