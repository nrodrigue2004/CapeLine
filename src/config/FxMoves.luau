-- Every ability's own look (nate's playtest 2026-11-19: "Need more unique effects"). On top of its path's
-- palette and look (Config.Fx.paths: head, mark, flourish, dash, drift, motes, super moment), each of the 224
-- powers has a recipe here, drawn by the client's Fx/AbilityFx (rules and costs in Shared.FxPlan):
--   flair   the cast flourish on the caster (every slot, basics too): a sigil, a ground crack, an aura burst...
--   hit     what lands on every hit and at the move's area (a nova's heart, a landing): a shockwave ring, a
--           crater, sparks, shards, a splash, a pillar of light...
--   trail   what streams behind what flies (bolts, chain hops, lines, dashes, leaps)
--   screen  supers (and Bullet Time, FxPlan.SKILL_SCREENS): the caster's screen moment (letterbox bars, speed lines, a slash across the screen...)
--   head, mark, cast (optional) swap the path's own head, hit mark or cast flourish for this move only, using
--           any path's drawing (FxPlan.HEADS, MARKS, CASTS) in this path's colours
--   size    how big its head, hit and flair draw (1 = the path's size)
-- Uniqueness (tests/fx_unique_test.luau): inside a path no two moves share a flair, no two share a hit, and no
-- two moves that fly share a trail, so every move reads as its own even in the same colours.
-- Weapon moves are not here: they keep their own visuals. PLACEHOLDER ART: part-built shapes plus the effects
-- library's sheets until the VFX pass (the rune and scorch sheets are uploaded, Config.Fx.lib.textures; rings,
-- hoops, stones, crystals and crescents are Art.Powers meshes since 2026-11-20).

return {
	-- what each recipe name costs at the high preset: part-built pieces (FxLib.pieces scales them per preset)
	-- and particles by kind (scaled like FxPlan.plan). A trail emits its particles at `trailPoints` points.
	-- AbilityFx draws exactly these counts, so the budget tests check what is really drawn.
	kit = {
		trail = {
			none = { parts = 0, fx = {} },
			ribbon = { parts = 1, fx = { wisp = 1 } }, -- a thin bright ribbon in the accent colour
			spiral = { parts = 6, fx = {} }, -- beads spiral around the flight
			beads = { parts = 5, fx = { spark = 1 } }, -- a dotted line of beads that pop
			zigzag = { parts = 4, fx = { crackle = 1 } }, -- a jagged bolt beside the flight
			twin = { parts = 2, fx = {} }, -- two thin lines either side
			comet = { parts = 1, fx = { ember = 2 } }, -- a fat comet tail with embers
			wake = { parts = 4, fx = {} }, -- rings standing across the flight, like a sonic wake
			sparkle = { parts = 0, fx = { star = 2 } }, -- twinkles left behind
			smoke = { parts = 0, fx = { smoke = 2 } }, -- a smoke streak
			vine = { parts = 5, fx = { leaf = 1 } }, -- a thorny vine twists along behind (Nature)
			ticks = { parts = 5, fx = { chime = 1 } }, -- clock ticks stand along the flight and blink out in turn (Time)
			ghost = { parts = 4, fx = { sand = 2 } }, -- see-through afterimages of the hero fade in a row (Time)
			starfield = { parts = 4, fx = { stardust = 2 } }, -- a strip of night sky with stars in it, folding shut (Space)
			chain = { parts = 6, fx = { soulfire = 1 } }, -- spectral chain links hang along the flight and snap away (Soul)
			-- the Rogue rework (2026-11-21)
			rifling = { parts = 4, fx = { photon = 1 } }, -- rings of light spin down the shot like rifling (Marksman)
			cable = { parts = 5, fx = { hardlight = 1 } }, -- a cable of hard-light segments, blinking out (Engineer)
			cards = { parts = 4, fx = { glitter = 1 } }, -- playing cards flutter along the path and flip away (Trickster)
			inkdrip = { parts = 5, fx = { spatter = 1 } }, -- ink drips fall off the flight and splat (Dark)
			tendril = { parts = 6, fx = { gloom = 1 } }, -- a black tendril writhes along behind, then snaps back (Dark)
			notes = { parts = 4, fx = { eqspark = 1 } }, -- musical notes tumble off the flight and float up (Sound)
			machrings = { parts = 4, fx = { ripple = 1 } }, -- vapour rings stand along the dash and blow out (Sound)
			pawtrail = { parts = 4, fx = { fur = 1 } }, -- paw prints pressed along the pounce (Morph)
			hoofdust = { parts = 3, fx = { dust = 1 } }, -- hoof dust kicked up down the charge (Morph)
			sinew = { parts = 6, fx = { puff = 1 } }, -- a living teal tendril stretched to the target, reeling back (Morph)
			dotline = { parts = 5, fx = { halftone = 1 } }, -- halftone print dots pop along the flight (Reality)
			pencil = { parts = 6, fx = { paperbit = 1 } }, -- a dashed pencil line is drawn and rubbed out (Reality)
			glitchtrail = { parts = 5, fx = { glitchbit = 1 } }, -- shifted-colour slabs jitter and blink out (Reality)
			filingstream = { parts = 4, fx = { filing = 2 } }, -- iron filings stream along the flight in a spiral (Magnetism)
			polarline = { parts = 5, fx = { polar = 1 } }, -- a red-to-blue field line strings out behind and snaps (Magnetism)
			plasmastream = { parts = 3, fx = { plasma = 2 } }, -- magenta plasma drips off the path and fades up (Energy)
			lancetrail = { parts = 3, fx = { plasma = 1 } }, -- a white-hot streak in a magenta sheath burns along (Energy)
			gustline = { parts = 3, fx = { windstreak = 2 } }, -- a corkscrew of air spins off the dart's line (Gale)
			frontwake = { parts = 4, fx = { windstreak = 1, dust = 1 } }, -- dust rolls up behind the pressure wall (Gale)
			stretch = { parts = 5, fx = { quickdrop = 1 } }, -- a stretched quicksilver arm springs back (Mimic)
			slick = { parts = 5, fx = { quickdrop = 1 } }, -- a slick silver streak shines on the street and dries (Mimic)
			echotrail = { parts = 4, fx = { mirrorglint = 1 } }, -- mirror ripple rings spread along the shot (Mimic)
		},
		hit = {
			none = { parts = 0, fx = {} },
			ring = { parts = 1, fx = { shock = 1 } }, -- a flat shockwave ring
			crater = { parts = 4, fx = { scorch = 1, dust = 2 } }, -- a scorched crater and chips
			sparks = { parts = 2, fx = { spark = 8 } }, -- a spark spray and a glint
			shards = { parts = 6, fx = { glow = 1 } }, -- glassy shards burst out
			splash = { parts = 6, fx = { bubble = 3 } }, -- a crown of drops
			pillar = { parts = 1, fx = { wisp = 3 } }, -- a pillar of light shoots up
			starburst = { parts = 6, fx = { star = 1 } }, -- spikes burst out flat in a star
			petals = { parts = 5, fx = { wisp = 2 } }, -- flat petals spin outward
			spiral = { parts = 0, fx = { vortex = 1, implode = 1 } }, -- a vortex sucks in
			cross = { parts = 2, fx = { slash = 2 } }, -- an X cut
			bloom = { parts = 1, fx = { glow = 1 } }, -- a sphere blooms and fades
			shatter = { parts = 6, fx = { shard = 4 } }, -- cubes shatter and fall
			bubble = { parts = 1, fx = { bubble = 4 } }, -- a bubble wraps the target and pops
			rays = { parts = 5, fx = { star = 2 } }, -- rays fan up out of the hit
			cage = { parts = 6, fx = { spark = 2 } }, -- bars rise around the target
			rune = { parts = 1, fx = { rune = 1 } }, -- a rune circle under the target
			-- Nature (2026-11-21)
			thorns = { parts = 6, fx = { leaf = 2 } }, -- hooked thorns jab up out of the ground round the target
			roots = { parts = 4, fx = { dust = 2, rock = 2 } }, -- gnarled roots arch up out of the ground and sink
			spores = { parts = 3, fx = { pollen = 6 } }, -- puffballs burst into a golden spore cloud
			-- Time (2026-11-21)
			clock = { parts = 3, fx = { chime = 2 } }, -- a small clock face stands on the hit, its hand sweeps back
			ripple = { parts = 3, fx = { sand = 2 } }, -- rings of bent air ripple out flat and slow
			gears = { parts = 5, fx = { chime = 1 } }, -- gears spin out of the hit and slow to a stop
			stillframe = { parts = 4, fx = { glow = 1 } }, -- a still frame's corners snap round the target
			sand = { parts = 2, fx = { sand = 8 } }, -- a burst of golden sand, a grain cloud that hangs
			rust = { parts = 5, fx = { dust = 3 } }, -- orange rust flakes peel off and drift down
			-- Space (the rework, 2026-11-21)
			stars = { parts = 4, fx = { stardust = 3 } }, -- four-point stars pop out of the hit and twinkle out
			crease = { parts = 3, fx = { stardust = 2 } }, -- a white fold line slashes across, stars spill out of it
			portal = { parts = 3, fx = { stardust = 3 } }, -- a flat portal ring opens on the ground, stars inside
			wormhole = { parts = 5, fx = { implode = 1 } }, -- rings recede down into the ground like a tunnel
			glass = { parts = 6, fx = { stardust = 2 } }, -- space cracks like a pane, dark shards with stars fly out
			nebula = { parts = 2, fx = { stardust = 6 } }, -- a soft cloud of violet stardust blooms and hangs
			pocket = { parts = 2, fx = { stardust = 3 } }, -- a sphere of night closes round the target
			-- Soul (the rework, 2026-11-21)
			shackle = { parts = 4, fx = { soulfire = 1 } }, -- ghost chain loops close round the target
			ghostfire = { parts = 3, fx = { soulfire = 5 } }, -- cold ghost flames lick up the target
			harvest = { parts = 4, fx = { soulfire = 2 } }, -- little cores rise out of the hit and float up
			corebreak = { parts = 6, fx = { spark = 4 } }, -- the core bursts in a ring of ghost-flame shards
			-- Marksman (the Rogue rework, 2026-11-21)
			bank = { parts = 3, fx = { photon = 3 } }, -- a bright angle line glances off the plating
			pierce = { parts = 3, fx = { photon = 4 } }, -- a hole of light punched through, streaks out the back
			scopering = { parts = 3, fx = { glow = 1 } }, -- a wide scope lens with a crosshair stands over the area
			flarepop = { parts = 2, fx = { spark = 6 } }, -- a white flare pops and sizzles
			weakspot = { parts = 4, fx = { star = 1 } }, -- a target ring locks onto the weak spot, four ticks close in
			-- Engineer
			rivets = { parts = 3, fx = { hardlight = 2 } }, -- glowing rivets stick in the hit and blink out
			hexpanel = { parts = 5, fx = { hardlight = 2 } }, -- hex panels click flat onto the ground in a ring
			weld = { parts = 3, fx = { spark = 5 } }, -- weld sparks and a hex ring as a construct assembles
			piston = { parts = 4, fx = { hardlight = 3 } }, -- a big hard-light fist slams out of the hit and back
			domehex = { parts = 6, fx = { hardlight = 2 } }, -- hex panels close round the target in a dome
			-- Trickster
			glitter = { parts = 2, fx = { glitter = 6 } }, -- a puff of stage glitter and a star
			cardburst = { parts = 6, fx = { glitter = 2 } }, -- a fan of cards bursts out and spins away
			-- Dark (2026-11-21)
			splatter = { parts = 5, fx = { spatter = 5 } }, -- ink splats flat round the hit, spiky droplets fly
			voidcrack = { parts = 5, fx = { voidmote = 3 } }, -- violet cracks of void split the ground open and seal
			inkpool = { parts = 4, fx = { gloom = 2 } }, -- an ink pool spreads and shadow hands reach up out of it
			tendrils = { parts = 6, fx = { spatter = 2 } }, -- ink tendrils whip up round the target and coil shut
			eyes = { parts = 6, fx = { voidmote = 2 } }, -- pairs of glowing eyes open in the dark round it and blink
			gloomdome = { parts = 2, fx = { gloom = 6 } }, -- a dome of rolling black smoke swells and hangs
			drain = { parts = 5, fx = { voidmote = 4 } }, -- violet motes are pulled out of the target toward the hero
			handprint = { parts = 6, fx = { gloom = 4, rock = 2 } }, -- a giant handprint presses into the ground
			-- Sound (2026-11-21)
			eqpop = { parts = 5, fx = { eqspark = 2 } }, -- equalizer bars pop up round the hit and drop back
			boomring = { parts = 2, fx = { ripple = 2 } }, -- a boom ring stands and blows out, a vapour puff
			subthump = { parts = 3, fx = { dust = 3, rock = 1 } }, -- a sub-bass ring slams the street, cracks run out
			windowshatter = { parts = 6, fx = { shard = 3 } }, -- panes of glass burst into shards
			hum = { parts = 3, fx = { ripple = 1 } }, -- shiver bands run up and down the target
			ping = { parts = 2, fx = { ripple = 1, glow = 1 } }, -- a sonar ping blip and its echo ring
			deflect = { parts = 3, fx = { ripple = 1, eqspark = 1 } }, -- a shot knocked back off a ringing wall
			bassring = { parts = 4, fx = { ripple = 2, dust = 2 } }, -- a speaker's bass ring rolls out low
			-- Morph (2026-11-21)
			suckers = { parts = 4, fx = { puff = 1 } }, -- pink sucker rings pop off the lashed robot
			updraft = { parts = 4, fx = { feather = 5 } }, -- a ring of wind and feathers spirals up
			pawprint = { parts = 5, fx = { fur = 4, dust = 2 } }, -- a giant four-toed paw print pressed into the ground
			hornburst = { parts = 5, fx = { rock = 3, dust = 3 } }, -- a V of cracks splits out ahead, horns' gleam
			snatch = { parts = 5, fx = { puff = 2 } }, -- a tendril coils round the target and cinches tight
			-- Magnetism (2026-11-21)
			filingburst = { parts = 4, fx = { filing = 3 } }, -- filings burst out and snap back into a spiral on the hit
			scrapkick = { parts = 5, fx = { chip = 2, polar = 1 } }, -- scrap bits kicked out round the plate's take-off
			magclamp = { parts = 4, fx = { filing = 2, polar = 1 } }, -- two blue horseshoe jaws clamp on the target
			polarclash = { parts = 5, fx = { polar = 3, chip = 1 } }, -- a red and a blue disc slam together, KLANK
			grind = { parts = 4, fx = { filing = 2, spark = 1 } }, -- scrap grinds the target, sparks fly
			platepeel = { parts = 6, fx = { chip = 2 } }, -- armour plates peel off the target and spin away
			repelblast = { parts = 3, fx = { polar = 2, dust = 2 } }, -- a red shove ring bursts outward
			scrapcrush = { parts = 6, fx = { chip = 3, rock = 2 } }, -- crushed scrap crumples together and falls
			-- Energy (2026-11-21)
			plasmapop = { parts = 3, fx = { plasma = 3 } }, -- a plasma glob pops and a ripple runs out flat
			boundring = { parts = 4, fx = { shock = 1, dust = 3 } }, -- a ground shock ring kicks up a ring of dust
			sinkblast = { parts = 6, fx = { plasma = 6, hexmote = 3 } }, -- a white-hot release blast, hex cells flying
			primeblast = { parts = 6, fx = { plasma = 5, rock = 3, shock = 1 } }, -- the primed thing detonates
			lancepierce = { parts = 4, fx = { plasma = 2, spark = 2 } }, -- the lance punches through: a hole of light
			hexcrack = { parts = 5, fx = { hexmote = 3 } }, -- hexagon cells crack off a shield and spin away
			brightpop = { parts = 4, fx = { plasma = 3, ember = 2 } }, -- a burning detonation, magenta flame
			novaring = { parts = 5, fx = { plasma = 6, dust = 3 } }, -- a ring of white-hot energy races over the street
			-- Gale (2026-11-23)
			gustpuff = { parts = 3, fx = { windstreak = 3 } }, -- a puff of air bursts, three swirl lines curl off it
			jetwash = { parts = 3, fx = { windstreak = 2, dust = 1 } }, -- the jet's wake flattens grass and grit aside
			eyewall = { parts = 4, fx = { windstreak = 2, swirlmote = 2 } }, -- a curved wall of wind slaps the robot round
			thermalpop = { parts = 5, fx = { swirlmote = 3, dust = 2 } }, -- a column of rising air bursts up out of the street
			frontslam = { parts = 5, fx = { windstreak = 3, dust = 3 } }, -- a flat wall of air slams flat and rolls on
			vacuumpop = { parts = 5, fx = { swirlmote = 4, dust = 2 } }, -- the air rushes back in with a thump, grit spiralling
			tailgust = { parts = 3, fx = { windstreak = 2 } }, -- a ribbon of wind loops round the hero and away
			funnelhit = { parts = 6, fx = { swirlmote = 5, dust = 4, rock = 2 } }, -- grit and chunks whip past in the spin
			spikebed = { parts = 7, fx = { rock = 2, fur = 2 } }, -- tendril spikes burst up in a ring and curl in
			fists = { parts = 6, fx = { star = 3 } }, -- a flurry of cartoon fist pops round the hit
			trample = { parts = 6, fx = { dust = 5, rock = 3 } }, -- hoofprints stamped round in a ring, cracks between
			-- Reality (2026-11-21)
			kapow = { parts = 5, fx = { halftone = 3 } }, -- a jagged KAPOW starburst in yellow and ink
			erase = { parts = 4, fx = { paperbit = 2 } }, -- an eraser rubs the spot out, crumbs fly
			squeak = { parts = 4, fx = { halftone = 2 } }, -- little rubber ducks squeak up out of the spot and pop
			upsidedown = { parts = 4, fx = { glitchbit = 2 } }, -- two arrows flip upside down over the spot
			crumple = { parts = 6, fx = { paperbit = 4, dust = 2 } }, -- a paper ball crumples and the scraps scatter
			pixels = { parts = 6, fx = { glitchbit = 4 } }, -- pixel blocks in shifted colours scatter and blink
			cardboard = { parts = 4, fx = { paperbit = 3 } }, -- cardboard flaps fold flat round the spot
			papertear = { parts = 6, fx = { paperbit = 5, halftone = 3 } }, -- strips of torn paper curl up
			-- Mimic (2026-11-21)
			dropsplash = { parts = 5, fx = { quickdrop = 3 } }, -- a crown of liquid metal splashes off the fist
			puddleup = { parts = 4, fx = { quickdrop = 3 } }, -- a quicksilver puddle wells up under the robot and flicks it
			visorblink = { parts = 3, fx = { scanpixel = 3 } }, -- a copied robot visor blinks on over the spot
			slapprint = { parts = 5, fx = { quickdrop = 2, dust = 2 } }, -- a palm print spreads round the slap
			slicegleam = { parts = 5, fx = { mirrorglint = 3 } }, -- a blade's gleam slices past in an arc
			glassburst = { parts = 6, fx = { mirrorglint = 4 } }, -- mirror glass bursts out in shards
			rebound = { parts = 4, fx = { mirrorglint = 2, quickdrop = 1 } }, -- the shot bounces off a mirror ring
			chromewave = { parts = 6, fx = { quickdrop = 5, dust = 3 } }, -- a wave of chrome rolls out over the ground
			-- the original eleven paths' own (the distinctness pass, 2026-11-21: nate "A lot of them look very samey.")
			-- Storm: forked arcs and scorch; Frost: crystal growth and frost fog; Fire: licking flames, embers
			tesla = { parts = 4, fx = { crackle = 2 } }, -- arcs leap between three points round the target
			lichtenberg = { parts = 6, fx = { scorch = 1, spark = 2 } }, -- branching burn lines fork out over the ground
			ballspark = { parts = 3, fx = { spark = 3, glow = 1 } }, -- balls of lightning bounce off the hit and pop
			snowpuff = { parts = 3, fx = { flake = 4, smoke = 2 } }, -- a burst of snow and a cloud of frost fog
			icespikes = { parts = 5, fx = { shard = 3 } }, -- ice crystals grow up out of the ground round the hit
			iceblock = { parts = 2, fx = { shard = 3, flake = 2 } }, -- a block of ice closes round the target and cracks
			cinderburst = { parts = 5, fx = { ember = 5, scorch = 1 } }, -- glowing cinders blast out and a char ring
			flamelick = { parts = 4, fx = { flame = 2, ember = 2 } }, -- flame tongues lick up the target
			firering = { parts = 6, fx = { ember = 3 } }, -- a ring of flame tongues springs up round the landing
			-- Earth: rock chunks and ground cracks; Tide: water arcs, foam and droplets
			mudsplat = { parts = 4, fx = { dust = 2, bubble = 2 } }, -- mud splats flat and bubbles as it sinks
			rockjut = { parts = 5, fx = { rock = 3, dust = 2 } }, -- jagged rock spikes jut up through the street
			groundcrack = { parts = 6, fx = { dust = 3, rock = 2 } }, -- a crack web splits the ground, chunks pop up
			whirlpool = { parts = 4, fx = { bubble = 3 } }, -- water rings spin round and drain into the middle
			foamburst = { parts = 5, fx = { bubble = 4 } }, -- a ring of white foam bursts out, droplets flung
			waterspout = { parts = 3, fx = { bubble = 3, smoke = 1 } }, -- a spout of water shoots up and rains down
			-- Brawler: impact rings and dust shockwaves; Martial: speed lines and afterimages
			impactring = { parts = 3, fx = { dust = 2, shock = 1 } }, -- rings stand up off the hit, a dust puff
			powstar = { parts = 6, fx = { star = 1, dust = 2 } }, -- a fat comic impact star with rings round it
			dustwave = { parts = 4, fx = { dust = 5, shock = 1 } }, -- a wall of dust rolls out in a ring
			palmprint = { parts = 3, fx = { wisp = 2 } }, -- a glowing palm print stamps on the target, a ring off it
			speedstrike = { parts = 6, fx = { wisp = 1 } }, -- speed lines rush in to the hit from every side
			kiwave = { parts = 4, fx = { wisp = 3, flame = 1 } }, -- rings of ki roll out flat and flare up
			-- Juggernaut: heavy steel sparks and metal dents; Mind: psychic ripples and floating debris
			girderclang = { parts = 3, fx = { spark = 4 } }, -- a steel beam's flash and a clanging ring
			dent = { parts = 4, fx = { spark = 3, dust = 1 } }, -- a dented steel plate stamps on the hit, rivets pop
			steelspray = { parts = 2, fx = { spark = 8 } }, -- a fan of heavy orange sparks sprays off the hit
			debrisorbit = { parts = 5, fx = { rock = 1 } }, -- bits of street float up and circle the target
			mindwarp = { parts = 3, fx = { glyph = 1 } }, -- the air round the target bends in wobbling rings
			psicrush = { parts = 4, fx = { implode = 1, rock = 1 } }, -- rings crush in on the target, debris lifts
			-- Light: prisms, beams and lens flares; Blade: slash arcs and sword-light
			rainbow = { parts = 6, fx = { star = 1 } }, -- a prism's colours fan up out of the hit
			lightshaft = { parts = 2, fx = { wisp = 2, star = 1 } }, -- a shaft of light drops from the sky onto it
			glare = { parts = 3, fx = { glow = 1, star = 2 } }, -- a lens-flare glare: a bright cross and rings
			sliceline = { parts = 3, fx = { slash = 2 } }, -- a thin bright line slices through, the halves shift
			crossarc = { parts = 4, fx = { slash = 1, spark = 2 } }, -- two crescent arcs cross on the target
			bladerain = { parts = 6, fx = { spark = 2 } }, -- small swords of light rain down and stick round it
		},
		flair = {
			none = { parts = 0, fx = {} },
			sigil = { parts = 1, fx = { rune = 1 } }, -- a rune circle at the feet
			crack = { parts = 5, fx = { dust = 2 } }, -- cracks run out from the feet
			burst = { parts = 1, fx = { core = 1, spark = 4 } }, -- an aura burst at the chest
			spin = { parts = 2, fx = {} }, -- two rings spin around the body
			pillar = { parts = 1, fx = { wisp = 3 } }, -- a column of light up the body
			fan = { parts = 5, fx = {} }, -- lines fan out ahead
			orbs = { parts = 4, fx = { glow = 1 } }, -- orbs pop out round the hand and fly ahead
			vent = { parts = 0, fx = { smoke = 4, dust = 2 } }, -- a vent of smoke at the feet
			halo = { parts = 1, fx = { star = 2 } }, -- a halo over the head
			flash = { parts = 1, fx = { glow = 1, spark = 3 } }, -- a quick flash at the hand
			wings = { parts = 2, fx = { wisp = 4 } }, -- two wings of light open behind
			lines = { parts = 6, fx = { implode = 1 } }, -- lines rush in to the hand
			rune = { parts = 1, fx = { glyph = 1 } }, -- a glyph circle stands before the hand
			dust = { parts = 0, fx = { dust = 4, rock = 2 } }, -- dust and pebbles kick up
			blossom = { parts = 6, fx = { petal = 3 } }, -- petals swirl up round the body (Nature)
			hourglass = { parts = 3, fx = { sand = 3 } }, -- an hourglass turns over before the chest (Time)
			gears = { parts = 4, fx = { chime = 1 } }, -- gears mesh and spin round the hand (Time)
			fold = { parts = 2, fx = { stardust = 2 } }, -- two dark panes of space fold shut round the body (Space)
			orbit = { parts = 3, fx = { stardust = 1 } }, -- three small planets orbit the hand and fly ahead (Space)
			drift = { parts = 3, fx = { stardust = 4 } }, -- rings loosen off the feet and stardust drifts up (Space)
			palm = { parts = 3, fx = { soulfire = 1 } }, -- a see-through ghost hand shoots out past the real one (Soul)
			exodus = { parts = 2, fx = { soulfire = 3 } }, -- a see-through copy of the hero rises out of the body (Soul)
			mirror = { parts = 3, fx = { wisp = 2 } }, -- a double flickers in beside the hero, a beat behind (Soul)
			scythe = { parts = 4, fx = { soulfire = 2 } }, -- a crescent of ghost light sweeps round the body (Soul)
			-- the Rogue rework (2026-11-21)
			conjure = { parts = 4, fx = { hardlight = 2 } }, -- hard-light panels snap together at the hand
			vanish = { parts = 3, fx = { glitter = 6 } }, -- a curtain of glitter sweeps up the body (Trickster)
			inkrise = { parts = 4, fx = { gloom = 2 } }, -- ink pours up the body from the feet (Dark)
			gaze = { parts = 4, fx = { voidmote = 2 } }, -- two glowing eyes open over the shoulders and narrow (Dark)
			-- Sound (2026-11-21)
			clap = { parts = 3, fx = { ripple = 1 } }, -- two palms clap and a flat ring bursts from between them
			machburst = { parts = 3, fx = { smoke = 2 } }, -- a cone of vapour bursts off the back
			stamp = { parts = 2, fx = { dust = 3 } }, -- a foot stamps and a speaker cone pulses under it
			scream = { parts = 4, fx = { ripple = 1 } }, -- rings pour from the mouth
			fork = { parts = 3, fx = { eqspark = 2 } }, -- a tuning fork in the hand, its prongs ringing
			sonarsweep = { parts = 2, fx = { ripple = 1 } }, -- a sonar sweep line turns round the hero
			speakers = { parts = 4, fx = { ripple = 1 } }, -- two little speakers pop up at the shoulders and thump
			feathers = { parts = 5, fx = { feather = 4 } }, -- feathers burst and spiral off the body (Morph)
			pelt = { parts = 4, fx = { fur = 3 } }, -- stripes of fur ripple up the body (Morph)
			horns = { parts = 3, fx = { puff = 1 } }, -- two horns sprout from the head and gleam (Morph)
			limbs = { parts = 5, fx = { puff = 2 } }, -- arms sprout out of the back and flex (Morph)
			-- Reality (2026-11-21)
			inkflick = { parts = 3, fx = { halftone = 1 } }, -- a stroke of ink is flicked off the fingertips
			outline = { parts = 5, fx = { paperbit = 1 } }, -- a pencil outline of the hero flickers round the body
			toypop = { parts = 4, fx = { halftone = 2 } }, -- a jack-in-the-box spring pops up over the hand
			flip = { parts = 3, fx = { glitchbit = 1 } }, -- a little panel turns over above the hand
			sketchpad = { parts = 4, fx = { paperbit = 1 } }, -- a sketchpad page hangs ahead, a line drawn across it
			glitch = { parts = 4, fx = { glitchbit = 2 } }, -- the body's outline jumps aside in shifted copies
			paperfold = { parts = 3, fx = { paperbit = 2 } }, -- a paper sheet folds open like a pop-up book
			-- Energy (2026-11-21)
			plasmaflick = { parts = 2, fx = { plasma = 1 } }, -- a glob of plasma flicked off the palm, fingers aglow
			coilrings = { parts = 4, fx = { plasma = 1 } }, -- shock rings coil tight round the feet before the bound
			drinkglow = { parts = 4, fx = { plasma = 2 } }, -- the body's edges glow and the air round it is drawn in
			chargehand = { parts = 3, fx = { plasma = 1, spark = 1 } }, -- the hand crackles magenta, a hex in the palm
			lancedraw = { parts = 3, fx = { plasma = 1 } }, -- a line of white light stretches between both hands
			hexflash = { parts = 3, fx = { hexmote = 2 } }, -- three hexagon cells flash round the forearm, a bracer
			flareup = { parts = 4, fx = { ember = 2, plasma = 1 } }, -- magenta flame licks up both arms
			novacore = { parts = 3, fx = { plasma = 2 } }, -- a tiny white sun swells in the chest
			-- Gale (2026-11-23)
			palmgust = { parts = 2, fx = { windstreak = 1 } }, -- two fingers flick and a tight curl of air spins off them
			jetkick = { parts = 3, fx = { windstreak = 2 } }, -- a jet of wind kicks out under the feet
			eyespin = { parts = 4, fx = { swirlmote = 2 } }, -- a ring of grit starts to turn round the hero's knees
			liftpalms = { parts = 3, fx = { swirlmote = 1, windstreak = 1 } }, -- both palms sweep up and the air rises
			pushpalms = { parts = 3, fx = { windstreak = 2 } }, -- both palms shove and the air in front ripples flat
			drawin = { parts = 4, fx = { windstreak = 2 } }, -- a clawed hand pulls and streaks of air are drawn to it
			backwind = { parts = 3, fx = { windstreak = 2, swirlmote = 1 } }, -- a breeze gusts in behind the hero's back
			funnelcall = { parts = 3, fx = { swirlmote = 2 } }, -- one arm spins overhead and a little whirl forms
			pagecurl = { parts = 4, fx = { paperbit = 3 } }, -- a giant page corner curls up behind the hero
			-- Magnetism (2026-11-21)
			polarsnap = { parts = 3, fx = { polar = 2 } }, -- red and blue palms snap together, a glint between them
			plateyank = { parts = 3, fx = { chip = 2 } }, -- a scrap plate tears up out of the street to the feet
			bluepole = { parts = 3, fx = { polar = 1, filing = 1 } }, -- a blue pole glows in the open palm, lines bend in
			polarswap = { parts = 4, fx = { polar = 2 } }, -- a red and a blue orb swap round the hand
			scraprise = { parts = 5, fx = { chip = 2 } }, -- bolts and hubcaps lift off the ground round the hero
			ripclaw = { parts = 4, fx = { filing = 2 } }, -- field-line claws hook out of the hand and pull back
			redpole = { parts = 3, fx = { polar = 1, filing = 1 } }, -- a red pole flares between both thrust palms
			-- Mimic (2026-11-21)
			chromeflex = { parts = 3, fx = { mirrorglint = 1 } }, -- a chrome shine runs down the punching forearm
			melt = { parts = 5, fx = { quickdrop = 2 } }, -- the hero's outline sags and drips as it melts
			copyscan = { parts = 4, fx = { scanpixel = 2 } }, -- scan lines ripple up and down the body
			skinwave = { parts = 4, fx = { quickdrop = 1 } }, -- a wave of the new skin rolls up from the hand
			bladeform = { parts = 4, fx = { mirrorglint = 2 } }, -- the forearms stretch into gleaming points
			mirrorpane = { parts = 3, fx = { mirrorglint = 2 } }, -- a tall mirror pane flashes beside the hero
			echoripple = { parts = 4, fx = { mirrorglint = 1 } }, -- rings ripple out from the open palm
			liquidrise = { parts = 6, fx = { quickdrop = 3 } }, -- quicksilver columns rise off the street round the hero
			-- the original eleven paths' own (the distinctness pass, 2026-11-21)
			stormcoil = { parts = 4, fx = { crackle = 1 } }, -- a lightning coil winds up the casting arm
			ionburst = { parts = 4, fx = { crackle = 1, spark = 2 } }, -- arcs crackle up off the ground round the feet
			staticup = { parts = 5, fx = { spark = 2 } }, -- static stands the body's edges on end, sparks jump off
			thunderhead = { parts = 3, fx = { smoke = 3, crackle = 1 } }, -- a storm cloud swells overhead, lit inside
			icebloom = { parts = 5, fx = { flake = 1 } }, -- an ice flower of crystals opens at the hand
			frostbreath = { parts = 2, fx = { smoke = 3, flake = 1 } }, -- a cone of frost fog breathed ahead
			rimecoat = { parts = 5, fx = { flake = 2 } }, -- frost plates creep up the body and set
			crystalgrip = { parts = 4, fx = { shard = 1 } }, -- a crystal grows out of the gripping hand
			snowswirl = { parts = 4, fx = { flake = 4, smoke = 1 } }, -- snow whirls up round the body in a spiral
			fireflick = { parts = 3, fx = { ember = 1 } }, -- flame licks off the fingertips
			flametongue = { parts = 5, fx = { flame = 1, ember = 1 } }, -- tongues of flame lick up from the feet
			emberwhirl = { parts = 5, fx = { ember = 3 } }, -- embers whirl round the body in a ring
			heatshimmer = { parts = 2, fx = { ember = 1, smoke = 1 } }, -- a heat haze wobbles round the hero
			sunflare = { parts = 4, fx = { flame = 1, ember = 2 } }, -- a ring of solar flame loops up over the hands
			rockfist = { parts = 4, fx = { rock = 1 } }, -- stones clamp round the fist like a rock glove
			dustdevil = { parts = 4, fx = { dust = 4 } }, -- a dust devil spins up round the feet
			boulderrise = { parts = 5, fx = { dust = 2 } }, -- rock chunks tear up out of the street and hang
			faultline = { parts = 5, fx = { dust = 2 } }, -- a crack races out ahead along the ground
			quakestomp = { parts = 6, fx = { dust = 3, rock = 2 } }, -- the stomp splits a star of cracks, chunks jump
			waterarc = { parts = 4, fx = { bubble = 1 } }, -- an arc of water whips over the casting hand
			dropring = { parts = 6, fx = { bubble = 1 } }, -- a ring of droplets hangs round the body, then drops
			foamcurl = { parts = 4, fx = { bubble = 2 } }, -- curls of foam roll round the feet
			raincloud = { parts = 3, fx = { bubble = 2, smoke = 1 } }, -- a small raincloud swells overhead and drips
			surfcrest = { parts = 5, fx = { bubble = 2 } }, -- a crest of wave curls up behind the hero, foam on top
			knuckles = { parts = 3, fx = { dust = 1 } }, -- the fist clenches, an impact ring snaps round the knuckles
			bullrush = { parts = 4, fx = { dust = 2 } }, -- head down: dust bursts off the shoulders and heels
			flexrings = { parts = 4, fx = {} }, -- rings of force tighten round the arms as they flex
			dustkick = { parts = 3, fx = { dust = 3 } }, -- a dust shockwave kicks out from the planted feet
			warcry = { parts = 3, fx = { dust = 2 } }, -- rings of a roar blast out from the head, dust shakes off
			speedlines = { parts = 5, fx = {} }, -- speed lines streak back past the body
			ghoststep = { parts = 3, fx = { wisp = 1 } }, -- see-through afterimages of the hero flicker in a row
			kiflare = { parts = 3, fx = { wisp = 2, flame = 1 } }, -- ki flares up off the body like a flame
			lotus = { parts = 6, fx = { wisp = 1 } }, -- a lotus of light opens under the hero, petal by petal
			rivetfist = { parts = 4, fx = { spark = 1 } }, -- a steel gauntlet clamps over the fist, rivets glow
			sparkgrind = { parts = 2, fx = { spark = 4 } }, -- sparks grind off the dragged metal
			steamvent = { parts = 3, fx = { smoke = 3 } }, -- steam blasts out of two back vents
			plating = { parts = 5, fx = { spark = 1 } }, -- steel plates slam onto the body one by one, clank
			siegeplates = { parts = 6, fx = { smoke = 2, spark = 2 } }, -- big plates lock the legs to the ground
			thirdeye = { parts = 3, fx = { glyph = 1 } }, -- an eye of light opens on the brow
			levitate = { parts = 5, fx = {} }, -- bits of street float up round the hero
			psiripple = { parts = 4, fx = {} }, -- rings ripple out from the head
			mindstorm = { parts = 6, fx = { glyph = 1, rock = 1 } }, -- debris swirls up round the head in rings
			lensflare = { parts = 3, fx = { star = 1 } }, -- a lens flare: a bright star and a row of rings
			prismcast = { parts = 4, fx = { star = 1 } }, -- a glass prism turns at the hand, colours fan out
			sunhalo = { parts = 3, fx = { star = 1, wisp = 1 } }, -- a sun disc rises behind the head
			solarflare = { parts = 4, fx = { glow = 1 } }, -- a white burst with long flare streaks
			bladehalo = { parts = 6, fx = { star = 1 } }, -- a ring of light blades spins up overhead
			drawgleam = { parts = 2, fx = { spark = 1 } }, -- sword-light runs down the arm like a blade being drawn
			arcfan = { parts = 5, fx = { slash = 1 } }, -- crescent slash arcs fan out ahead
			swordring = { parts = 6, fx = { spark = 1 } }, -- swords of light circle the hero, points out
			skycleave = { parts = 3, fx = { slash = 1, glow = 1 } }, -- a sword of light rises straight up, huge
		},
		trailPoints = 3,
		-- a move's whole draw (its flair, its trail and a hit on superTargets robots) must fit in this share of a
		-- second's particle budget and partShare of the pieces budget on every preset; with a super's own path
		-- moment on top, the two together stay under withSuper (tests check)
		share = 0.15,
		partShare = 0.5,
		withSuper = 0.8,
		-- a basic is drawn this much smaller (they fire every half second)
		basicScale = 0.6,
		-- others' moves draw at this share (yours at 1), like CombatFx's impacts
		othersScale = 0.6,
		-- the screen moments' timings (s)
		screen = { bars = 0.9, lines = 0.35, slash = 0.4, vignette = 0.6, pulse = 0.12, roar = 0.18 },
	},
	-- The original eleven paths' signatures (the distinctness pass, 2026-11-21; nate: "A lot of them look very samey."
	-- and "Our effects and abilities and powers and attacks need to be distinct, cinematic, high quality."): drawn by
	-- AbilityFx on every move of the path, on top of its recipe: `cast` with the flourish, `hit` on every hit and
	-- `super` (the path's biggest beat) with a super's flourish. Costs at the high preset, like the kit's rows; the
	-- budget tests count them (FxPlan.moveCost with the set). No other path draws these. PLACEHOLDER ART.
	sig = {
		Volt = { -- Storm: forked arcs and a thunder flash
			name = "forkarc",
			cast = { parts = 3, fx = { crackle = 1 } },
			hit = { parts = 2, fx = {} },
			super = { parts = 8, fx = { crackle = 3, glow = 1 } },
		},
		Frost = { -- crystal growth and frost fog
			name = "rime",
			cast = { parts = 3, fx = { smoke = 1 } },
			hit = { parts = 2, fx = {} },
			super = { parts = 8, fx = { smoke = 4, flake = 4 } },
		},
		Fire = { -- licking flames, embers and heat haze
			name = "blaze",
			cast = { parts = 3, fx = { ember = 1 } },
			hit = { parts = 1, fx = { ember = 1 } },
			super = { parts = 8, fx = { flame = 3, ember = 4 } },
		},
		Earth = { -- rock chunks and ground cracks
			name = "quake",
			cast = { parts = 3, fx = { dust = 1 } },
			hit = { parts = 2, fx = {} },
			super = { parts = 8, fx = { rock = 4, dust = 4 } },
		},
		Tide = { -- water arcs, foam and droplets
			name = "surf",
			cast = { parts = 3, fx = { bubble = 1 } },
			hit = { parts = 2, fx = {} },
			super = { parts = 8, fx = { bubble = 6, smoke = 2 } },
		},
		Titan = { -- Brawler: impact rings and dust shockwaves
			name = "shockring",
			cast = { parts = 2, fx = { dust = 1 } },
			hit = { parts = 1, fx = { dust = 1 } },
			super = { parts = 6, fx = { dust = 8, shock = 1 } },
		},
		Martial = { -- speed lines and afterimages
			name = "rush",
			cast = { parts = 3, fx = {} },
			hit = { parts = 2, fx = {} },
			super = { parts = 8, fx = { wisp = 4 } },
		},
		Juggernaut = { -- heavy steel sparks and metal dents
			name = "forge",
			cast = { parts = 2, fx = { spark = 1 } },
			hit = { parts = 1, fx = { spark = 1 } },
			super = { parts = 8, fx = { spark = 6, smoke = 2 } },
		},
		Mind = { -- psychic ripples and floating debris
			name = "psyche",
			cast = { parts = 3, fx = {} },
			hit = { parts = 2, fx = {} },
			super = { parts = 8, fx = { rock = 3, glyph = 1 } },
		},
		Light = { -- prisms, beams and lens flares
			name = "prism",
			cast = { parts = 3, fx = { star = 1 } },
			hit = { parts = 2, fx = {} },
			super = { parts = 8, fx = { star = 4, glow = 1 } },
		},
		Blade = { -- slash arcs and sword-light
			name = "edge",
			cast = { parts = 2, fx = {} },
			hit = { parts = 2, fx = {} },
			super = { parts = 8, fx = { slash = 4, spark = 3 } },
		},
	},
	moves = {
		-- Volt (shown Storm): the slice keeps its path look; each move adds its own on top, with the signature (sig.Volt)
		-- The original eleven paths' recipes were reworked in the distinctness pass (2026-11-21, notes/Fx Audit.md): no
		-- move of theirs shares its flair and hit, or its flair, shape and trail, with any other power
		ZapBolt = { flair = "stormcoil", hit = "sparks", trail = "zigzag", size = 0.8 },
		ChainLightning = { flair = "lines", hit = "ballspark", trail = "twin" },
		DashStrike = { flair = "burst", hit = "tesla", trail = "ribbon" },
		StaticField = { flair = "ionburst", hit = "cage" },
		ArcFlash = { flair = "orbs", hit = "rays" },
		Overcharge = { flair = "staticup", hit = "bloom" },
		GroundSpark = { flair = "crack", hit = "lichtenberg", trail = "beads" },
		ThunderDrop = { flair = "thunderhead", hit = "crater", screen = "thunder", size = 1.5 },
		-- Frost
		IceShard = { flair = "icebloom", hit = "shards", trail = "sparkle", size = 0.8 },
		FreezeBeam = { flair = "frostbreath", hit = "bloom", trail = "twin" },
		IceSlide = { flair = "dust", hit = "snowpuff" },
		FrostNova = { flair = "crack", hit = "icespikes", size = 1.2 },
		SnowWall = { flair = "pillar", hit = "iceblock" },
		GlacierArmor = { flair = "rimecoat", hit = "shatter" },
		Shatter = { flair = "crystalgrip", hit = "starburst", trail = "spiral", mark = "prism", size = 1.3 },
		BlizzardDome = { flair = "snowswirl", hit = "rune", screen = "whiteout", size = 1.5 },
		RimeBreath = { flair = "vent", hit = "glass" }, -- the held breath (2026-11-23; its stream is Fx.SweepFx)
		-- Fire
		FlareShot = { flair = "fireflick", hit = "bloom", trail = "comet", size = 0.8 },
		FlameJets = { flair = "flametongue", hit = "ring" },
		FireWhip = { flair = "fan", hit = "flamelick", trail = "spiral" },
		EmberRing = { flair = "emberwhirl", hit = "petals" },
		Flashpoint = { flair = "orbs", hit = "cinderburst", trail = "beads", mark = "pow", size = 1.3 },
		HeatHaze = { flair = "heatshimmer", hit = "spiral" },
		PhoenixDive = { flair = "wings", hit = "firering", trail = "ribbon", size = 1.2 },
		Sunfall = { flair = "sunflare", hit = "crater", screen = "heatwave", size = 1.5 },
		SearingGaze = { flair = "gaze", hit = "weld", trail = "lancetrail" }, -- the held beam (2026-11-23; Fx.SweepFx)
		-- Earth
		PebbleBarrage = { flair = "rockfist", hit = "shatter", trail = "beads", size = 0.8 },
		RockRide = { flair = "boulderrise", hit = "ring" },
		StonePillar = { flair = "pillar", hit = "rockjut", cast = "footprint" },
		Quicksand = { flair = "dust", hit = "mudsplat" },
		MudWave = { flair = "faultline", hit = "splash", trail = "wake" },
		VineSnare = { flair = "orbs", hit = "cage" },
		Sandstorm = { flair = "dustdevil", hit = "petals" },
		Overgrowth = { flair = "quakestomp", hit = "groundcrack", screen = "rumble", size = 1.5 },
		-- Tide
		WaterJet = { flair = "waterarc", hit = "splash", trail = "twin", size = 0.8 },
		WaveSurf = { flair = "surfcrest", hit = "foamburst" },
		BubblePrison = { flair = "orbs", hit = "bubble", trail = "spiral" },
		Riptide = { flair = "foamcurl", hit = "whirlpool" },
		Geyser = { flair = "crack", hit = "waterspout", trail = "beads" },
		HealingRain = { flair = "raincloud", hit = "petals" },
		TideMirror = { flair = "dropring", hit = "shards" },
		Tsunami = { flair = "lines", hit = "bloom", trail = "wake", screen = "undertow", size = 1.5 },
		-- Blade
		BladeSlash = { flair = "drawgleam", hit = "sparks", size = 0.8 },
		FlashStep = { flair = "lines", hit = "crossarc", trail = "ribbon" },
		CrescentWave = { flair = "arcfan", hit = "ring", trail = "wake" },
		RisingBlade = { flair = "wings", hit = "bladerain" },
		ThousandCuts = { flair = "spin", hit = "sliceline" },
		ParryStance = { flair = "rune", hit = "shatter" },
		BladeStorm = { flair = "swordring", hit = "spiral" },
		HeavenSplitter = {
			flair = "skycleave",
			hit = "rays",
			trail = "twin",
			screen = "splitscreen",
			size = 1.5,
		},
		-- Marksman (id Gunslinger, the Rogue rework 2026-11-21): conjured rounds of light, rifling and scopes
		TwinPistols = { flair = "conjure", hit = "sparks", trail = "sparkle", size = 0.8 },
		RecoilJump = { flair = "lines", hit = "ring" },
		Ricochet = { flair = "fan", hit = "bank", trail = "zigzag" },
		TrickShot = { flair = "spin", hit = "pierce", trail = "rifling", size = 1.3 },
		BulletTime = { flair = "vent", hit = "scopering", cast = "scopelens", screen = "vignette" },
		GrenadeRoll = { flair = "dust", hit = "flarepop", trail = "smoke" },
		DeadeyeMark = { flair = "rune", hit = "weakspot", trail = "twin", mark = "cross" },
		HighNoon = { flair = "burst", hit = "rays", trail = "comet", screen = "bars", size = 1.5 },
		-- Engineer (id Gadgeteer): hard-light rivets, panels and constructs
		WristBlaster = { flair = "conjure", hit = "rivets", trail = "beads", size = 0.8 },
		Hoverboard = { flair = "vent", hit = "hexpanel" },
		TurretDrop = { flair = "pillar", hit = "weld" },
		GrappleYank = { flair = "lines", hit = "cross", trail = "cable", head = "lance" },
		ShockMines = { flair = "burst", hit = "piston", cast = "piston", size = 1.2 },
		FixItDrone = { flair = "halo", hit = "bloom" },
		HoloDecoy = { flair = "spin", hit = "domehex", cast = "dome", size = 1.2 },
		MechSuit = { flair = "sigil", hit = "starburst", screen = "lines", size = 1.5 },
		-- Trickster (id Shadow): conjured knives and cards, mirrors and stage magic
		KunaiThrow = { flair = "flash", hit = "cross", trail = "ribbon", size = 0.8 },
		ShadowStep = { flair = "mirror", hit = "bloom", trail = "cards" },
		SmokeBomb = { flair = "vanish", hit = "glitter", cast = "vanish", size = 1.2 },
		ShadowClones = { flair = "spin", hit = "shatter" },
		ChainSickle = { flair = "lines", hit = "starburst", trail = "chain" },
		NightMark = { flair = "fan", hit = "cardburst", trail = "beads", head = "card" },
		WallRunStrike = { flair = "sigil", hit = "cage" },
		Eclipse = { flair = "halo", hit = "rays", screen = "pulse", size = 1.5 },
		-- Titan
		PunchCombo = { flair = "knuckles", hit = "starburst", size = 0.8 },
		LiftAndThrow = { flair = "dustkick", hit = "crater" },
		GroundSlam = { flair = "vent", hit = "dustwave", size = 1.2 },
		ShoulderCharge = { flair = "bullrush", hit = "impactring", trail = "wake" },
		Brace = { flair = "flexrings", hit = "cage" },
		Haymaker = { flair = "burst", hit = "powstar", size = 1.4 },
		RallyRoar = { flair = "warcry", hit = "rays" },
		MeteorLeap = { flair = "pillar", hit = "sparks", trail = "comet", screen = "meteorfall", size = 1.5 },
		-- Martial
		KiStrike = { flair = "speedlines", hit = "starburst", size = 0.8 },
		SkyStep = { flair = "wings", hit = "speedstrike" },
		KiBlast = { flair = "orbs", hit = "bloom", trail = "spiral", size = 1.2 },
		HundredFists = { flair = "ghoststep", hit = "sparks" },
		CounterPalm = { flair = "kiflare", hit = "palmprint" },
		DragonRise = { flair = "pillar", hit = "pillar" },
		SpiritFocus = { flair = "lotus", hit = "petals" },
		HeavenfallBeam = { flair = "burst", hit = "kiwave", trail = "twin", screen = "kiburst", size = 1.5 },
		-- Juggernaut
		GauntletSmash = { flair = "rivetfist", hit = "sparks", size = 0.8 },
		Unstoppable = { flair = "lines", hit = "dent", trail = "wake" },
		IronHide = { flair = "plating", hit = "cage" },
		GirderSwing = { flair = "sparkgrind", hit = "girderclang", size = 1.2 },
		ShockwaveStomp = { flair = "dust", hit = "ring", size = 1.2 },
		Bulldoze = { flair = "vent", hit = "steelspray", trail = "smoke" },
		Challenge = { flair = "steamvent", hit = "rays" },
		SiegeMode = { flair = "siegeplates", hit = "pillar", screen = "ironcurtain", size = 1.5 },
		-- Colossus
		GiantSwipe = { flair = "fan", hit = "shatter", size = 0.9 },
		GiantStride = { flair = "dust", hit = "crater" },
		-- Size (the Shapeshifter's, 2026-11-21): Grow swells up out of rings that climb the body (CAST.growth),
		-- Shrink folds in through rings that collapse to a spark (CAST.shrink)
		Grow = { flair = "pillar", hit = "bloom", cast = "growth", size = 1.3 },
		CarToss = { flair = "lines", hit = "sparks" },
		ThunderClap = { flair = "flash", hit = "ring", size = 1.3 },
		BoulderFist = { flair = "orbs", hit = "starburst", trail = "comet", size = 1.4 },
		ShrinkDodge = { flair = "spin", hit = "spiral", cast = "shrink" },
		TitanForm = { flair = "crack", hit = "pillar", screen = "pulse", size = 1.4 },
		-- Beast (2026-11-21): every move its own flair and hit over the path's claw marks and snarl
		FeralClaws = { flair = "flash", hit = "cross", size = 0.9 },
		Pounce = { flair = "dust", hit = "crater", trail = "smoke", size = 1.1 },
		PrimalRoar = { flair = "burst", hit = "ring", size = 1.4 },
		Maul = { flair = "lines", hit = "shatter" },
		WildMend = { flair = "spin", hit = "petals" },
		WildBound = { flair = "crack", hit = "starburst", size = 1.2 },
		SavageFrenzy = { flair = "vent", hit = "sparks" },
		ApexRampage = { flair = "pillar", hit = "rays", screen = "slash", size = 1.5 },
		-- Space (id Pulse, the rework 2026-11-21): each move its own over the path's star shards, rifts and portals
		PushWave = { flair = "fan", hit = "stars", size = 0.8 },
		Pull = { flair = "fold", hit = "crease", trail = "starfield" },
		Float = { flair = "orbit", hit = "portal" },
		GravityWell = { flair = "lines", hit = "wormhole", size = 1.2 },
		Repulse = { flair = "burst", hit = "glass", size = 1.2 },
		Weightless = { flair = "drift", hit = "nebula" },
		Crush = { flair = "flash", hit = "pocket", trail = "sparkle", cast = "pocket", size = 1.2 },
		Singularity = { flair = "spin", hit = "starburst", screen = "invert", size = 1.5 },
		-- Mind
		PsiBolt = { flair = "flash", hit = "rune", trail = "wake", size = 0.8 },
		PsiPlatform = { flair = "rune", hit = "ring" },
		Telekinesis = { flair = "levitate", hit = "debrisorbit" },
		Override = { flair = "thirdeye", hit = "cage", trail = "zigzag", head = "lens" },
		MindShield = { flair = "psiripple", hit = "bubble" },
		PsychicLink = { flair = "lines", hit = "mindwarp" },
		Foresight = { flair = "sigil", hit = "rays" },
		PsychicStorm = { flair = "mindstorm", hit = "psicrush", screen = "psiwarp", size = 1.5 },
		-- Soul (id Spirit, the rework 2026-11-21): each move its own over the path's cores, soul rends and spectres
		GuardianJab = { flair = "palm", hit = "sparks", size = 0.8 },
		SpiritRide = { flair = "exodus", hit = "ring" },
		GuardianRush = { flair = "mirror", hit = "bloom" },
		SoulChains = { flair = "lines", hit = "shackle", trail = "chain" },
		WardTotem = { flair = "burst", hit = "ghostfire", trail = "comet" },
		GuardianShield = { flair = "scythe", hit = "harvest" },
		SpiritSwap = { flair = "orbs", hit = "corebreak", cast = "rip", size = 1.2 },
		AscendedGuardian = { flair = "sigil", hit = "pillar", screen = "vignette", size = 1.5 },
		-- Light
		LightLance = { flair = "lensflare", hit = "starburst", trail = "sparkle", size = 0.8 },
		LightRail = { flair = "lines", hit = "petals" },
		PrismBeam = { flair = "prismcast", hit = "shards", trail = "twin" },
		RadiantHeal = { flair = "orbs", hit = "rainbow" },
		Flash = { flair = "solarflare", hit = "glare" },
		Sanctuary = { flair = "sunhalo", hit = "lightshaft" },
		HaloBlades = { flair = "bladehalo", hit = "cross" },
		Dawnburst = { flair = "wings", hit = "rays", screen = "dawnflare", size = 1.5 },
		-- Nature (2026-11-21): every move its own flair, hit and trail over the path's thorn darts, thorn bursts and
		-- bloom; the casts that need their own flourish swap it (sprout, pollen, bark)
		ThornVolley = { flair = "flash", hit = "thorns", trail = "twin", size = 0.8 },
		PetalGlide = { flair = "blossom", hit = "petals" },
		SproutBrood = { flair = "dust", hit = "crater", cast = "sprout" },
		BrambleLash = { flair = "lines", hit = "cage", trail = "vine" },
		RootEruption = { flair = "crack", hit = "roots", trail = "smoke", size = 1.3 },
		PollenBurst = { flair = "burst", hit = "spores", cast = "pollen", size = 1.3 },
		HeartwoodBloom = { flair = "spin", hit = "bloom", cast = "bark" },
		ElderwoodRising = { flair = "sigil", hit = "starburst", screen = "bars", size = 1.5 },
		-- Time (2026-11-21): every move its own flair, hit and trail over the path's clock hands, clock faces and dial;
		-- the moves that need their own flourish swap it (freeze, rewind, haste, rust)
		SecondHand = { flair = "flash", hit = "clock", trail = "ticks", size = 0.8 },
		SkipAhead = { flair = "hourglass", hit = "ripple", trail = "ghost" },
		DilationDome = { flair = "rune", hit = "gears", size = 1.2 },
		FrozenMoment = { flair = "lines", hit = "stillframe", trail = "spiral", cast = "freeze" },
		Rewind = { flair = "spin", hit = "sand", cast = "rewind" },
		Quickening = { flair = "gears", hit = "ring", cast = "haste" },
		RustOfAges = { flair = "crack", hit = "rust", cast = "rust", size = 1.2 },
		ZeroHour = { flair = "sigil", hit = "starburst", screen = "grey", size = 1.5 },
		-- Dark (2026-11-21): every move its own flair, hit and trail over the path's ink spikes, void cracks and the
		-- eyes in the cloud; the moves that need their own flourish swap it (legion, grasp, dread, siphon)
		GloomSpike = { flair = "flash", hit = "splatter", trail = "inkdrip", size = 0.8 },
		UmbraWalk = { flair = "inkrise", hit = "voidcrack", trail = "smoke" },
		UmbralLegion = { flair = "sigil", hit = "inkpool", cast = "legion" },
		InkGrasp = { flair = "crack", hit = "tendrils", trail = "tendril", cast = "grasp", size = 1.2 },
		DreadPulse = { flair = "gaze", hit = "eyes", cast = "dread", size = 1.2 },
		PitchVeil = { flair = "rune", hit = "gloomdome", size = 1.2 },
		NightSiphon = { flair = "lines", hit = "drain", trail = "spiral", cast = "siphon" },
		Nightfall = { flair = "burst", hit = "handprint", screen = "dusk", size = 1.5 },
		-- Sound (2026-11-21): every move its own flair, hit and trail over the path's rings of air, sound-wave marks and
		-- equalizer bars; the moves that need their own flourish swap it (subwoofer, shriek, tuning fork, sonar, dome)
		SonicClap = { flair = "clap", hit = "eqpop", trail = "notes", size = 0.8 },
		Supersonic = { flair = "machburst", hit = "boomring", trail = "machrings" },
		BassDrop = { flair = "stamp", hit = "subthump", cast = "subwoofer", size = 1.2 },
		ShatterShriek = { flair = "scream", hit = "windowshatter", cast = "shriek", size = 1.1 },
		Resonance = { flair = "fork", hit = "hum", cast = "tuningfork" },
		EchoPulse = { flair = "sonarsweep", hit = "ping", cast = "sonar" },
		SonicShield = { flair = "speakers", hit = "deflect", cast = "speakerdome" },
		Bassquake = { flair = "burst", hit = "bassring", screen = "equalizer", size = 1.5 },
		-- Morph (2026-11-21): every move its own flair, hit and trail over the path's tendril lasher, chomping jaws and
		-- the morph burst; each form's shift has its own flourish (feathers, pelt, horns, limbs)
		TendrilLash = { flair = "flash", hit = "suckers", size = 0.8 },
		WildWings = { flair = "feathers", hit = "updraft" },
		ProwlerShift = { flair = "pelt", hit = "pawprint", trail = "pawtrail" },
		RamhornCharge = { flair = "horns", hit = "hornburst", trail = "hoofdust", size = 1.2 },
		TendrilGrab = { flair = "lines", hit = "snatch", trail = "sinew" },
		TendrilSnare = { flair = "crack", hit = "spikebed", size = 1.2 },
		ManyArms = { flair = "limbs", hit = "fists" },
		ChimeraStampede = { flair = "burst", hit = "trample", screen = "roar", size = 1.5 },
		-- Reality (2026-11-21): every move its own flair, hit and trail over the path's comic panels, halftone pops and
		-- the panel frame; the moves that need their own flourish swap it (duck box, flipped panel, sketched car, the
		-- glitch, the cardboard flap)
		PanelPop = { flair = "inkflick", hit = "kapow", trail = "dotline", size = 0.8 },
		UnrealStep = { flair = "outline", hit = "erase", trail = "pencil" },
		RubberReality = { flair = "toypop", hit = "squeak", cast = "duckbox", size = 1.2 },
		FlipPanel = { flair = "flip", hit = "upsidedown", cast = "gravbox", size = 1.2 },
		SketchDrop = { flair = "sketchpad", hit = "crumple", cast = "sketchcar", size = 1.2 },
		GlitchSlice = {
			flair = "glitch",
			hit = "pixels",
			trail = "glitchtrail",
			cast = "glitchcut",
			size = 1.1,
		},
		WhatIfDouble = { flair = "paperfold", hit = "cardboard", cast = "cutout" },
		PageTear = { flair = "pagecurl", hit = "papertear", screen = "comicpage", size = 1.5 },
		-- Magnetism (2026-11-21): every move its own flair, hit and trail over the path's lodestone slugs, filing marks
		-- and horseshoe glow; the moves that need their own flourish swap it (attract lines, polarity orbs, the scrap
		-- ring, the rip field, the push)
		LodestoneShot = { flair = "polarsnap", hit = "filingburst", trail = "filingstream", size = 0.8 },
		ScrapSurf = { flair = "plateyank", hit = "scrapkick" },
		Attract = { flair = "bluepole", hit = "magclamp", cast = "attractlines" },
		PolarityFlip = { flair = "polarswap", hit = "polarclash", trail = "polarline", cast = "polarity" },
		ScrapOrbit = { flair = "scraprise", hit = "grind", cast = "scrapring" },
		PlateRipper = { flair = "ripclaw", hit = "platepeel", cast = "ripfield", size = 1.1 },
		RepelWave = { flair = "redpole", hit = "repelblast", cast = "repelpush", size = 1.2 },
		IronMaelstrom = { flair = "burst", hit = "scrapcrush", screen = "fieldlines", size = 1.5 },
		-- Mimic (2026-11-21): every move its own flair, hit and trail over the path's stretching fist, quicksilver
		-- splash and copy-scan line; the moves that need their own flourish swap it (the guise's scan grid, the palm
		-- slap, the blades forming, the mirror pane, the struck-mirror palm)
		QuicksilverJab = { flair = "chromeflex", hit = "dropsplash", trail = "stretch", size = 0.8 },
		LiquidSlide = { flair = "melt", hit = "puddleup", trail = "slick" },
		RobotGuise = { flair = "copyscan", hit = "visorblink", cast = "guisescan" },
		MaterialSkin = { flair = "skinwave", hit = "slapprint", cast = "palmslap", size = 1.1 },
		BladeArms = { flair = "bladeform", hit = "slicegleam", cast = "armblades", size = 1.2 },
		MirrorDouble = { flair = "mirrorpane", hit = "glassburst", cast = "mirrorrise", size = 1.1 },
		EchoShot = { flair = "echoripple", hit = "rebound", trail = "echotrail", cast = "mirrorpalm" },
		GrandMimicry = { flair = "liquidrise", hit = "chromewave", screen = "scanscreen", size = 1.5 },
		-- Energy (2026-11-21): every move its own flair, hit and trail over the path's plasma orbs, shock rings and
		-- hexagon cells; the moves that need their own flourish swap it (the sink's glow, the primed hand, the lance,
		-- the hex weave, the burn)
		KineticBolt = { flair = "plasmaflick", hit = "plasmapop", trail = "plasmastream", size = 0.8 },
		PulseBound = { flair = "coilrings", hit = "boundring" },
		KineticSink = { flair = "drinkglow", hit = "sinkblast", cast = "absorbfield", size = 1.2 },
		PrimedPitch = {
			flair = "chargehand",
			hit = "primeblast",
			cast = "primeglow",
			size = 1.2,
		},
		EnergyLance = { flair = "lancedraw", hit = "lancepierce", trail = "lancetrail", cast = "lancecharge" },
		HexBarrier = { flair = "hexflash", hit = "hexcrack", cast = "hexweave" },
		BurnBright = { flair = "flareup", hit = "brightpop", cast = "brightburn" },
		GoNova = { flair = "novacore", hit = "novaring", screen = "novaflash", size = 1.5 },
		-- Gale (2026-11-23): every move its own flair, hit and trail over the path's air darts, puff rings and wind
		-- curls; the cyclone, the pressure wall and the vacuum swap the path's gathering flourish for their own
		GustDart = { flair = "palmgust", hit = "gustpuff", trail = "gustline", size = 0.8 },
		JetStream = { flair = "jetkick", hit = "jetwash" },
		CalmEye = { flair = "eyespin", hit = "eyewall", cast = "eyeform", size = 1.2 },
		Updraft = { flair = "liftpalms", hit = "thermalpop", size = 1.1 },
		PressureFront = {
			flair = "pushpalms",
			hit = "frontslam",
			trail = "frontwake",
			cast = "pressurebuild",
			size = 1.2,
		},
		LowPressure = { flair = "drawin", hit = "vacuumpop", cast = "vacuumdraw", size = 1.2 },
		FairWind = { flair = "backwind", hit = "tailgust" },
		HowlingFunnel = { flair = "funnelcall", hit = "funnelhit", screen = "skyhowl", size = 1.5 },
	},
}
