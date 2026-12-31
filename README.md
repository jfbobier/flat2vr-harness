# flat2vr-harness

A knowledge base and a test harness for turning flat-screen games into VR games, written for people **and** for coding
agents.

- **[`kb/`](kb)**: what works, what fails and why, organised by problem (camera, stereo, FOV and culling, post effects,
  HUD, ...), independent of any one game. Start with [`kb/new-game-triage.md`](kb/new-game-triage.md).
- **[`harness/`](harness)**: drive a Windows game PC from Linux or WSL over SSH: screenshots, keyboard and gamepad
  input, the OpenXR simulator's head pose and eye captures, logs, build and deploy. **No MCP server**: SSH and plain file
  protocols only, so there is nothing extra to install or approve on the game PC.
- **[`.claude/skills/`](.claude/skills)**: Claude Code skills that use the two: run the harness, triage a new game,
  prepare a release.

## Where the knowledge comes from

1. Entries marked **[ours]** describe what we built or measured, including the dead ends. The first two mods used
   a native console-to-PC port with a Vulkan renderer and a D3D game with a proxy DLL. Later work on first-person
   ports showed how to [reuse TV stereo or render paired views](kb/stereo.md) and
   [aim independently with a controller](kb/input.md).
2. A read-only scan of open-source VR mods and emulators. Entries from there are marked **[source]** and cite
   `repo@commit path:line`. See [`kb/sources.md`](kb/sources.md) for what was read and when.

## Using it with an agent

Open the repository in Claude Code. [`CLAUDE.md`](CLAUDE.md) holds the operating rules (the game PC is somebody's live
desktop; what never to do; how to test). Ask for a triage ("triage motion blur in this game") or a harness task; the
skills load the relevant knowledge-base pages.

The repository ships no `.claude/settings.json` and no pre-approved commands: every command still goes through your own
permission settings.

## Status

Draft (first pass). The knowledge base holds our own lessons and a first read of nine projects (emulators with VR,
engine-wide injectors, shader-level stereo; see [`kb/sources.md`](kb/sources.md)). The harness is generalised from the
scripts used for the two mods, and every command has been run against a real game PC (see
[`harness/README.md`](harness/README.md)).

## Licence

Code (harness, skills): MIT, see [`LICENSE`](LICENSE). Knowledge base text: [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
The scanned projects keep their own licences; the knowledge base describes their techniques in its own words and links to
them, it copies no code.
