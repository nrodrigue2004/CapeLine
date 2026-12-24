# Overhaul Plan (nate, 2026-12-24)

PAUSED 2026-12-24 (nate: "do one at a time"; Slowdraw first). Resume when Slowdraw is done or nate says so.
Branch `claude/project-thread-v9rg83`, from gaps156. ONE build at the end, no partial builds, before and after
pictures along the way. Fair, fluid, fun, on phone and PC.

## Done
- 28 childish side quests benched (`Config.SideQuests.bench`, by id, reversible). `SideQuestPlan.state` says
  "locked", "bench"; a hero already on one may finish it; the giver does not stand (`giverOpen`); the Rogues File
  drops their villains' pages; AutoTest skips them; `allDone` does not ask for them. **NOT TESTED YET.**

## Do first on resume
1. Tests that count chains and pages need the bench: tests/rogues_test.luau (75 villains, 106 pages, a page per chain),
   first30_test, side_content_test, park_sites_test, gaps122_test, polish_b_test, mission_qa_test, audit.luau, run.luau
   (search "chains"). Then lint, callcheck and a place build. Check villain portraits still match their pages.
2. Baseline suite at gaps156, stopped at 9 of 24 shards: 1, 3, 4, 6 and 8 pass; 2 and 7 never finished (Lune froze 8
   times each, no result); 5 has 11 failures, all in "H8: weekly episodes: Monday reset, rotation, steps and the event
   mix" (likely stale since gaps147 moved Hero Pass season 1 to 2026-12-21; not checked). 9 to 24 not run.

## Then, in order
- A. Darken the lines of kept chains that still read young (Wind-Up Lane, Fan Mail, Perfect Street).
- B. Kiddish feel: JuiceFx confetti, coin bursts, dazed stars, medal stamps and word pops become embers, dust and
  sparks; heavier sounds; shorter, darker cutscenes; adult voices; robot uniforms, trees and city palette muted.
- C. Rustjaw Prime redesigned in art/blender/bosses.py (dark rusted hunched junk titan, molten core; same rig segments,
  pivots and target spheres, 16,000 tris at most); the other bosses' palettes darkened.
- D. Bosses: climb giants, rip parts off, better and harder attacks; the whole game slightly harder, the first
  minutes still welcoming. Tests pin solo 90 to 150 s and crowd 60 to 120 s fights.
- E. New (not in the code yet): limb dismemberment, limbs as thrown weapons, weapon throw, boss climbing, tap battle
  power clash, 60 s rampage timer with dollar damage and a leaderboard, escalating response, private servers.
  Already there, improve only: throwing cars, props and wrecks, grabbing and slamming robots, takedowns, robot shells
  breaking to metal, team combos, fleeing citizens. Cut by nate: flop button, best dive replay.
- F. Prologue rebuilt (nate approved): ceremony torn apart in 5 s, you smash something within 20 s at full power, about
  2 minutes, real play, Skylance's face ripped open to metal, Crane blames you on every screen, title.
- G. PvP, camera, currency, purchases, saves, cheating, empty and full servers, controller, funnel, phone speed.
- H. UI on phone and PC, thumbnails and icon.
- I. Notes, lint, the whole suite, one build. Next Studio number 4451, next build gaps157.
