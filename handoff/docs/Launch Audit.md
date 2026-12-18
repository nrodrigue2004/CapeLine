# Launch audit: Capeline, Mossbell Stand, Slowdraw vs the studio playbook

Dec 16, 2026 · @nate

## Summary

None of the three games has reached the playbook’s Alpha gate yet, because none has been played start to end in Studio on PC and phone. The code is in good shape where the playbook is strictest: all three have schema-checked, rate-limited remotes, session-locked saves with migrations, receipts that save before granting, and FunnelKit. No banned AI words turned up in any player-facing string.

The gaps are mostly launch setup and Studio proof. Where a game departs from a playbook default because nate decided it, the grid marks it as his call with the date.

- **Capeline** is the biggest and least proven. gaps113 did not build the city for nate; gaps118 (16 Dec) is the newest fix and is not yet played. Its monetization passes, including the Robux-only Exotic weapons, which are equal-strength sidegrades by nate’s choice.
- **Mossbell Stand** has had no Studio play at all since M12 (80 milestones) and has no on-screen error display. Its shop departs from playbook defaults only where nate chose to (Golden Bell crates, 2x Coins, sold revives and rerolls with free routes), and the code handles those the way the spec says.
- **Slowdraw** has the cleanest shop (cosmetics, slots, 2x XP, no crates). Its HUD ignores the safe inset, and the private friend-test FEEDBACK box needs a decision before public play.

The playbook’s own launch order is one game at a time (Mossbell, then Capeline, then Ragdoll Rides), and several of its launch rules assume a stagger. The same-day launch section below lists the facts.

## Grid: each playbook item, each game

Pass means the code does it; it still needs a Studio check where noted. “Pass, nate’s call” means the item departs from a playbook default on purpose, with the date nate decided it. Partial means part of it is there. Missing means nothing found. Each finding names the file it was checked in. Builds checked: Capeline gaps118, Mossbell M92, Slowdraw M113.

| Playbook item | Capeline | Mossbell Stand | Slowdraw |
| --- | --- | --- | --- |
| Original IP | Pass, nate’s call (look-alike piece list approved 2026-11-21, Decisions.md line 1165); keep real names and logos out of game text | Pass | Pass; “Slowdraw” is still a working name, not name-checked |
| No template game | Pass | Pass | Pass |
| Fun in 30 s, no tutorial | Partial: never proven; gaps113 did not build the city for nate | Partial: never played in Studio | Partial: PLAY drops you into a fight; not proven |
| Verify in Studio, errors on screen | Partial: red error box (ErrorBox.luau); most items “built, needs Studio” | Missing: no on-screen error display; M12 to M92 never played in Studio | Partial: errors on screen (server init.server.luau line 22); 137 checklist items open, mostly Studio |
| Calm screen, one popup queue | Pass: PopupQueue and PopupGate, nothing in fights | Partial: card picks queue (CardUi.luau line 235); 2 s toasts have no cap (Toasts.luau) | Partial: toasts fade after 2.6 s but stack with no cap (ProgressUi.luau line 112) |
| Safe insets, scale layout | Pass: CoreUISafeInsets in Kit.luau lines 92 and 570 | Pass: every screen comes from Kit.screen with CoreUISafeInsets (Kit.luau line 109) | Partial: the HUD ignores the inset and sets no ScreenInsets (Hud.luau line 791); sizes in pixels under UIScale |
| Touch control for every action | Pass in code | Pass in code: Jump, Slide, Trick buttons, left or right hand | Pass in code: FIRE, DIVE, CROUCH, PRONE, BEAT, SWAP, MELEE, R |
| Gamepad | Pass | Pass: every action bound (InputController.luau lines 188 to 194) | Pass |
| Input Action System, PreferredInput prompts | Missing | Missing | Missing |
| Nothing sold changes stats | Pass, nate’s call: Exotic weapons are equal-strength sidegrades (2026-11-16, Robux-only 2026-11-21) | Pass, nate’s call: revives, rerolls and heroes are in his build spec (2026-11-13), each has a free route, and the daily run blocks them; co-op only, no PvP | Pass: cosmetics, slots, 2x XP, credit packs |
| Shop only when tapped, one welcome offer | Pass: starter offer once after first boss; shop only in HQ, safehouse, menu | Pass in code: one-time starter offer (ShopUi.luau line 281) | Pass: shop from the menu |
| Paid random items with odds and PolicyService | Not needed: none sold | Pass, nate’s call: Golden Bell crates at launch (2026-11-13), odds, pity, hidden by PolicyService (ShopService.luau lines 86 to 88) | Not needed: none sold |
| Receipts idempotent, save before grant | Pass | Pass | Pass |
| Product and pass ids created | Missing: all ids 0 (nate creates them) | Missing: all ids 0 | Missing: all ids 0 |
| Subscription, rewarded ads | Missing (optional; ads need 2,000+ monthly visitors) | Missing (optional) | Missing (optional) |
| Perf: streaming, presets, 30-bot test, phone numbers | Partial: streaming, presets and 30-bot test built; no phone numbers | Partial: only your area loads, part budgets; no phone numbers | Partial: quality presets, part budget; no phone numbers |
| Net schema, rate limits, server-owned hits and moves | Pass | Pass | Pass |
| Session-locked saves, migrations, BindToClose | Pass | Pass | Pass |
| Studio uses its own save scope | Partial: Studio uses the live store CapelineProfile\_v1 when API access is on (Data.luau line 4, DataService.luau line 429) | Partial: same, store Profile\_v1 (Data.luau line 3) | Partial: same, store SlowdrawProfiles\_v1 (Config.luau line 445) |
| Content rating set early | Partial: Moderate target; PvP policy re-check open (Launch Checklist line 38) | Partial: target in spec; questionnaire not done | Partial: aims for Mild with no blood (nate 2026-12-15, Launch Kit); a gun shooter may still rate higher |
| No free text | Pass: only a code box | Pass | Partial: friend-test FEEDBACK notes are private and never shown (FeedbackService.luau); unfiltered, so decide before public |
| FunnelKit | Pass, plus 5 funnels | Pass | Pass |
| Text size, reduced motion | Partial: own text size, reduce flashing and camera motion settings; Roblox’s player preferences not read | Partial: own text scale, flash and shake settings (Config Ui.luau); Roblox’s preferences not read | Missing |
| Colour-blind cues | Pass | Pass: rarity names on cards as well as colour (State.luau line 34) | Missing: crosshair colour only |
| Separate volume sliders | Partial: music and effects only (Settings.luau lines 39 and 40), no voice slider | Pass: music, effects and UI | Partial: one game volume (Hud.luau line 690) |
| Localization ready | Partial | Missing | Missing |
| No AI slop: words | Pass: no banned words; one em dash on lore cards (LoreCard.luau line 109) | Pass | Pass |
| No AI slop: art and sound | Partial: 220 PLACEHOLDER ART labels | Partial: art built from parts; Roblox built-in sounds until nate picks ids | Partial: meshes built in code; real sound ids pending |
| Store page: icon, 3 thumbnails, 30 s video | Missing (plan in Store Page.md) | Missing (plan in Launch Checklist) | Missing (plan in Launch Kit) |
| Launch-week cosmetic, codes, invite reward | Partial: codes and group reward built, off until set | Missing | Missing |
| Studio group hook | Partial: group reward, group id 0 | Missing | Missing |
| One private GitHub repo | Pass | Pass: private repo nrodrigue2004/mossbell-stand (M92) | Pass: private repo nrodrigue2004/Slowdraw (M113) |
| Alpha gate (whole loop on PC and phone) | Not reached | Not reached | Not reached |

## Top fixes per game, by launch impact

Each list starts with what would sink the launch and ends with polish. Items that need nate are marked (nate).

### Capeline

1. Prove gaps118 boots: loading card, city built, prologue, first fight, on PC and the phone emulator. The game has never passed the Alpha gate, and gaps113 did not build the city.
2. Play the first 30 minutes once start to end and count popups and waits over 5 s; this is the playbook’s top pillar and the D1 gate depends on it.
3. Phone numbers in the busiest scene (a boss fight with destruction): 30 FPS and under 1.2 GB on a low-end phone. A 30-player destructible city is the heaviest of the three by far.
4. Keep the Exotic weapons’ shop text clear that they hit no harder than earned weapons, so players don’t read them as pay-to-win.
5. Check the look-alike creator pieces: no names, logos or exact costumes of real heroes or anime characters.
6. Store page: icon and 3 thumbnails from posed in-game renders; replace the most visible PLACEHOLDER ART first.
7. Create every product and pass id, Managed Pricing on (nate). Set the group id and codes.
8. Studio save scope: add a Studio-only store name so playtests never touch live saves.

### Mossbell Stand

1. First Studio play of M92 on PC and phone; nothing since M12 has run in Studio, and the notes expect UI fixes. Add an on-screen error display first so that play finds problems fast.
2. Work from the private repo nrodrigue2004/mossbell-stand from now on, not zips.
3. Pick real sound ids (the build waits on nate’s answer about library sounds).
4. Store page renders, product ids, the launch-week cosmetic, codes and invite reward (none built yet).
5. A cap on stacked toasts, and a Studio-only save store.

### Slowdraw

1. Run the 15-check Studio list on M113 on PC and phone (waiting on nate), then fix what fails.
2. Work from the private repo nrodrigue2004/Slowdraw from now on, not zips.
3. Safe insets: set ScreenInsets on the HUD instead of ignoring the inset, and check the top bar and notch on a small phone.
4. Fill in the content questionnaire early: the goal is Mild, but a realistic gun shooter may come back Moderate, which removes Roblox Kids (5 to 8).
5. Decide the FEEDBACK box for public play (nate): keep it private, filter it, or hide it outside friend tests.
6. Real sound ids in SoundBank, the final name check, store page renders, product ids, launch-week extras.
7. Separate volume sliders, a colour-blind option beyond the crosshair, and a cap on stacked toasts.

## Launching all three on the same day

A same-day launch is nate’s call; the playbook says rule changes are his and get logged with a date. These are the facts it touches.

**What the playbook says now.** Its launch order is one game at a time: Mossbell Stand, then Capeline, then Ragdoll Rides. Slowdraw is not in that list yet. Releasing all three together changes that line.

**Where the playbook argues for staggering.** Plainly, it does, in four places:

- The studio group exists “so each new game starts with the last one’s fans”. On one day, no game gets fans from another.
- Friends bug week: “from game 2 on, group fans join”. With one launch, all three bug weeks use the same 5 to 10 friends.
- Each game must pass its own gate (organic Day-1 return of 15% or more, no crash in the opening, Studio list passed on a low-end phone) before ads. The three will not pass on the same day, so ads stagger anyway.
- The live-ops load triples at once (below), and all three 6-week kill-or-scale calls land in the same week.

**What a same-day launch gains.** One group announcement for three games, cross-promotion between them from day one, and one Rscout month ($19+) covering creator outreach for all three. The launch date is set by the slowest game, which today is Capeline.

**Marketing split.** Three genres means three creator lists (co-op survivor, superhero action RPG, slow-mo shooter) and three thumbnail tests. Clips at 3 a week per live game come to 9 a week, about an hour.

**Ads budget.** The playbook’s push is 10,000 Robux over 5 to 7 days per game (about 1,400 to 2,000 a day), objective Plays, no targeting, 2 to 3 thumbnails, CTR goal 2.5%. Three games is 30,000 Robux if all three pass their gates. Players bought through ads do not count toward Home ranking, so ads only buy a test audience. nate approves every campaign.

**Studio group.** One group for all three. Today only Capeline has a group-join reward (id not set). Mossbell and Slowdraw need the same hook before launch, cosmetic only and never social-media-gated.

**Time per week after launch (playbook figures times three).**

| Task | One game | Three games |
| --- | --- | --- |
| Daily error and funnel check, first 2 weeks | 15 min a day | 45 min a day |
| Weekly clips, small update, funnel read | 2 to 4 h | 6 to 12 h |
| Themed update every 2 to 4 weeks | 1 to 2 days | 3 to 6 days |

**Other per-game gates that run in parallel.** Each game needs its own content questionnaire, store page (icon, 3 thumbnails, 30 s video), real product ids with Managed Pricing, and 100 engaged plays within 60 days for the Kids and Select listing.

## What was checked

Read-only: no code or notes were changed. Checked against the [Studio playbook](https://claude.ai/artifact/2Qkj3AckZSLqLcbyWLKDcB) as of 16 Dec 2026.

- Capeline: GitHub branch claude/project-thread-gzctmm at commit 471f5ba5 (gaps118, 16 Dec).
- Mossbell Stand: project files mossbell/MossbellStand-M92-full.zip.
- Slowdraw: project files double-action-style/builds/Slowdraw-M113-full.zip (newer than the M111 zip, so it includes the front menu and hub).

Method: code searches for each rule (PolicyService, ProcessReceipt, ScreenInsets, touch and gamepad bindings, rate limits, session locks, TextBox, FunnelKit, settings), a scan of every player-facing string for the playbook’s banned words and em dashes, and spot reads of shop configs, save setup and input code. Nothing was run in Studio, so every Pass on UI, phone play and performance means “built in code”, not “proven”.
