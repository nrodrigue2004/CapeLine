# Handoff to Claude Duet: Capeline, Mossbell Stand, Slowdraw

Written 2026-12-18 for a fresh Claude in Claude Duet. nate (GitHub `nrodrigue2004`) is finishing all three games there. Read this, then each repo's `CLAUDE.md` and notes.

**Which branch:** in all three repos, branch `claude/project-thread-aacoze` holds the latest code plus this file. Work from it (or merge it into `main` when nate agrees). Never change nate's own docs (build specs, lore doc, playbook); record changes to spec numbers in the repo's `notes/Decisions.md`.

## nate's standing rules (all three games)
- **Goal:** money from good games and as many players as possible. Weigh every call by reach (players, retention, virality) and revenue.
- **Playbook:** every game follows the studio playbook, https://claude.ai/artifact/2Qkj3AckZSLqLcbyWLKDcB (no AI slop in art, UI or wording; calm UI; non-pushy monetization; perf budgets; anti-exploit; FunnelKit analytics; marketing; playtest-to-release gates).
- **Same-day launch:** nate plans to release Capeline, Mossbell and Slowdraw on the same day. Launch audit against the playbook: https://claude.ai/artifact/5AzyR5Bc8PYGEwkzoK93nQ (Capeline Exotics are intentional equal sidegrades: pass; Mossbell crates, 2x Coins, revives and rerolls are nate's calls: pass).
- **Phone and PC parity:** every move, QTE and menu works on touch; readable small-screen UI; phone performance (target 30 FPS, client memory under 1.2 GB). No keyboard-only features.
- **Catalog looks:** faces, hair, facial hair and eyes come from the Roblox catalog, never home-made (hard rule, repeated many times). Robots are humanoid; metal shows only when damaged.
- **Errors on screen:** never ask nate for Output logs; the game shows its own errors on screen. (Output is under the Script menu in his Studio.)
- **Questions:** ask with one multiple-choice decision card per question, your pick marked, with a "mix" option where it fits. Keep it short. If a question can wait, put it in the waiting list and keep working.
- **Effort and usage:** Opus, medium effort. Keep usage low: targeted tests per batch, no repeated full suites, no big renders, one short update per batch.
- **Content:** original characters, powers, names and symbols only (inspired by, never copied). Cartoon violence; Capeline has no blood; Slowdraw light blood only. No free text. Nothing sold changes stats or power.
- **Moderation:** lenient. No automatic bans; speed fails only pull the hero back.
- **Verify before "done":** lint clean, tests pass, place builds. Anything only Studio can prove goes on that game's Studio test list. "Built" is not "verified"; nate's own Studio play is the proof.
- **His PC:** give him short step-by-step lists rather than driving his computer; ask before any computer use.
- Downloads with checked licences are fine for Capeline (noted in `notes/Tools.md`); never spend money or publish without nate's OK.

---

## 1. Capeline (open-city superhero action RPG, 30 players)
- **Repo:** `nrodrigue2004/CapeLine`, build **gaps121**, commit `75b5731e` on branch `claude/project-thread-gzctmm`. Branch `claude/project-thread-aacoze` is that exact code plus this handoff and a `handoff/` folder with the lists below. Ignore other branches.
- **Place file:** `Capeline-playtest-gaps121-2026-12-16.rbxl` (nate has it from the old project; rebuild with Rojo below).
- **Design source:** "Capeline build spec" https://claude.ai/artifact/CeeEePQMFiY4hBKzbieNLG, lore doc https://claude.ai/artifact/N1yhzigxB1BUkaxKRMF66Y, nate's additions in `notes/Decisions.md`.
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
- **Design source:** "Mossbell Stand: Build Spec" https://claude.ai/artifact/8zeDbA9hSVhqY8BhhyiJ9G and the movement plan https://claude.ai/artifact/2o87pU5XLUGSQBenHvrqAt.
- **State:** M1-M11 (full spec) plus M12-M92 (momentum movement for 5 kits, the big meadow with biomes, Frostbell Peaks and Glowroot Caverns realms with their bosses, Flow, specials, critter physics, look pass). All Lune tests pass (168,743 checks plus the art smoke test). **No client code has run in Studio past the early builds**, so expect a round of small UI fixes on nate's first play.
- **Next:** nate's first Studio play of M92 with `handoff/Mossbell Studio Test List (M92).md` (15 checks) and `What to test (M92).txt` (most important first: boot, movement, a full run, the King). Fix what he reports, then the sound pass and the 87 unticked lines in `notes/Build Checklist.md`.
- **Open for nate:** may Mossbell use Roblox library sounds (asked since M33; built-in sounds are used until then)? What does the pogo glitch look like (ask before fixing)? Tansy price (2,000 coins or 5 wins). There is no on-screen error display yet: add one (nate's rule).
- **Build and test:** `rojo build default.project.json -o build/MossbellStand.rbxl`; `lune run tests/run.luau build/MossbellStand.rbxl` (about 7 s; `ONLY=M6` filters); `lune run tests/sim.luau` (win-rate sim); `selene src tests`; `stylua src tests` (twice). Run Lune in the foreground with a timeout. Controls: Shift/C slide, F trick, Q Toll, F2 dev panel.

## 3. Slowdraw (slow-mo dive shooter; working name, not approved)
- **Repo:** `nrodrigue2004/Slowdraw`. `main` = M113 (`c4c6d8c`). **M114 and M115 are on branch `claude/project-thread-aacoze`** (copied there 2026-12-18 from nate's M115 bundle; same code, so work from this branch and merge it to main when nate agrees).
- **Builds:** M114 (Studio test fixes, side-panel vote, right-click aim, vote pill, phone button fit), M115 (earn weapons and outfits by level or challenge, rooftop lounge hub with GUNS rack). Bottom-left HUD label names the build.
- **Design source:** `handoff/Slowdraw Game Plan.md`, `handoff/Slowdraw Build Spec.md` and `handoff/Decisions.md`. Locked: bright action-movie camp plus a few noir night maps; personal slow-mo only; rotating voted modes (Gun Game default, Team Deathmatch, Style Showdown with the 1v1 Last Draw finale); light blood; up to 16 players with bots; cosmetics, season pass, small 2x XP and slot passes, no crates; co-op waves in season update 1; custom hero body with catalog hair and faces; nate's player never spawns as his own Roblox avatar.
- **State:** `Build Checklist.md` has 316 built lines and 137 open, mostly "Studio check" lines only nate can tick. Studio test list (`handoff/Slowdraw Studio Test List.md`, written for M113): 16 checks (boot, front menu and hub, a TDM round, death bugs, loadouts, slow-mo, first person, bot cover and search, final kill, Gun Game, phone); nate's last results were fixed in M114.
- **Next:** nate plays M115 (new unlocks and the rooftop hub). Then: loadout screen redo, plainer big map pieces, real sound ids in `SoundBank.real`, Creator Dashboard passes and products.
- **Open for nate:** final game name (and a name check); music.
- **Build and test:** `rojo serve` / Rojo build with `default.project.json`; without Rojo: `python3 tools/build_place.py` then `lune run tools/to_binary.luau`. Tests: `lune run tests/run.luau` (Lune 0.11.2). Gun meshes: `lune run tools/gunmesh/dump_shapes.luau` then `python3 tools/gunmesh/build.py`. Errors already show on the HUD.

---

## Where the old project's files are
nate's previous Claude project holds place files for every build, notes and backups (bundles). The planning files a fresh Claude needs are copied into each repo's `handoff/` folder on the aacoze branch: Capeline's Everything Left, Waiting on nate and Combat Camera Plan; Mossbell's 15-check Studio list; Slowdraw's game plan, build spec, decisions and Studio test list. For anything else (older place files, renders), ask nate to upload it.
