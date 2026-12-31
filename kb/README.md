# Knowledge base

Organised by problem; every page applies to any game. Entries marked **[ours]** were built or measured by us
(including dead ends); **[source]** entries come from reading other projects' code, cited as `owner/repo@commit
path:line` (see [sources](sources.md)).

For a first-person source port, start by checking for [native TV stereo or paired passes](stereo.md).
Then separate [weapon aim from the view](camera.md#independent-hand-aim-ours), test
[head and hand motion independently](01-testing-without-a-headset.md#testing-independent-aim-ours) and
[count fresh eye images](performance.md#count-fresh-images-separately-from-submissions-ours).
These checks ran in the OpenXR simulator. Headset comfort and controller feel still need physical tests.

| Page | The question it answers |
|---|---|
| [new-game-triage](new-game-triage.md) | what to find out before writing VR code |
| [00-approach](00-approach.md) | where to get in: source port, emulator, proxy DLL, engine injector, shader wrapper |
| [01-testing-without-a-headset](01-testing-without-a-headset.md) | simulated head and hand tests, stereo disparity, captures, metrics, dev hooks |
| [camera](camera.md) | head tracking, independent hand aim, third-person orbit, finding the camera |
| [stereo](stereo.md) | TV stereo, paired Vulkan passes, multiview, alternate eyes, mono, depth-based |
| [fov-culling](fov-culling.md) | FOV, projection, culling, FOV lock, asymmetric headsets |
| [post](post.md) | motion blur, depth of field, TAA, screen-space effects |
| [hud-ui](hud-ui.md) | finding UI draws, screen-fixed and world-locked HUD |
| [lighting-shadows](lighting-shadows.md) | lighting and shadows tied to the camera |
| [cutscenes-menus](cutscenes-menus.md) | state detection, flat screen, movies |
| [performance](performance.md) | packed resolution, fresh eye images, game and headset pacing |
| [input](input.md) | recentre, independent aim, Quest Touch bindings, gamepad fallback |
| [comfort](comfort.md) | what makes it pleasant or sickening |
| [stability](stability.md) | hardening the headset loop, logging, crash triage |
| [packaging](packaging.md) | installing, restoring, configuration, release hygiene |

Page format: problem, symptoms, how to confirm it, techniques (most robust or generic first), dead ends, how to verify.
