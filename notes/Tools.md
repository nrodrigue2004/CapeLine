# Tools review (standing rule: consider third-party tools for every part of the game)

Downloads are OK (nate, 2026-11-16); anything paid needs nate's OK first. Check every license before use and
record the source here. Status: Using / Recommended (milestone) / Paid (ask nate) / Skipped (why).

## Code and pipeline
- Rojo 7.4.4, Selene, StyLua, Lune (MPL-2.0 / MIT): Using. Build, lint, format, headless tests.
- Roblox Studio MCP (built into Studio Assistant): Using when nate's Studio is open. Lets a session run Play tests and read Output; the best way to prove client code. See the roblox-dev-setup memory.
- ProfileStore by loleris (MIT, github.com/MadStudioRoblox/ProfileStore): Skipped for M3. The spec says to reuse the Ragdoll Rides saving package (session lock, migrations), which is ported into DataService with the same lock rules. Revisit only if the Studio save tests (M3 items 15 to 17) show a problem.
- Blink (MIT, github.com/1Axen/Blink), an IDL that compiles compact buffer remotes: Recommended to evaluate at M4 if the 20 KB/s per player budget is tight at 30 players. Our own EnemyBuffer already packs the hot path.
- luau-lsp 1.32.0 (MIT, github.com/JohnnyMorganz/luau-lsp): Using since M6 (the download works now). `rojo sourcemap default.project.json -o sourcemap.json`, then `luau-lsp analyze --sourcemap=sourcemap.json --definitions=<1.32.0 globalTypes.d.luau> --platform=roblox src`. Nonstrict optional-value warnings are noise; new errors in changed files get read.
- Jest-Lua / TestEZ: Skipped; Lune tests cover the pure modules without Studio.

## Art, VFX and animation
- Roblox Animation Editor (built in, free): Recommended for hero cast poses and the 6 robot rigs (walk, aim, slam, stab). The M2 robots are posed in code until then.
- Moon Animator 2: Paid (ask nate). Faster animation work; not needed for launch.
- Blender 5.0.1 as the `bpy` Python module (GPL; what we make with it is ours): Using since 2026-11-16. Installed in Claude's workspace with uv (`uv venv --python 3.11 ~/tools/bpyenv`, `uv pip install bpy`; download.blender.org is blocked there, PyPI works). Scripts in art/blender build, export and preview the meshes. The Blender MCP (github.com/ahujasid/blender-mcp, MIT) is Skipped: it drives a Blender window on a PC, and scripted builds are repeatable without one.
- scikit-image 0.26 (BSD-3-Clause, scikit-image.org; with scipy, BSD-3): Using since 2026-11-22 in the bpy env (`uv pip install --python ~/tools/bpyenv/bin/python scikit-image`) for marching cubes in art/blender/morph.py (the Morph creatures as smooth distance fields).
- Kenney assets (CC0, kenney.nl): Recommended for UI shapes and placeholder textures (M10).
- game-icons.net (CC BY 3.0, attribution in the game description): Recommended for the 120 ability, slot and tier icons (M2 to M9), recoloured to one style.
- Creator Store free models and VFX: Recommended only after a license and script check (free models can hide scripts); restyle to the palette.
- AI 3D generators (Meshy, Tripo): Paid tiers (ask nate). Possible for props and hair at M9.

## World (M4)
- Roblox streaming built-ins (StreamingMesh level of detail, Atomic models, RequestStreamAroundAsync): Used. No third-party city generator fits a seeded, hashable tile array, so WorldGen is our own code.
- Roblox SHA libraries on GitHub (e.g. pure-Luau hashing modules, MIT): Skipped; the M4 hash only has to match between servers, so a 20-line FNV-1a does the job without a dependency.

## Destruction (M5)
- Voxel and fracture destruction modules from the DevForum and GitHub (e.g. VoxBreaker-style part splitting): Skipped, licence not reviewed since not used. They split parts at run time on the server and replicate every piece, which a 30-player server cannot afford; the spec wants state-only replication, so the Chunker is our own seeded code.
- Roblox built-in particle texture rbxasset://textures/particles/smoke_main.dds: Used for collapse dust (ships with the engine, no download). Replace with a generated texture at the art pass.

## Audio
- Creator Store audio (Roblox-licensed for use on Roblox): Recommended for the 110 effects and 3 music loops (M11).
- Freesound (check each clip: CC0 preferred, CC BY needs credit): Recommended as a backup source.

## Analytics and monetization
- Roblox AnalyticsService custom events and funnels (built in): Recommended for M12, as in Ragdoll Rides and Mossbell Stand.
- Roblox Creator Dashboard price testing for passes: Recommended after launch.

## World activity (M6)
- Roblox ProximityPrompt (built in): Used for rescues and the Contract Board, so the server checks range without extra remotes.
- Quest and objective frameworks on GitHub (e.g. generic Roblox quest modules): Skipped, licence not reviewed since not used. Incidents are short, seeded and pure-data tested (IncidentPlan); a framework would add instances and remotes the 2 Hz batched updates avoid.
- Boss fight frameworks (DevForum boss AI kits): Skipped for the same reason; BossSim is pure data so Lune can simulate whole fights.

## Story (M7)
- Roblox ProximityPrompt (built in): Used for NPC Talk and the opening citizen, so the server checks range without extra remotes.
- Dialogue and quest kits on GitHub and the DevForum (dialogue trees, quest log modules): Skipped, licences not reviewed since not used. Lines are fixed data in Config.Story (no free text) and StoryPlan is pure and tested in Lune.
- Moon Animator 2 and the built-in Animation Editor (Studio plugins): Recommended for nate when the cinematic and the War-Frame get real animation (M11 juice pass); nothing to install now. Moon Animator is a paid plugin, so it needs nate's OK.
- Text-to-speech or AI voice services for the mentor lines: Not used; listed on the Launch Checklist (licence for commercial use, no real actor likeness).

## PvP and safety (M8)
- Roblox TextChatService ShouldDeliverCallback (built in): Used for quick-mute on this device only.
- Roblox DataStoreService (built in): Used for the manual review queue (kicks, reports, trades).
- Server-authoritative movement frameworks on GitHub (e.g. Chickynoid, MIT): Skipped. They replace the whole character controller with server-simulated movement; Capeline's client-owned flight plus MoveGuard's speed budget already pull cheaters back, and swapping the controller would mean redoing M1's tested movement feel.
- Anti-exploit kits from the DevForum (remote spy blockers, client-side detectors): Skipped, licences not reviewed since not used. Client-side detection can be deleted by an exploiter; everything that matters (flag, hits, rewards, cooldowns) is already decided on the server.

## Creator, HQ and shops (M9)
- Roblox MarketplaceService ProcessReceipt and PromptGamePassPurchase (built in): Used, with the receipt flow ported from Ragdoll Rides (grant once per purchase id, PurchaseGranted only after a save).
- Roblox ViewportFrame + WorldModel (built in): Used for the creator and shop preview on a copy of your own hero.
- Roblox HumanoidDescription and the avatar catalog (built in): Skipped. Catalog accessories are other creators' items (IP and cost) and would not match the piece-based, original look.
- Character customisation kits on GitHub and the DevForum (avatar editors, outfit systems): Skipped, licences not reviewed since not used. Looks must pack into one 32-byte record for saves and replication, which LookCodec does in a few lines.
- Blender (free, GPL; the output is yours) and Roblox's Avatar Auto-Setup: Recommended for the M10 or M11 art pass to replace the box pieces with meshes; needs nate's PC.
- Robux price testing in the Creator Dashboard: Recommended after launch (the starter pack price A/B).

## UI, accessibility and squads (M10)
- Roblox UITextSizeConstraint (built in): Used. Kit.setTextScale raises every label's MaxTextSize for the 100 to 160% text size.
- Roblox ControlModule and the default touch thumbstick (built in): Kept for right-handed touch; replaced by our own stick for left-handed and one-hand modes because the default one can't be moved.
- Roblox gamepad UI selection (built in): Used as is; Kit buttons are selectable, so the new screens need no extra code. Studio test M10 15 checks it.
- Roblox Party and Experience Invite APIs (SocialService:PromptGameInvite): Recommended for M12 (inviting friends into the server grows reach); squads themselves stay per server.
- UI libraries on GitHub (Fusion, MIT; React-Lua, MIT; Iris, MIT): Skipped. Every screen already uses Kit; moving now would mean restyling working systems (CLAUDE.md rule 1). Fusion is worth a look for the next game.
- Colorblind simulators (Studio's built-in Accessibility color simulation, Coblis web tool, free): Recommended for nate's M10 Studio pass on the radar and map.

## Juice and audio (M11)
- Roblox built-in client sounds (rbxasset://sounds, shipped with every Roblox client): Used as the placeholder for every juice sound until licensed ids are picked. Free to use in experiences; they are generic and too few, so they are not the final mix.
- Roblox Creator Store audio (free, Roblox-licensed for use in experiences): Recommended for the 110 effects and 3 music loops; nate picks and checks each id (Launch Checklist). Roblox's own uploads and "Roblox"-owned tracks are the safest licences.
- Roblox SoundGroup, ColorCorrectionEffect, HapticService (built in): Used for the mix groups and ducking, Photo Mode grades and vibration.
- Free SFX sites (Kenney.nl CC0 audio packs, freesound.org CC0 only, Sonniss GDC bundles royalty-free): Recommended if the Creator Store lacks a sound; upload needs nate's account (audio upload counts against Roblox's monthly limits).
- Generated voice lines (any TTS or AI voice tool): Possible for the 4 voice packs (24 clips); needs nate's OK and a licence check for commercial use. Not used yet.
- Particle and juice libraries on GitHub (ForeverHD's Zone and similar; Roblox "Spring" modules, MIT): Skipped. JuiceFx is a few tweens; a library adds weight without new feel.

## M12 Test and launch prep
- Roblox AnalyticsService (built in: LogCustomEvent, LogFunnelStepEvent, LogOnboardingFunnelStepEvent): Used. Free, shows in the Creator Dashboard, hashes user ids; no outside analytics service is needed (same as Ragdoll Rides). Pattern ported from Ragdoll Rides.
- Third-party analytics (GameAnalytics Roblox SDK, MIT; PlayFab): Skipped for launch. The Dashboard covers the spec's funnels and KPIs; GameAnalytics adds cohorts and A/B tests and could come later, but it sends player data to an outside service, which needs nate's OK and a privacy review.
- Roblox experience icon and thumbnail A/B testing (Creator Dashboard, built in): Recommended for the 3 icon variants once art exists (verify it is available for the experience).
- Image generation for the icon, thumbnails and concept art (any tool nate picks): Needed; check the tool's licence allows commercial use and note it here. Not used yet.
- Store art (2026-11-17): the icon and thumbnail candidates are rendered with our Blender pipeline (above) and finished with PIL, no image generator, so nothing to licence. Caption font: Inter Black Italic (SIL Open Font License 1.1, free for commercial use; the system copy, not shipped in the game).
- Playtest tools (Roblox private servers, Studio Team Test, the Creator Dashboard Error report): Used by the Playtest Kit; all built in and free.
- Roblox's default blocky R15 body (pt-fit, 2026-11-19): its part sizes, centres and attachments were taken as numbers into Config.RobloxRig, cross-checked with a public R15 rig dump on GitHub (fleasion R15RIG.rbxmx; only the numbers, no file shipped). Its 15 meshes are fetched from Roblox by art/fit/robloxbody.py into build/ for the fit previews only, never shipped or committed.
- DracoPy (Apache-2.0, pip) and SciPy (BSD-3-Clause, pip) (fix-weapons, 2026-11-19): decode Roblox's mesh files (v7 COREMESH is Draco) and test surface contact for art/upload/meshcheck.py and art/weapons/simcheck.py; dev tools only, nothing shipped.

## Sounds (the sounds pass, 2026-11-19)
Every source is CC0 (public domain: no credit needed, commercial use and redistribution allowed). Downloaded from GitHub mirrors (kenney.nl, opengameart.org and freesound.org are blocked from the cloud), each into its own folder, licence files read. Used by art/audio/build.py and music.py.
- Kenney audio packs, CC0 (licence text in each pack: "Creative Commons Zero, CC0 ... free to use in personal, educational and commercial projects"): Impact Sounds, Sci-Fi Sounds, RPG Audio, Digital Audio, Music Jingles (Godot ports by Boyquotes, LICENSE CC0-1.0), Interface Sounds and UI Audio (Godot packaging by Calinou, the Kenney licence txt inside). Used: impacts, metal, glass, mining, punches, explosions, lasers, force fields, thrusters, clicks, coins, books. Voiceover Fighter (CC0) downloaded, not used (announcer lines, not hero voices). Voiceover pack (the GPL-tagged port) not downloaded.
- EternityForest/Free-SFX (repo LICENSE CC0 1.0; every folder notes its source): rubberduck's OpenGameArt CC0 packs (BreakingFalling, Bang, WoodMetal, SFX100, SFX100V2 incl. the highway and water loops, WaterSplashSlime, RPG), qubodup's Swooshes (public domain/CC0), Owlish Sound Effects Pack (OpenGameArt), Superpowers asset packs (Sparklin Labs, CC0), Electricity pack (OpenGameArt CC0), PagDev fire loop (OGA CC0), Ship's Bells (free bells, public domain by its author's grant), JaggedStone Magic Spell SFX (OGA CC0), qubodup Ghost Moans. Freesound items in it are each marked CC0.
- The Ambient atlas (alive-world, 2026-11-20; art/audio/build.py build_ambient, uploaded 87961900044653): every source CC0 and already on disk from the sounds pass (no new downloads: kenney.nl, opengameart.org, freesound.org and the GitHub mirrors were all blocked from the cloud that day). From Free-SFX (repo LICENSE CC0 1.0): Owlish Sound Effects Pack (OpenGameArt, https://opengameart.org/content/sound-effects-pack, CC0) `Human/solo-clap.opus` (the applause's claps), `Human/gasp1.opus` (the crowd's gasp), `Human/wolf-whistle.opus` and `Human/attention-whistle.opus` (the crowd's whistles); rubberduck's OpenGameArt CC0 loops `Loops/rain.opus` and `WaterSplashSlime/loop_rain.opus` (https://opengameart.org/content/40-cc0-water-splash-slime-sfx; the rain bed) and `SFX100V2/sfx100v2_loop_highway.opus` (the park's far traffic). From Kenney (CC0): Sci-Fi Sounds `space_engine_low_002.ogg` (the scanner's hum) and `engine_circular_001.ogg` (the winch's motor), RPG Audio `metal_click.ogg` (its ratchet), Impact Sounds `impact_metal_heavy_001/003.ogg` (its clunks), Interface Sounds `tick_002.wav` (the radio's key-up). Our own synth: the gulls' cries, the park's birds and breeze, the crowd's murmur, the radio's static and beep, the hum's throb. A real crowd cheer recording (voices, not just applause and whistles) is NEEDS NATE. The Meta Oculus Audio Pack's birds and rain (CC BY 4.0) were not used.
- The newer paths' own sounds (2026-11-22, art/audio/build.py new_paths, in the Hits atlas 92393537830940): the same CC0 packs re-downloaded from the GitHub mirrors (Boyquotes' Kenney Godot ports, Calinou's, EternityForest/Free-SFX, LICENSE CC0 1.0 read again), plus from Free-SFX, each with its README read: Freesound matrixxx "lion-growl" (CC0; Beast), BennettFilmTeacher "ticking-stopwatch" and paulprit "fly-fish-reel-slow-wind" (CC0; Time), shelbyshark "HorrorSting4" (CC0; Dark), bonebrah "stone_door" (OpenGameArt CC0; Nature), Owlish's paper, impacts, rustle and sci-fi black holes (OpenGameArt CC0), rubberduck's Mud and RPG creatures (OGA CC0), qubodup's Ghost Moans (CC0; Soul), Ship's Bells (Time's Zero Hour).
- Kenney Voiceover Pack (two voices, CC0), from the GitHub port Boyquotes/kenney-voiceover-fighter-for-godot (repo LICENSE CC0 1.0, read 2026-11-23): the 4 creator voice packs' 24 lines, re-voiced per pack (pitch by ffmpeg rubberband, filters, room) in art/audio/build.py build_voice into the Voice atlas (77011763625417). The sister repo Boyquotes/kenney-voiceover-for-godot carries a GPL-3 LICENSE and is NOT used.
- VS Chamber Orchestra: Community Edition (Versilian Studios, github.com/sgossner/VSCO-2-CE): CC0 1.0 (LICENSE checked 2026-11-21). The orchestral samples (brass, strings, woodwinds, harp, glockenspiel, timpani, cymbals, gong, drums) behind the music since 2026-11-21 (art/audio/orch.py); a sparse checkout under the download root as VSCO/.
- Meta Open Sound (facebookincubator/Meta-open-sound): the Meta Piano samples are CC0 1.0 (used in the reward chimes and the music). Its Oculus Audio Pack is CC BY 4.0 and is NOT used.
- Our own: every synth layer (dsp.py: thumps, rumbles, whooshes, bells, horns, sirens, wind, gulls, heartbeat) and the music (music.py) are original, made here.
- Not used: Sonniss GDC bundles (host blocked; their licence allows use in games but not redistributing raw files).
- Roblox Creator Store music by APMOfficial (Roblox's licensed APM Music catalogue, free to use in any Roblox experience; 2026-12-18, gaps125): the city, mission, fight, boss, Deep and HQ pieces in Config.Audio.music (city* and lib* rows, each with its asset id and the library's title). Played by id from Roblox, never downloaded or redistributed.
- CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu; BVH conversion by Bruce Hahne / cgspeed.com, mirrored at github.com/una-dinosauria/cmu-mocap), checked 2026-11-22: "This data is free for use in research and commercial projects worldwide" (READMEFIRST.txt). Used for the givers', helpers' and citizens' wave, talk and shrug (art/anims/mocap.py -> Shared.NpcMocap, EL 213); credit line kept in the generated file: "The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217." Raw BVH files stay in build/mocap (not committed). Also (Lane B 2026-11-23) the walk 07_01, run 09_01 and jog 16_35 as whole-body gait cycles for the prologue crowd and the citizens (art/anims/loco.py -> Shared.NpcGait). And the second "superhero" capture 55_22 for the Power Up and Comic Pose emotes (EL 214).
