# Studio playbook: how every Roblox game gets made

Dec 16, 2026 · @nate

**The goal: make money from good games and get as many players as possible, with no ugly AI slop.** Reach and revenue decide every call, and quality is how we get both: a polished, original game earns the clicks, the retention and the spending that a cheap-looking one never will.

Every Roblox game nate’s studio makes follows this one page. It replaces the scattered rules in project memory and the per-game notes; each game’s own CLAUDE.md, build spec and Launch Checklist point here and add only what is game-specific.

## The ten non-negotiables

1. **Original IP only.** Original characters, names, symbols, powers. Inspired by popular non-Roblox games is fine; replicas, real people, memes and brands are not.
2. **No template games.** No Steal-a, Grow-a or other cookie-cutter clones.
3. **Fun in the first 30 seconds, with no tutorial.** If a new player needs to read to have fun, the opening is wrong.
4. **Phone and PC both work fully.** Every action has a touch control; every screen fits a small phone.
5. **Nothing sold changes stats.** Monetization is cosmetic, convenience-light and never in the player’s face.
6. **No AI slop.** Not in art, UI, thumbnails or in-game words (see the No AI slop section).
7. **Calm screen.** One popup at a time, nothing covering the middle of the screen during play, no overlaps.
8. **Verify before saying done.** Lint clean, tests pass, place builds; anything only Studio can prove goes on the Studio test list, and errors show on screen, never only in Output.
9. **Nothing irreversible without nate.** No Robux spent, nothing published, no ads run, no assets bought without his OK on that item.
10. **Data comes before opinions.** FunnelKit and Ads Manager numbers decide what gets fixed next.

## How to use it

- **New game:** copy the Day 0 checklist (Playtest to release section) into the repo’s `notes/Tasks.md`, fill the per-game blanks, start building.
- **Every session:** the repo’s CLAUDE.md and `notes/Current Progress.md` first, this page for anything cross-game.
- **Changing a rule here:** nate decides; the change is logged with a date at the bottom of the section it touches.

## How we work with AI

Code lives in GitHub and is written as files; Studio is where it gets proven. Claude writes and unit-tests in the cloud, then plays the game in nate’s Studio through the built-in Studio MCP before anything is called done.

### The loop for every task

1. **Plan first.** Every aspect of a game is planned in its build spec before building. A task needs a “done when” check before it starts.
2. **Write in files, never in Studio.** Source in `src/`, synced by Rojo. Scripts edited inside Studio get overwritten.
3. **Prove it offline.** Lune unit and sim tests, `selene`, `stylua`, the call check and a `rojo build`. Pure modules (no Roblox instances) keep most logic testable without Studio.
4. **Prove it in Studio.** A Remote Control session on nate’s PC runs `rojo serve`, connects Claude Code to Studio’s built-in MCP server, starts a playtest, drives the character, reads the console and takes screenshots ([Studio MCP docs](https://create.roblox.com/docs/studio/mcp)). Anything it cannot prove goes on the Studio test list with exact steps.
5. **Ship a place file and a short note.** Numbered playtest place in project files, one line in `notes/Build Log.md`, the repo’s `Current Progress.md` updated.

### Model and usage rules

- **Building:** Opus at medium effort. Planning, research and docs: the same unless nate says otherwise.
- **One thread per game lane.** New or unrelated work gets a new thread, not a longer old one; long chats burn tokens on cache reads.
- **No repeated full test suites.** Re-run only what failed; run the full suite once before a place ships.
- **Batch updates.** One message per finished batch, progress on the checklist in between.
- **Subagents only when asked** or for truly parallel, separate work.

### Studio MCP (built into Studio, use this one)

Roblox ships an MCP server inside Studio. Turn it on in Assistant > Manage MCP Servers > Enable Studio as MCP server, then use Quick connect for Claude Code or Claude Desktop ([docs](https://create.roblox.com/docs/studio/mcp)). It gives the agent:

| Area | Tools that matter to us |
| --- | --- |
| Playtesting | `start_stop_play`, `get_console_output`, `screen_capture`, `get_studio_state` |
| Player input | `character_navigation`, `user_keyboard_input`, `user_mouse_input` |
| Data model and Luau | `search_game_tree`, `inspect_instance`, `execute_luau` |
| Place files | `open_place`, `save_place` (never publishes), `close_place` |

Rules: only trusted clients connect, since a client can edit any place you can open. One Studio window at a time. `save_place` is fine; publishing stays a manual step for nate. Roblox’s old open-source `studio-rust-mcp-server` was [archived in April 2026](https://github.com/Roblox/studio-rust-mcp-server) in favour of the built-in one.

### Remote Control testing on nate’s PC

- Start it from the game’s own repo folder on the desktop, never from the ApexMMA folder.
- The session pulls the branch, runs `rojo serve`, and nate clicks Connect in the Rojo plugin once (the only manual step).
- Ask before any computer use on his PC, every task. Prefer a numbered step list nate follows over driving his mouse.
- Errors must show on screen in the game’s dev overlay, so a playtest never needs nate to dig through Output.

### GitHub, Rojo and the partner

- One private repo per game; Claude works on its branch and opens a PR; nate merges.
- Tools pinned in `rokit.toml` (Rojo 7.4.4, Selene, StyLua, Lune, luau-lsp).
- `git pull` before starting and before pushing; a merge conflict stops the work and asks.
- Team Create: only one person has Rojo connected at a time.

## Tool kit

The standard stack is the open-source file-based toolchain Roblox’s own docs list ([external tools](https://create.roblox.com/docs/projects/external-tools)), plus Studio’s built-in MCP for testing. Add a tool only when it removes a real step, and log it with its license in the game’s `notes/Tools.md`.

### Core (every game)

| Tool | Job | Note |
| --- | --- | --- |
| [Rojo](https://create.roblox.com/docs/projects/external-tools) | Files on disk sync into Studio | 7.4.4, pinned |
| Rokit | Pins every tool version in `rokit.toml` | Same versions for nate, partner, cloud |
| Selene, StyLua | Lint and format | Run StyLua twice |
| luau-lsp | Types and autocomplete | Read new errors in changed files |
| Lune | Runs Luau outside Studio | Unit tests, sims, place checks, build scripts |
| Wally | Community packages | Only packages with a checked license |
| [ProfileStore](https://devforum.roblox.com/t/profilestore/3190543) | Session-locked player saves | Or our ported DataService, which does the same |
| Tarmac or our Open Cloud upload loop | Images to asset ids in a module | Never hand-paste ids |
| rbx-merge | Readable Git diffs of place files | For the few binary files |
| Git + GitHub | Source of truth | One private repo a game |

### AI in Studio

| Tool | Use it for | Verdict |
| --- | --- | --- |
| [Built-in Studio MCP](https://create.roblox.com/docs/studio/mcp) | Playtests, console, screenshots, input, data model | **Default.** Official, maintained |
| [Assistant skills](https://create.roblox.com/docs/assistant/skills) `rbx-perf-profiling`, `rbx-device-simulator-lua`, `rbx-scene-analysis`, `rbx-debug` | Perf and device checks inside Studio | Use for the perf and phone passes |
| [robloxstudio-mcp](https://github.com/Chrrxs/robloxstudio-mcp) (community, MIT, from boshyxd’s) | Multi-client playtests, MicroProfiler captures, breakpoints | Optional, only if the built-in one can’t do a test. Has a read-only Inspector edition |
| Studio’s generate tools (mesh, material, animation) | Rough blockouts only | Never shipped as final art (No AI slop rule) |

### Art, audio and content

- **Blender, scripted** (headless Python) for meshes, baked textures and previews. Every mesh is ours.
- **Catalog** for faces, hair and facial hair (hard rule), loaded by id.
- **CC0 libraries** for sound, voice and motion: Kenney, VSCO CC0 orchestra, CMU motion capture. License noted in `Tools.md`.
- **Open Cloud API** for uploads from the cloud with nate’s key as a network secret.

### Marketing and data

- **Ads Manager** and **Creator Analytics** (free, the real numbers).
- **FunnelKit** (ours, in project files `analytics/`) in every game.
- **BloxScout** free (competitor watch), Pro $10/month once a game is live.
- **Rscout** ($19+/month) only in launch months, for creator outreach.

### What the community says

DevForum regulars are sceptical of AI-built games: the common complaints are AI art that looks cheap, “AI-written” posts, and AI-built games that are easy to exploit because the server trusts the client ([DevForum thread](https://devforum.roblox.com/t/every-single-ai-tool-u-need-w-roblox-studio-2026/4621350)). Our answers: our own art, human-sounding words, and server authority on everything (Anti-exploit section). The workflow the same thread praises is ours: Claude Code with Rojo in a real editor plus MCP into Studio.

## Design pillars and originality

Every feature is judged against five pillars and the north star of reach plus revenue. Roblox’s homepage algorithm now rewards 28-day retention, session quality, co-play and spend, not flashy thumbnails ([Roblox, June 2026](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)), so the pillars are also how a game gets found.

| Pillar | Check before a feature ships |
| --- | --- |
| Fun in the first 30 seconds, no tutorial | A new player does the core verb within 30 s of spawning, taught by the level, not text |
| Rewarding progression, clear goal | The HUD always answers “what do I do next?” in one line |
| No boring downtime | No wait over 5 s without something to do or watch |
| Social reasons to play together | Playing with a friend is faster, richer or funnier than alone |
| Every action feels satisfying | Each action has sound, animation and a visual hit |

**Keep-playing hooks:** each game has at least one long hook (rebirth, endless scaling, seasons, collections) and one weekly reason to return.

### Originality rules

- [ ] Characters, names, logos and powers are ours. Inspired by a genre or a non-Roblox game is fine; a recognisable copy is not.
- [ ] No real people, likenesses, memes or brands.
- [ ] No template genres (Steal-a, Grow-a and similar).
- [ ] Faces, hair and facial hair come from the Roblox catalog, never home-made decals.
- [ ] Physics-light multiplayer: rigid bodies, vehicles and light ragdolls; full floppy physics only on the local client.
- [ ] Cartoon violence, no blood unless the game’s rating decision says otherwise.

## No AI slop

If a player, parent or DevForum regular could say “that’s AI”, it does not ship. AI is a tool for code, blockouts and drafts; what players see is ours, finished and specific.

### Art

- [ ] Every shipped mesh, texture and icon is ours (scripted Blender, hand-tuned) or a licensed asset we adapted. Studio’s generate tools and image generators are for blockouts and idea boards only.
- [ ] One art direction a game: a written palette, a shape language, an outline or shading rule. Everything new matches it.
- [ ] Tells to reject: waxy or plastic shading, warped hands, melted text, random glow, extra fingers or straps, symmetry that breaks, detail noise with no purpose.
- [ ] Thumbnails and icons are posed in-game renders with our characters, not generated images. No stock red arrows, copy-paste shocked faces or walls of text.
- [ ] Placeholder art is labelled `PLACEHOLDER ART` in code and listed in Tasks until replaced.

### UI look

- [ ] A style guide per game: two fonts at most, a fixed type scale, a palette of 4 to 6 colours, one corner radius, one button style. Roblox’s own UX guide asks for this ([UI and UX design](https://create.roblox.com/docs/production/game-design/ui-ux-design)).
- [ ] Tells to reject: purple-to-blue gradients on everything, glassy cards stacked in cards, emoji as icons, every panel the same rounded box, sparkle icons, centred walls of text.
- [ ] UI matches the game’s world (a comic game looks like a comic, a cosy game looks hand-made), not a generic app.

### Words (UI, quests, shop, store page, posts)

- [ ] Short and concrete: “Hold E to lift”, not “Embark on an epic journey of strength!”
- [ ] Banned: “unleash”, “embark”, “epic journey”, “immerse”, “elevate”, “dive into”, “a testament to”, “vibrant”, “seamless”, “not just X, it’s Y”, rule-of-three slogans, trailing “-ing” clauses that add nothing, and vague hype like “breathtaking” ([Wikipedia’s AI-writing tells, via TechCrunch](https://techcrunch.com/2025/11/20/the-best-guide-to-spotting-ai-writing-comes-from-wikipedia/)).
- [ ] No em dashes in player-facing text. Plain verbs, numbers where they help, the player’s own slang where the game has a voice.
- [ ] Characters talk like people in that world, each with one or two verbal habits; read every line out loud once.
- [ ] No pushy sales words to kids: “View item”, not “GET IT NOW” ([Roblox monetization guidance](https://create.roblox.com/docs/production/monetization)).
- [ ] Lore and story drafts are marked DRAFT until nate approves them.

## UI: calm screen, phone and PC

The middle of the screen belongs to the game. Most Roblox sessions are on phones, so every screen is designed on a small phone first and checked on PC second ([Roblox mobile input](https://create.roblox.com/docs/input/mobile.md)).

### Screen zones (landscape)

| Zone | What may live there |
| --- | --- |
| Centre 60% | The game. Only hit markers, crosshair, short prompts above the object. Never a panel during play |
| Top strip | Roblox’s own top bar (keep clear), then at most one row of 4 to 5 menu buttons |
| Bottom left | Phone thumbstick. Nothing else |
| Bottom right | Phone action buttons: one big main action, 3 to 4 smaller around it |
| Top right or top left | Goal tracker (one line) and currency |
| One toast lane (top centre or side) | One message at a time |

### Popups and notifications

- [ ] **One popup at a time**, through a single queue. Nothing new while a cutscene, menu or fight is on.
- [ ] **Toasts are one line**, calm, gone in 3 s, and never block input. Big cards only for things the player did (level up, boss win), never for news.
- [ ] **No popup on join** except one welcome-back reward. No shop popups at all; the shop opens only when tapped.
- [ ] **Everything that stacks has a cap** (toasts, damage numbers, markers) and old ones fade first.
- [ ] **Rare items in a menu**, not on the HUD. If a button is used less than once a session, it goes in the menu.

### No overlaps

- [ ] All ScreenGuis respect Roblox’s safe insets (`ScreenInsets = CoreUISafeInsets`), so nothing sits under the top bar or a notch.
- [ ] One layout owner: each screen zone has one parent frame with a UIListLayout or UIGridLayout; nothing is placed at raw pixel offsets.
- [ ] Scale-based sizes, AnchorPoints, UITextSizeConstraint and AutomaticSize ([position and size](https://create.roblox.com/docs/ui/position-and-size)).
- [ ] Opening a full menu hides the HUD behind it; two panels never open at once.
- [ ] An automated check (Lune or Studio MCP screenshot) flags overlapping frames at 3 sizes: small phone, tablet, 1080p PC.

### Phone and PC parity

- [ ] Every action has keyboard, mouse, touch and gamepad bindings, through the Input Action System ([docs](https://create.roblox.com/docs/input/mobile.md)).
- [ ] Prompts switch with `UserInputService.PreferredInput` (“E” on PC, a tap icon on phone, a button glyph on pad) ([PreferredInput release](https://devforum.roblox.com/t/full-release-introducing-preferredinput-and-improved-touch-capabilities/3750890)).
- [ ] Touch targets at least 44 pt (Apple) / 48 dp (Google) for anything tapped in a fight; main action button larger.
- [ ] No hold-two-keys or right-click-only actions without a touch version; QTEs and combos have a tap path.
- [ ] Text readable on a 6-inch phone: body text at least 14 px after scaling, high contrast, no thin fonts.
- [ ] Tested in Studio’s Device Emulator on a small phone, a tablet and a PC, plus one real low-end phone before release ([cross-platform](https://create.roblox.com/docs/projects/cross-platform)).

## Monetization that isn’t in your face

Players pay because they love the game and want to look good or save a little time, never because the game nags them. Spend is one of the homepage algorithm’s signals ([Roblox, June 2026](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)), but so are retention and co-play, which pushy selling hurts.

### The menu every game picks from

| Product | What we sell | Rule |
| --- | --- | --- |
| Game passes | Cosmetic packs, extra loadout or save slots, a VIP look, private-server perks | One-time, permanent, never stats |
| Developer products | Cosmetic bundles, small time-savers (skip a cooldown on a cosmetic craft, extra daily spin of free items) | Repeatable; nothing that wins fights |
| Season pass (free + paid track) | Cosmetics and titles along a season | The free track must feel worth playing |
| [Subscription](https://create.roblox.com/docs/en-us/production/monetization/subscriptions.md) | Monthly cosmetic drop + small daily bonus | Robux from 49, or $2.99 to $14.99; 70% share; same perks on every device |
| Private servers | Cheap monthly price | Turn on in every multiplayer game |
| [Rewarded video ads](https://devforum.roblox.com/t/rewarded-video-ads-are-now-available-to-all-ads-eligible-creators/4063278) | Player chooses to watch for a small reward | Needs 2,000+ monthly visitors; never shown to under-13s; reward is an item or currency, never Robux |
| Premium payouts | Paid by Roblox for Premium players’ time | Free money from retention; add a small Premium cosmetic |
| UGC (later) | Our characters’ accessories in the catalog | After launch, once ID and setup costs make sense |

### Rules

- [ ] **Nothing sold changes stats** or gives a PvP edge. Time-savers only for things that are already cosmetic or solo.
- [ ] **The shop opens only when tapped.** No shop popups, no “offer” cards mid-play. One welcome offer at most, once, after the first session’s first win, dismissed forever with one tap.
- [ ] **Show it in the world:** cosmetics are seen on other players, in photo mode and on leaderboards. That sells better than banners.
- [ ] **Neutral words to kids:** “View item”, not “GET IT NOW”. No fake countdowns, fake stock, endless “sales” or restarting timers ([Roblox monetization guidance](https://create.roblox.com/docs/production/monetization)).
- [ ] **Paid random items:** avoid by default. If used, odds shown before buying and gated by PolicyService (see Age rating and policy).
- [ ] **Prices** use Managed Pricing from day one so regional prices are handled; [price optimization](https://create.roblox.com/docs/production/monetization/price-optimization) needs about 60,000 transactions a month, so it comes later.
- [ ] **Receipts** go through one idempotent `ProcessReceipt` that saves before granting (Save safety).
- [ ] **First Robux item within the first session** is visible (on a player or in a menu) but never pushed.

### Targets (revise with real data)

| Metric | Start target |
| --- | --- |
| Payer conversion | 1 to 3% of daily players (a common rule of thumb, not a Roblox figure) |
| Robux revenue per daily player | track weekly; rising with each update |
| Refund or complaint about a purchase | zero tolerated; fix the same day |

## Performance budgets

A game that stutters on a cheap phone loses most of its players before the first goal. These are our starting budgets; Roblox’s examples are linked, our own targets are marked.

| Budget | Target | Source |
| --- | --- | --- |
| Frame time, PC | 16.7 ms (60 FPS) | [Design for performance](https://create.roblox.com/docs/performance-optimization/design) |
| Frame time, low-end phone | 33 ms (30 FPS) in the busiest scene | Our target |
| Per-frame script work | Under 4 ms client; long jobs spread over frames with `task.wait()` | Roblox example splits 100 ms into 5 ms a frame |
| Draw calls, triangles on screen | Under 1,000 draw calls and 1,000,000 triangles | Roblox’s baseline example |
| Textures | Most 512 x 512 or less, small ones 256 x 256 | [Memory docs](https://create.roblox.com/docs/projects/performance-optimization/memory) |
| Client memory, low-end phone | Under 1.2 GB in the busiest scene | Our target; check on a real phone, the emulator understates it |
| Network | Under 50 KB/s down a player at 30 players; batch and delta-pack remotes | Our target |
| Server heartbeat | 60 Hz with 30 players or bots | Our target |
| Join to first input | Under 15 s on phone | Our target |

### Rules

- [ ] Instance streaming on for any world bigger than one arena.
- [ ] Server-only assets in ServerStorage; the client loads all of ReplicatedStorage.
- [ ] Collision fidelity Box or Hull unless a mesh truly needs Precise.
- [ ] Pools for effects, debris and projectiles; caps on particles, debris and NPCs a quality preset.
- [ ] Disconnect every event connection (Maid); no growing LuaHeap over a 20-minute session.
- [ ] Quality presets (Low, Medium, High) that cut particles, shadows, draw distance and props; Low is the phone default.
- [ ] A bot load test (30 bots) and a MicroProfiler capture before every release candidate, using the `rbx-perf-profiling` skill or the MCP.

## Anti-exploit and save safety

The server decides everything that matters; the client only asks. Roblox’s own guidance is to assume any remote can be fired at any rate with any arguments ([Security tactics](https://create.roblox.com/docs/scripting/security/security-tactics)).

### Anti-exploit

- [ ] All remotes go through one `Net` module with a schema (types, ranges, string lengths) and a per-player rate limit. Bad calls are dropped, never trusted.
- [ ] Server owns: damage, currency, drops, cooldowns, XP, purchases, inventory, hit checks (with lag rewind if combat is fast).
- [ ] Game logic and secrets in ServerScriptService/ServerStorage, never ReplicatedStorage.
- [ ] Movement check on the server: speed and teleport budget; a fail only pulls the player back.
- [ ] Threat-model each new feature: what if this remote fires 1,000 times a second, or with a negative number?
- [ ] **No automatic bans.** Strikes, kicks and a review queue only; moderation leans toward not punishing players.

### Save safety

- [ ] Session-locked saves (our DataService or [ProfileStore](https://devforum.roblox.com/t/profilestore/3190543)), so two servers never write one player.
- [ ] A versioned schema with migrations and repair: an old or broken save loads, it never resets.
- [ ] Autosave every few minutes and on leave and `BindToClose`; retries with backoff on DataStore errors.
- [ ] `ProcessReceipt` is idempotent: it records the purchase id in the save and saves before returning `PurchaseGranted`.
- [ ] Robux purchases logged in the save, since Roblox does not keep that record for you ([monetization docs](https://create.roblox.com/docs/production/monetization)).
- [ ] A test that loads every past save version and a fuzz test of random saves before each release.
- [ ] Studio uses a separate DataStore scope, so playtests never touch live saves.

## Age rating and policy

The rating decides who can even see the game, so it is a reach decision made in the build spec, not at launch. Details per game are in the [rules check](https://claude.ai/artifact/5bmSSoaNyW9HTaD6Ezs4b1).

| Rating | Who sees it |
| --- | --- |
| Minimal, Mild | Roblox Kids (5 to 8), Select (9 to 15) and 16+ |
| Moderate | Select (9 to 15) and 16+ |
| Content May Vary | Age-checked 16+ |
| Restricted | ID-verified 18+ |

Source: [Content ratings](https://create.roblox.com/docs/production/promotion/content-maturity). An unrated game is restricted for everyone.

### Checklist

- [ ] Target rating written in the build spec, with what would raise it (blood, realistic violence, jumpscares, crude humour).
- [ ] Content Ratings Questionnaire filled in honestly before going public; redone after any update that changes content.
- [ ] No social hangout, free-form creation or media sharing unless we accept 16+ (that rule applies since May 2026).
- [ ] Kids and Select listing: needs an ID-verified creator, 2-Step, a refundable fee or 2+ months of Plus or Premium, and 100 unique plays from engaged, age-checked players within 60 days ([Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select)). Plan it for any Minimal, Mild or Moderate game, since it is where the young audience is.
- [ ] No free text anywhere: names, signs and messages are picked from lists or go through `TextService` filtering.
- [ ] Paid random items: if any exist, odds in percentages that add to 100% shown before buying, and `PolicyService:GetPolicyInfoForPlayerAsync()` checked; when `ArePaidRandomItemsRestricted` is true, offer a direct-buy or free path instead ([Paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items)).
- [ ] Paid item trading only when `IsPaidItemTradingAllowed` is true.
- [ ] Rewarded ads only through Roblox’s API (`GetAdAvailabilityNowAsync`), button hidden when no ad is ready; under-13s never see them.
- [ ] Subscriptions: same benefits on every device, no tiers like Bronze/Silver/Gold, never tell players to buy elsewhere.
- [ ] Codes and invite rewards give cosmetics only, never Robux, and never require posting to social media.
- [ ] Original IP check: no names, logos, characters or music from other games, shows or brands.

## Analytics

Every game ships FunnelKit, so we know which stage holds the most players and where they quit, and fix that stage first. The kit and its guide live in project files `analytics/`.

- [ ] Copy `FunnelKit.luau` and `funnelkit_test.luau` unchanged; write only the game’s own `FunnelDef.luau` (an ordered stage ladder).
- [ ] That gives the Progress funnel (once per account), the Returns funnel (sessions 1, 2, 3, 5, 10, 20) and four events: `session_start`, `stage_reached`, `session_end`, `first_session_end` (with the activity and quit reason).
- [ ] Call `hop()` before a teleport between the game’s own places, so it counts as one session.
- [ ] Add a shop funnel (opened, viewed item, bought) and an onboarding funnel (spawn, first core action within 30 s, first goal).
- [ ] Device class and frame-time samples on a budget, so phone problems show up.
- [ ] Stay inside Roblox’s limits: 10 funnels, 100 event names, 8,000 field combinations, about 120 + 20 a player calls a minute. Data shows about 24 h late and only from the live game; in Studio the kit prints `[Funnel]` lines.
- [ ] Also read Creator Analytics: retention D1, D7, D28, session length, qualified play-through, payer conversion and the discovery signals tab, since those feed the homepage algorithm.

### What to watch (starting lines, revise with data)

| Signal | Healthy | Act when |
| --- | --- | --- |
| First session under 1 minute | under 25% | over 35%: fix the opening |
| Joined to first real stage | 70%+ | under 50% |
| Day-1 return | 20%+ | under 15%: no ads until fixed |
| Day-7 return | 8%+ (our target) | falling two weeks in a row |
| Average session | 15+ minutes (our target) | falling after an update |

## Accessibility and settings

More players can play, so more players stay. Each item is cheap if built in from the start ([Roblox accessibility guidelines](https://create.roblox.com/docs/production/publishing/accessibility)).

- [ ] Honour Roblox’s player preferences: `GuiService.PreferredTextSize`, `PreferredTransparency` and `ReducedMotionEnabled` (fades instead of slides, less screen shake).
- [ ] Colour is never the only cue: shapes or icons too (colour-blind safe markers).
- [ ] Sound is never the only cue: a visual for every warning sound.
- [ ] Separate volume sliders: music, effects, voice, UI. nate’s defaults: music 2, effects 5 (of 10).
- [ ] Settings menu (one screen): volumes, camera sensitivity and invert, screen shake, quality preset, colour-blind mode, hide HUD for photos, touch button size and opacity, mute a player.
- [ ] Settings save to the profile and apply instantly.
- [ ] Readable contrast on every text label over busy 3D scenes (a backing panel or stroke).
- [ ] Localization ready: all strings in one table, AutoLocalize on for UI text, names and picked words off; machine translation never shipped unreviewed in the top languages.

## Marketing plan

Retention is the real marketing: the homepage ranks games on 28-day retention, session quality, co-play and spend ([Roblox, June 2026](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)), and players bought through ads are left out of that ranking ([Discovery](https://create.roblox.com/docs/production/promotion/discovery)). So ads buy a test audience; the game earns the algorithm. Full ad rules: project files `marketing/Paid Ads Playbook.md`.

### Store page

- [ ] Custom icon and thumbnails (a default thumbnail makes the game ineligible for Home recommendations). They show real gameplay.
- [ ] Icon: one character up close, readable at phone size. 3 thumbnails, each testing a different idea (for example hero vs swarm vs boss).
- [ ] In-game renders of our own characters, posed and lit by hand. No red arrows, shocked faces, walls of text or AI renders.
- [ ] Title is the game’s name, never “\[FREE UGC\]” or a reward. Description: two short lines on what you do, then controls and updates. Human words only.
- [ ] Up to 5 event thumbnails for in-game events, so players can opt in to notifications.

### Video and social

- [ ] 15 to 20 s clips that open on the funniest or wildest moment in the first second, for TikTok, YouTube Shorts and ads.
- [ ] One 30 s tour video for the game page.
- [ ] About 3 clips a week per live game (around 20 minutes a week).
- [ ] One studio-wide Roblox community group (not one per game), so each new game starts with the last one’s fans. No Discord or X for now.

### Launch sequence

1. **Friends bug week:** 5 to 10 friends, private, fix what breaks. From game 2 on, group fans join.
2. **Quiet public launch:** no ads, watch FunnelKit and Creator Analytics for a week.
3. **Gate:** organic Day-1 return at least 15%, no crash in the opening, Studio test list passes on a low-end phone.
4. **Creators:** two weeks either side of the ad push, use Rscout (launch month only, $19+) to reach small and mid creators (10k to 100k) in the genre. Offer early access, a creator code and a creator badge; pay only a proven few.
5. **Ads:** Ads Manager, objective Plays, All Players, no targeting at first, a daily budget over 5 to 7 days (10,000 Robux is about 1,400 to 2,000 a day), 2 to 3 thumbnails, check days 1 and 2. CTR goal 2.5%. Pause if over 35% of first sessions end under a minute or under 50% reach the first stage. nate approves every campaign.
6. **Launch week extras:** one launch-week cosmetic, a free-item code in each clip and an invite-a-friend reward. All cosmetic, nothing social-media-gated.

### Launch order

Mossbell Stand first, then Capeline, then Ragdoll Rides, unless nate changes it.

## Playtest to release checklist

Each phase ends with a gate; the next phase starts only when every box above it is ticked. Copy this into each game’s `notes/Tasks.md`.

### Day 0: before code

- [ ] Build spec covers every system, with numbers, the target rating and the monetization menu.
- [ ] Repo, `rokit.toml`, CLAUDE.md pointing here, `notes/` files, FunnelDef drafted.
- [ ] Art direction and UI style guide written (palette, fonts, shapes).

### Build

- [ ] Core verb fun in a grey box within the first week; first 30 seconds playable with no tutorial.
- [ ] Every milestone: lint, tests, call check, place build, a Studio MCP playtest with screenshots.
- [ ] Touch, keyboard and gamepad for each new action as it is built, never later.

### Alpha gate (nate plays it)

- [ ] Whole loop playable start to end on PC and phone (Device Emulator plus one real phone).
- [ ] No errors in a 20-minute session; errors that do happen show on screen.
- [ ] Performance budgets met in the busiest scene; 30-bot load test passes.
- [ ] Popups audit: play 10 minutes and count interruptions; anything not caused by the player goes.
- [ ] No AI slop pass: every visible word, icon and thumbnail read by a person.

### Friends bug week

- [ ] 5 to 10 friends, private server, one form for bugs.
- [ ] Save safety tests: rejoin, server hop, leave mid-purchase, old save versions.
- [ ] Every crash and blocker fixed; `notes/Build Log.md` has one line a playtest.

### Release gate (before going public)

- [ ] Content Ratings Questionnaire done; rating matches the spec.
- [ ] Policy checks: PolicyService gates, odds if any paid random items, no free text, subscriptions rules.
- [ ] Products and passes created with real ids, prices in Managed Pricing; every receipt tested.
- [ ] Analytics confirmed: `[Funnel]` lines in Studio, events visible within 24 h of going live.
- [ ] Store page: custom icon, 3 thumbnails, 30 s video, description, game settings (genre, devices, max players, private servers).
- [ ] Launch-week cosmetic, codes and invite reward built and tested.
- [ ] nate’s OK to publish.

### After launch

- [ ] Quiet week, then the ads gate (Marketing plan).
- [ ] Day 2 and day 7 reviews of the funnels; the worst stage is the next fix.

## Live ops

A live game gets small, regular updates; Roblox recommends themed updates weekly and at least monthly ([monetization docs](https://create.roblox.com/docs/production/monetization)). Sized for a part-time studio with a $500 to $3,000 a month goal: modest, steady, data-picked.

| Rhythm | What happens | Time |
| --- | --- | --- |
| Daily (first 2 weeks) | Read errors and funnels, hotfix blockers | 15 min |
| Weekly | 3 clips, one small update or event, read the worst funnel stage, update the Build Log | 2 to 4 h |
| Every 2 to 4 weeks | A themed update: new cosmetics (some earned, some sold), a map piece or a mode tweak, an in-game event with event thumbnails | 1 to 2 days |
| Every season (6 to 10 weeks) | New season pass track, a returning-player reward, a recap post in the group | 3 to 5 days |
| Every 90 days | Price optimization results (once eligible), rating questionnaire re-check, Tools.md review | 1 h |

### Rules

- [ ] Change one big thing at a time, so analytics can tell what worked.
- [ ] Config-driven events: an event is data (dates, rewards, modifiers), not new code, so it ships without risk.
- [ ] Patch notes in the game and group, short and human.
- [ ] Never take away something players paid for; retiring an item means it stays owned.
- [ ] A kill-or-scale call at 6 weeks: if D1 and D7 stay under target after two update cycles, the game moves to maintenance and the next game gets the time.

## Sources

All opened on 2026-12-16. Roblox changes these pages often; re-check before a launch.

**Roblox official**

- [Connect to the Roblox Studio MCP server](https://create.roblox.com/docs/studio/mcp)
- [Assistant skills](https://create.roblox.com/docs/assistant/skills)
- [Third-party tools](https://create.roblox.com/docs/projects/external-tools)
- [Optimizing discovery (Roblox newsroom, June 2026)](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)
- [Discovery](https://create.roblox.com/docs/production/promotion/discovery)
- [Monetization overview](https://create.roblox.com/docs/production/monetization)
- [Subscriptions](https://create.roblox.com/docs/en-us/production/monetization/subscriptions.md)
- [Price optimization](https://create.roblox.com/docs/production/monetization/price-optimization)
- [Paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items)
- [Rewarded video ads for all ads-eligible creators (DevForum)](https://devforum.roblox.com/t/rewarded-video-ads-are-now-available-to-all-ads-eligible-creators/4063278)
- [Content ratings](https://create.roblox.com/docs/production/promotion/content-maturity)
- [Roblox Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select)
- [Security and cheat mitigation tactics](https://create.roblox.com/docs/scripting/security/security-tactics)
- [Design for performance](https://create.roblox.com/docs/performance-optimization/design)
- [Memory consumption](https://create.roblox.com/docs/projects/performance-optimization/memory)
- [Mobile input](https://create.roblox.com/docs/input/mobile.md)
- [PreferredInput release (DevForum)](https://devforum.roblox.com/t/full-release-introducing-preferredinput-and-improved-touch-capabilities/3750890)
- [Cross-platform development](https://create.roblox.com/docs/projects/cross-platform)
- [Position and size UI objects](https://create.roblox.com/docs/ui/position-and-size)
- [UI and UX design](https://create.roblox.com/docs/production/game-design/ui-ux-design)
- [Adaptive design guidelines](https://create.roblox.com/docs/production/publishing/adaptive-design)
- [Accessibility guidelines](https://create.roblox.com/docs/production/publishing/accessibility)

**Community and third party**

- [studio-rust-mcp-server, archived April 2026](https://github.com/Roblox/studio-rust-mcp-server)
- [robloxstudio-mcp (community, MIT)](https://github.com/Chrrxs/robloxstudio-mcp)
- [ProfileStore (DevForum)](https://devforum.roblox.com/t/profilestore/3190543)
- [“Every AI tool for Roblox Studio” thread and replies (DevForum)](https://devforum.roblox.com/t/every-single-ai-tool-u-need-w-roblox-studio-2026/4621350)
- [Wikipedia’s guide to AI writing tells (TechCrunch)](https://techcrunch.com/2025/11/20/the-best-guide-to-spotting-ai-writing-comes-from-wikipedia/)
- [Claude Code Remote Control](https://code.claude.com/docs/en/remote-control)

**Our own notes**

- Project files `marketing/Paid Ads Playbook.md`, `marketing/Rscout Review.md`, `analytics/` (FunnelKit)
- [Rules check, 2026-11-13](https://claude.ai/artifact/5bmSSoaNyW9HTaD6Ezs4b1)
