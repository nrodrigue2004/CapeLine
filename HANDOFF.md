# Handoff to Claude Duet: Capeline, Mossbell Stand, Slowdraw

Written 2026-12-18 for a fresh Claude in Claude Duet. nate (GitHub `nrodrigue2004`) is finishing all three games there. Read this, then each repo's `CLAUDE.md` and notes.

**Which branch:** in all three repos, branch `claude/project-thread-aacoze` holds the latest code plus this file. Work from it (or merge it into `main` when nate agrees). Never change nate's own docs (build specs, lore doc, playbook, including the copies in `handoff/docs/`); record changes to spec numbers in the repo's `notes/Decisions.md`.

## nate's standing rules (all three games)
- **Goal:** money from good games and as many players as possible. Weigh every call by reach (players, retention, virality) and revenue.
- **Playbook:** every game follows the studio playbook (`handoff/docs/Studio Playbook.md`; original https://claude.ai/artifact/2Qkj3AckZSLqLcbyWLKDcB) (no AI slop in art, UI or wording; calm UI; non-pushy monetization; perf budgets; anti-exploit; FunnelKit analytics; marketing; playtest-to-release gates).
- **Same-day launch:** nate plans to release Capeline, Mossbell and Slowdraw on the same day. Launch audit against the playbook: `handoff/docs/Launch Audit.md` (original https://claude.ai/artifact/5AzyR5Bc8PYGEwkzoK93nQ) (Capeline Exotics are intentional equal sidegrades: pass; Mossbell crates, 2x Coins, revives and rerolls are nate's calls: pass).
- **Phone and PC parity:** every move, QTE and menu works on touch; readable small-screen UI; phone performance (target 30 FPS, client memory under 1.2 GB). No keyboard-only features.
- **Catalog looks:** faces, hair, facial hair and eyes come from the Roblox catalog, never home-made (hard rule, repeated many times). Robots are humanoid; metal shows only when damaged.
- **Errors on screen:** never ask nate for Output logs; the game shows its own errors on screen. (Output is under the Script menu in his Studio.)
- **Questions:** ask with one multiple-choice decision card per question, your pick marked, with a "mix" option where it fits. Keep it short. If a question can wait, put it in the waiting list and keep working.
- **Effort and usage:** Opus, medium effort. Keep usage low: targeted tests per batch, no repeated full suites, no big renders, one short update per batch.
- **Content:** original characters, powers, names and symbols only (inspired by, never copied). Cartoon violence; Capeline has no blood; Slowdraw has had no blood since M11 so it can aim for the Mild rating (nate: no 16+; the older plan said light blood). No free text. Nothing sold changes stats or power.
- **Moderation:** lenient. No automatic bans; speed fails only pull the hero back.
- **Verify before "done":** lint clean, tests pass, place builds. Anything only Studio can prove goes on that game's Studio test list. "Built" is not "verified"; nate's own Studio play is the proof.
- **His PC:** give him short step-by-step lists rather than driving his computer; ask before any computer use.
- Downloads with checked licences are fine for Capeline (noted in `notes/Tools.md`); never spend money or publish without nate's OK.

## Launch plan (all three, same day)
nate plans to release all three on the **same day**. The date is set by the slowest game (Capeline today). Each game still passes its own gates, and ads go out one game at a time as each one passes. The facts and the extra weekly load are in `handoff/docs/Launch Audit.md` ("Launching all three on the same day"), and the top fixes for each game are in the same file.
- **Capeline:** `notes/Soft Launch Plan.md` (playtest week, 2-week quiet launch, KPIs, weekly routine, kill-or-scale), `notes/Launch Checklist.md` (ids, sounds, art, rules), `notes/Store Page.md`, `notes/Playtest Kit.md` (the playtest week and 42 spec checks), `notes/Content Calendar.md`. Copies of the project-file versions are in `handoff/launch/`.
- **Mossbell Stand:** `notes/Launch Checklist.md` (a copy is in `handoff/launch/`), plus `notes/QA Checklist.md`.
- **Slowdraw:** `handoff/Slowdraw Launch Checklist.md` (written for this handoff from the playbook's gates, the ads rule and the repo's `Launch Kit.md`, which holds the store text, icon and thumbnail briefs, clips, rating answers and the friend test).
- In every game, the gates run in this order: Alpha gate (nate plays it on PC and phone), friends bug week, release gate (rating questionnaire, real product ids with Managed Pricing, analytics confirmed, store page, launch extras, nate's OK), quiet launch, then creators and ads. The playbook's "Playtest to release checklist" has the full boxes.

## Reach, ads and analytics (all three games)
North star: as many players as possible, and money from good games. **Retention is the real marketing:** Roblox's homepage ranks games on 28-day retention, session quality, co-play and spend, and **players bought through ads don't count toward that ranking**. So ads only buy a test audience; the opening, the funnel and the return rate are what grow a game.

**Analytics (FunnelKit, already wired in all three).** Each repo has `src/shared/FunnelKit.luau` (same file in every game, never fork it) plus its own `FunnelDef.luau` stage ladder. It gives a Progress funnel, a Returns funnel (sessions 1, 2, 3, 5, 10, 20) and the events `session_start`, `stage_reached`, `session_end` and `first_session_end` (the activity and the reason the player quit). In Studio it prints `[Funnel]` lines; real data shows only from the live game, about 24 h late. Stages: Capeline is Joined, Opening done, Hero created, Level 5, then on to First legacy (plus Opening, Combat and shop funnels in `Analytics`/`AnalyticsHooks`). Mossbell is Joined, First run, 3 runs, First win. Slowdraw is Joined, First dive, First kill, First stunt, First match end, then up to Level 10. Also read Creator Analytics (D1, D7, D28, session length, payer conversion, discovery tab). Kit and guide: `handoff/reach/analytics/`.

**What to watch (starting lines, revise with real data):** under 25% of first sessions end inside 1 minute (act over 35%: fix the opening); 70%+ reach the first real stage (act under 50%); Day-1 return 20%+ (under 15%: no ads until fixed); Day-7 8%+; average session 15+ min; payer conversion 1-3%. The stage where most players stop is always the next fix.

**Launch sequence (playbook, per game):**
1. Friends bug week: 5-10 friends, private, one bug form.
2. Quiet public launch: no ads, a week of FunnelKit and Creator Analytics (Capeline's Soft Launch Plan says 2 weeks).
3. Gate before ads: organic Day-1 return 15%+, no crash in the opening, the Studio list passes on a low-end phone.
4. Creators: reach small and mid creators (10k-100k) in each genre, with early access, a creator code and a creator badge. Pay only a proven few. **nate dropped Rscout (2026-12-18): don't use it, and skip the Rscout lines in the playbook, the audit and the ads playbook.**
5. Paid ads (nate's five-step rule, `handoff/reach/Paid Ads Playbook.md`): Ads Manager, objective Plays, All Players, no targeting at first. Split a daily budget over 5-7 days (10,000 Robux is about 1,400-2,000 a day). Test 2-3 thumbnails and check days 1 and 2. CTR goal 2.5%; under 1.5% by day 2 means the thumbnail is the problem. Pause if over 35% of first sessions end under a minute or under 50% reach the first stage. **nate approves every campaign; never spend Robux without him.** **nate's budget (2026-12-18): about $100 in all, 3,000 Robux per game for the first ad test** (about 430-600 Robux a day over 5-7 days), still following this rule and only after each game passes its gate.
6. Launch-week extras: one launch cosmetic, a free-item code in every clip, an invite-a-friend reward. All cosmetic, never gated on social media. These must be built and checked against Roblox's code and reward rules before launch (only Capeline has a group-join reward today, id not set).

**Store page and content:** a custom icon (one character up close, readable on a phone) and 3 thumbnails, each testing a different idea, all from posed in-game renders (no red arrows, shocked faces, walls of text or AI renders). Capeline's ideas: face-off, the fake-hero twist, destruction. Mossbell's: hero vs swarm vs boss. Also a 30 s tour video and 15-20 s clips that open on the wildest moment (TikTok, Shorts, ads), about 3 a week per live game. One studio-wide Roblox group for all games; no Discord or X for now. Capeline's are in its `notes/Store Page.md`, `notes/Soft Launch Plan.md`, `notes/Launch Checklist.md` and `notes/Content Calendar.md`; Mossbell's in `notes/Launch Checklist.md`; Slowdraw's in `Launch Kit.md`.

**Same-day launch (nate's call):** the launch date is set by the slowest game (Capeline today). Ads still stagger because each game passes its gate on its own. Three games at nate's 3,000 Robux each is 9,000 Robux (the playbook's default was 30,000), three creator lists, 9 clips a week, and about 45 min a day of error and funnel checks for the first two weeks. Details are in `handoff/docs/Launch Audit.md`.

**Live ops:** daily error and funnel reads for 2 weeks. Each week: 3 clips, a small update, and a read of the worst stage. Every 2-4 weeks: a themed update (config-driven events, event thumbnails). Each season: a pass track and a returning-player reward. Change one big thing at a time. Never take away paid items. At 6 weeks, make a kill-or-scale call: if D1 and D7 stay under target after two update cycles, the game moves to maintenance.

**Trend and competitor tools (optional):** BloxScout (free; Pro $10/month) for competitor CCU and chart watching, and RoLearn for genre scores (`handoff/reach/Scout Tools Proposal.md`).

---

## 1. Capeline (open-city superhero action RPG, 30 players)
- **Repo:** `nrodrigue2004/CapeLine`, build **gaps121**, commit `75b5731e` on branch `claude/project-thread-gzctmm`. Branch `claude/project-thread-aacoze` is that exact code plus this handoff and a `handoff/` folder with the lists below. Ignore other branches.
- **Place file:** `Capeline-playtest-gaps121-2026-12-16.rbxl` (nate has it from the old project; rebuild with Rojo below).
- **Design source:** `handoff/docs/Capeline Build Spec.md` and `handoff/docs/Capeline Lore.md` (markdown copies of nate's docs, 2026-12-18; originals https://claude.ai/artifact/CeeEePQMFiY4hBKzbieNLG and https://claude.ai/artifact/N1yhzigxB1BUkaxKRMF66Y), nate's additions in `notes/Decisions.md`.
- **State:** the whole spec is built (5 archetypes, 27 power paths, 216 abilities, missions, side quests, bosses, PvP, creator, HQ, shop, underwater, destruction) and passed 47 polish passes. Most of it is "built, needs Studio": nate has not seen it working. Recent builds (gaps115 to gaps121) fixed start-up hangs (loading card waits for the city, side quest givers build over frames) and began nate's **Storm-style fight redesign**: duel camera with auto lock (gaps116), robots take turns, at most 2 attack at once, server-checked dash-in strikes (gaps117), camera at least 6 studs back (gaps121).
- **Next, in order:**
  1. Confirm nate's gaps121 play: does the city build, do side quests leave "Still loading" (fix from gaps120), is the duel camera distance right (gaps121).
  2. Finish the fight plan in `handoff/Combat Camera Plan.md`: counter cues on robot swings (tap BLOCK in the 0.5 s window), the **takedown move** on dazed robots, camera cuts on supers and finishers (only on your own screen; never freeze a PvP victim), wave pacing, then retune robot damage (balance tests pin it).
  3. Work down "Everything Left" and the Studio lists in `notes/Tasks.md` (lists 820-1219, phone list 940-950).
- **Lists:** "Everything Left" (1,128 lines, every ask nate made, with status) and "Waiting on nate" are copied into `handoff/` on the aacoze branch (snapshot of 2026-12-16; many entries are stale "built, needs Studio"). Rule: every new Capeline ask from nate goes into Everything Left the same turn, in his words, with a status.
- **Open for nate (Claude's picks stand until he says otherwise):** borrowed-skill strength 80% (or 60%); 45 s boss-reward cutoff; boss health per hero 70,000 (NATE TO TUNE); Hero Pass tiers 2,000 XP; Awakening meter max 250 (in since gaps115); Credits x1.4 and Renown x0.35 until soft-launch data; the many "NATE TO TUNE" numbers in `notes/Polish Pass.md`. Launch-day items (publish privately, place ids, Robux products and passes, group, maturity form, 20-tester playtest week) wait for him.
- **Build and test** (tools pinned in `rokit.toml`: Rojo 7.4.4, Lune, selene, stylua, luau-lsp):
  - `rojo build default.project.json -o build/Capeline.rbxl`
  - `tests/run.sh build/Capeline.rbxl` (one Lune run at a time, watchdog; `ONLY=<name>` runs matching tests). The full suite is about 80 minutes in 4 shards (`SHARD=k/4`): run it once per batch at most, never two Lune runs at once, never edit files while a suite runs.
  - `selene src tests`, `stylua src tests` (run twice), `python3 tests/callcheck.py .`
  - Art is Blender-scripted (`art/blender/*.py`); see CLAUDE.md. Meshes are uploaded and pulled into `art/models/*.rbxm`.
- **Studio check numbering:** the last lane used 4200+ (through 4215). Each build gets a new `gaps<N>` number; next is gaps122.

## 2. Mossbell Stand (co-op survivor, movement-first)
- **Repo:** `nrodrigue2004/mossbell-stand`, `main` = **M92** (commit `cbd9036`, the import from the earlier Duet work); aacoze = the same plus this file. A second repo `nrodrigue2004/MossbellStand` is empty and public; unused (nate may delete it).
- **Place file:** `MossbellStand M92.rbxl` in the repo root.
- **Design source:** `handoff/docs/Mossbell Build Spec.md` and `handoff/docs/Mossbell Movement Plan.md` (markdown copies; originals https://claude.ai/artifact/8zeDbA9hSVhqY8BhhyiJ9G and https://claude.ai/artifact/2o87pU5XLUGSQBenHvrqAt).
- **State:** M1-M11 (full spec) plus M12-M92 (momentum movement for 5 kits, the big meadow with biomes, Frostbell Peaks and Glowroot Caverns realms with their bosses, Flow, specials, critter physics, look pass). All Lune tests pass (168,743 checks plus the art smoke test). **No client code has run in Studio past the early builds**, so expect a round of small UI fixes on nate's first play.
- **Next:** nate's first Studio play of M92 with `handoff/Mossbell Studio Test List (M92).md` (15 checks) and `What to test (M92).txt` (most important first: boot, movement, a full run, the King). Fix what he reports, then the sound pass and the 87 unticked lines in `notes/Build Checklist.md`.
- **Open for nate:** may Mossbell use Roblox library sounds (asked since M33; built-in sounds are used until then)? What does the pogo glitch look like (ask before fixing)? Tansy price (2,000 coins or 5 wins). There is no on-screen error display yet: add one (nate's rule).
- **Build and test:** `rojo build default.project.json -o build/MossbellStand.rbxl`; `lune run tests/run.luau build/MossbellStand.rbxl` (about 7 s; `ONLY=M6` filters); `lune run tests/sim.luau` (win-rate sim); `selene src tests`; `stylua src tests` (twice). Run Lune in the foreground with a timeout. Controls: Shift/C slide, F trick, Q Toll, F2 dev panel.

## 3. Slowdraw (slow-mo dive shooter; working name, not approved)
- **Repo:** `nrodrigue2004/Slowdraw`. `main` = M113 (`c4c6d8c`). **M114 and M115 are on branch `claude/project-thread-aacoze`** (copied there 2026-12-18 from nate's M115 bundle; same code, so work from this branch and merge it to main when nate agrees).
- **Builds:** M114 (Studio test fixes, side-panel vote, right-click aim, vote pill, phone button fit), M115 (earn weapons and outfits by level or challenge, rooftop lounge hub with GUNS rack). Bottom-left HUD label names the build.
- **Design source:** `handoff/Slowdraw Game Plan.md`, `handoff/Slowdraw Build Spec.md` and `handoff/Decisions.md`. Locked: bright action-movie camp plus a few noir night maps; personal slow-mo only; rotating voted modes (Gun Game default, Team Deathmatch, Style Showdown with the 1v1 Last Draw finale); no blood since M11 (rating goal Mild); up to 16 players with bots; cosmetics, season pass, small 2x XP and slot passes, no crates; co-op waves in season update 1; custom hero body with catalog hair and faces; nate's player never spawns as his own Roblox avatar.
- **State:** `Build Checklist.md` has 316 built lines and 137 open, mostly "Studio check" lines only nate can tick. Studio test list (`handoff/Slowdraw Studio Test List.md`, written for M113): 16 checks (boot, front menu and hub, a TDM round, death bugs, loadouts, slow-mo, first person, bot cover and search, final kill, Gun Game, phone); nate's last results were fixed in M114.
- **Next:** nate plays M115 (new unlocks and the rooftop hub). Then: loadout screen redo, plainer big map pieces, real sound ids in `SoundBank.real`, Creator Dashboard passes and products.
- **Open for nate:** final game name (and a name check); music.
- **Build and test:** `rojo serve` / Rojo build with `default.project.json`; without Rojo: `python3 tools/build_place.py` then `lune run tools/to_binary.luau`. Tests: `lune run tests/run.luau` (Lune 0.11.2). Gun meshes: `lune run tools/gunmesh/dump_shapes.luau` then `python3 tools/gunmesh/build.py`. Errors already show on the HUD.

---

## Where the old project's files are
nate's previous Claude project holds place files for every build, notes and backups (bundles). The planning files a fresh Claude needs are copied into each repo's `handoff/` folder on the aacoze branch: Capeline's Everything Left, Waiting on nate and Combat Camera Plan; Mossbell's 15-check Studio list; Slowdraw's game plan, build spec, decisions and Studio test list. For anything else (older place files, renders), ask nate to upload it.
