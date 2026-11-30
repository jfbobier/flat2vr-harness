---
name: f2v-triage
description: Triage a flat-to-VR problem or a new game against this repo's knowledge base (kb/): identify the entry point, the symptom's likely causes, the techniques to try in order, and how to verify each. Use when the user names a VR problem (camera, stereo, FOV, culling, HUD, motion blur, depth of field, TAA, lighting, cut-scenes, performance, comfort, crashes) or starts on a new game.
---

# Triage

1. **New game:** walk `kb/new-game-triage.md` top to bottom and write the answers into a notes file in the user's mod
   repository (not in this repo): engine and entry point, what the game exposes, what the community already has.
2. **A named problem:** open the matching page in `kb/` (`camera`, `stereo`, `fov-culling`, `post`, `hud-ui`,
   `lighting-shadows`, `cutscenes-menus`, `performance`, `input`, `comfort`, `stability`, `packaging`). Match the user's
   symptom against the page's **Symptoms**, then propose the techniques **in the page's order**, filtered by the entry
   point (`kb/00-approach.md`).
3. **For each technique you propose,** state: why it fits this game, what to measure first (the page's
   "Confirm it" or "Find" steps, done with the harness: `f2v-harness` skill), its known pitfalls and dead ends, and how
   to verify the result.
4. **Prefer what is marked [ours]** when it applies (built and measured); treat **[source]** entries as leads to check
   in that project's code (the citation gives the file and line).
5. **After the work,** add what was learned to the page (format in `CLAUDE.md`): new symptoms, a technique, a dead end.
   Keep it game-agnostic.
