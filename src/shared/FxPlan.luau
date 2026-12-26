--!strict
-- FxPlan: the effects library's rules (overhaul plan step 3), kept pure so Lune tests them. FxLib (client)
-- draws what these say.
-- * elementOf: a power set's element (electric, ice, fire...), which picks the particles it adds.
-- * plan: the particle kinds and counts for one moment (an impact, a trail point or a burst), scaled by the
--   device preset and the style (Comic draws fewer, chunkier ones; Anime the full count).
-- * the budget: particles a second this device may emit; a burst over it is trimmed, never queued.
-- * shockRadius: shockwave rings come in a few sizes so each size keeps its own emitter.
-- * textureOf: the uploaded sheet when nate has put its id in Config, else Roblox's built-in image.
-- * Every power path's own look (overhaul plan step 6): the names a Config.Fx.paths row may use (CombatFx
--   draws each), the cost of a moment and of a whole super, piece counts per preset and the charge motes' orbit.

local FxPlan = {}

export type Budget = { perSecond: number, tokens: number, at: number }
export type Emit = { kind: string, count: number }

function FxPlan.elementOf(L: any, set: string?): string
	local look = FxPlan.weaponLook(set)
	if look then
		return L.weaponElement and L.weaponElement[look] or L.setElement.Weapon or "energy"
	end
	return L.setElement[set or "Volt"] or "energy"
end

-- Weapon moves' looks (Config.Fx.weaponLooks): the effects set a weapon draws with is "Weapon:<look>"
local WEAPON_PREFIX = "Weapon:"
function FxPlan.weaponLook(set: string?): string?
	if set and string.sub(set, 1, #WEAPON_PREFIX) == WEAPON_PREFIX then
		return string.sub(set, #WEAPON_PREFIX + 1)
	end
	return nil
end

-- the effects set for a weapon move: its own look, else its family's (family: Config.Weapons family id)
function FxPlan.weaponSet(F: any, weaponId: number?, family: string?): string
	local W = F.weaponLooks
	local look = W and ((weaponId and W.weapon[weaponId]) or (family and W.family[family]))
	return if look and W.looks[look] then WEAPON_PREFIX .. look else "Weapon"
end

-- a weapon look as a full path row (every field CombatFx reads; nothing draws on casts, fields or supers)
local weaponRows: { [string]: any } = {}
local function weaponRow(F: any, look: string): any?
	local src = F.weaponLooks and F.weaponLooks.looks[look]
	if not src then
		return nil
	end
	local row = weaponRows[look]
	if not row then
		row = {
			piece = src.piece,
			accent = src.accent or { 255, 255, 255 },
			head = src.head or "none",
			mark = src.mark or "none",
			cast = "none",
			dash = src.dash or "none",
			field = { piece = "none", motion = "rise" },
			charge = { piece = src.piece, n = 4, radius = 2.4, spin = 6 },
			super = { look = "none", tint = src.color },
		}
		weaponRows[look] = row
	end
	return row
end
FxPlan.weaponRow = weaponRow

-- Weapon move signatures (the arsenal 4, 2026-11-21; Config.Fx.weaponSigs, drawn by Fx.WeaponSigFx): the names a
-- weapon row's `sig` may use (WeaponSigFx has one drawing each; tests check both sides) and what one costs on a preset
FxPlan.SIGS = {
	"tines",
	"drill",
	"recall",
	"geyser",
	"fork",
	"orbBolt",
	"seekers",
	"orbit",
	"ward",
	"nova",
	"card",
	"fan",
	"sticky",
	"wall",
	"storm",
	"rend",
	"cleave",
	"crash",
	"crescent",
	"skyrend",
}

-- The 36 original weapons' sigs (the effects-distinctness pass, 2026-11-21) each name one of these drawings
-- (`draw`; Fx.WeaponSigFx has a RECIPE for each, tests check both sides), tuned by the row's knobs
FxPlan.RECIPES = {
	"arrow",
	"aura",
	"barrage",
	"blast",
	"bonk",
	"bulwark",
	"charge",
	"chop",
	"comeback",
	"comet",
	"crater",
	"curve",
	"cutstorm",
	"cyclone",
	"dent",
	"dome",
	"fanout",
	"fence",
	"fissure",
	"flashstep",
	"gale",
	"ghosts",
	"glint",
	"guard",
	"guillotine",
	"lash",
	"links",
	"meteor",
	"muzzle",
	"needle",
	"net",
	"orbiters",
	"pellets",
	"pierce",
	"pillar",
	"pins",
	"piston",
	"pop",
	"quake",
	"quarrel",
	"rain",
	"rake",
	"ram",
	"rampart",
	"ray",
	"reap",
	"ripple",
	"scope",
	"serpent",
	"shatter",
	"sigil",
	"slash",
	"smokebomb",
	"spinner",
	"spinring",
	"split",
	"streak",
	"sweep",
	"thincut",
	"twister",
	"vacuum",
	"vault",
	"wave",
	"web",
	"windmill",
	"xcut",
	"zap",
}
-- what a weapon sig row draws: its recipe, else (the arsenal 4) its own name
function FxPlan.sigDraw(F: any, name: string): string?
	local row = F.weaponSigs and F.weaponSigs[name]
	if not row then
		return nil
	end
	return row.draw or name
end

-- a signature's cost on a preset: particles and pieces for the cast, plus `targets` hits' own particles
function FxPlan.sigCost(F: any, name: string, preset: string, targets: number?): (number, number)
	local row = F.weaponSigs and F.weaponSigs[name]
	if not row then
		return 0, 0
	end
	local L = F.lib
	local share = L.scale[preset] or L.scale.medium
	local particles = 0
	for _, n in row.fx do
		particles += FxPlan.count(n, share)
	end
	for _, n in row.hit or {} do
		particles += FxPlan.count(n, share) * (targets or 0)
	end
	return particles, if row.parts > 0 then FxPlan.pieces(L, preset, row.parts) else 0
end

-- the kinds and counts for an element's moment ("impact", "trail" or "burst"), scaled by the preset share
-- and a size factor (a crit or a super draws more). Kinds are sorted so the plan is the same every time.
function FxPlan.plan(L: any, element: string, moment: string, share: number, scale: number?): { Emit }
	local e = L.elements[element] or L.elements.energy
	local own = e[moment] or {}
	-- the grit layer (Config.Fx.lib.grit): dust, chips and soot on top of the element's own, the higher count wins
	local list: { [string]: number } = table.clone(own)
	for kind, n in (L.grit and L.grit[moment]) or {} do
		list[kind] = math.max(list[kind] or 0, n)
	end
	local out: { Emit } = {}
	local kinds = {}
	for kind in list do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	for _, kind in kinds do
		local base = list[kind]
		-- one-off kinds (a single glow, ring or core) always show; the rest scale
		local n = if base <= 1 then base else math.max(1, math.floor(base * share * (scale or 1) + 0.5))
		table.insert(out, { kind = kind, count = n })
	end
	return out
end

-- (polish pass 6, perf) plan, kept: the same list for the same element, moment, share and scale (a plan is pure data
-- from Config), so a hit no longer builds, sorts and fills new tables. Frozen, read only. At most MEMO_MAX lists are
-- kept (any scale may come in); past that the memo starts over.
local MEMO_MAX = 512
FxPlan.MEMO_MAX = MEMO_MAX
local memo: { [any]: any } = {}
local memoCount = 0
function FxPlan.planKept(L: any, element: string, moment: string, share: number, scale: number?): { Emit }
	local s = scale or 1
	local byL = memo[L]
	if not byL then
		byL = {}
		memo[L] = byL
	end
	local byElement = byL[element]
	if not byElement then
		byElement = {}
		byL[element] = byElement
	end
	local byKey = byElement[moment]
	if not byKey then
		byKey = {}
		byElement[moment] = byKey
	end
	local byShare = byKey[share]
	if not byShare then
		byShare = {}
		byKey[share] = byShare
	end
	local list = byShare[s]
	if not list then
		if memoCount >= MEMO_MAX then
			table.clear(memo)
			memoCount = 0
			return FxPlan.planKept(L, element, moment, share, scale)
		end
		local fresh = FxPlan.plan(L, element, moment, share, s)
		for _, e in fresh do
			table.freeze(e)
		end
		list = table.freeze(fresh)
		byShare[s] = list
		memoCount += 1
	end
	return list
end

-- trailPoints, kept the same way (by length step count: at most L.trailMax lists)
local trailMemo: { [any]: { [number]: { number } } } = {}
function FxPlan.trailKept(L: any, length: number): { number }
	local n = math.clamp(math.floor(length / L.trailStep), 1, L.trailMax)
	local byL = trailMemo[L]
	if not byL then
		byL = {}
		trailMemo[L] = byL
	end
	local list = byL[n]
	if not list then
		list = table.freeze(FxPlan.trailPoints(L, length))
		byL[n] = list
	end
	return list
end

-- One moment of a group of one-off effects in Config.Fx.lib (`group` "wreck": "spark" or "pop"; "throw": "grab",
-- "land_<weight>", "back" or "smash"), the same count rule as plan (one-off kinds always show, the rest scale)
function FxPlan.momentPlan(L: any, group: string, moment: string, share: number): { Emit }
	local list = (L[group] and L[group][moment]) or {}
	local out: { Emit } = {}
	local kinds = {}
	for kind in list do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	for _, kind in kinds do
		local base = list[kind]
		table.insert(
			out,
			{ kind = kind, count = if base <= 1 then base else math.max(1, math.floor(base * share + 0.5)) }
		)
	end
	return out
end

-- A downed robot's wreck moment (Config.Fx.lib.wreck: "spark" or "pop")
function FxPlan.wreckPlan(L: any, moment: string, share: number): { Emit }
	return FxPlan.momentPlan(L, "wreck", moment, share)
end

-- A throw's moment (Config.Fx.lib.throw); a landing is named by its weight ("light", "medium", "heavy"), an
-- unknown weight lands light
function FxPlan.throwPlan(L: any, moment: string, share: number, weight: string?): { Emit }
	if moment == "land" then
		local key = "land_" .. (if weight == "huge" then "heavy" else weight or "light") -- (a bus, 2026-12-25)
		moment = if L.throw and L.throw[key] then key else "land_light"
	end
	return FxPlan.momentPlan(L, "throw", moment, share)
end

function FxPlan.newBudget(perSecond: number, now: number): Budget
	return { perSecond = perSecond, tokens = perSecond, at = now }
end

-- take up to n particles from the budget; returns how many may be drawn
function FxPlan.take(b: Budget, n: number, now: number): number
	local dt = math.max(0, now - b.at)
	b.at = now
	b.tokens = math.min(b.perSecond, b.tokens + dt * b.perSecond)
	local got = math.min(n, math.floor(b.tokens))
	b.tokens -= got
	return math.max(0, got)
end

function FxPlan.shockRadius(L: any, radius: number): number
	local best, gap = L.shockRadii[1], math.huge
	for _, r in L.shockRadii do
		local d = math.abs(r - radius)
		if d < gap then
			best, gap = r, d
		end
	end
	return best
end

-- the points along a path where a trail emits (at most trailMax, spread evenly, ends excluded)
function FxPlan.trailPoints(L: any, length: number): { number }
	local n = math.clamp(math.floor(length / L.trailStep), 1, L.trailMax)
	local out = {}
	for i = 1, n do
		table.insert(out, i / (n + 1))
	end
	return out
end

-- the texture a kind draws with: the uploaded sheet (and its flipbook grid) or the built-in image
function FxPlan.textureOf(L: any, kind: string): (string, number?)
	local k = L.kinds[kind]
	local t = k and L.textures[k.tex]
	if not t then
		return "", nil
	end
	if t.id and t.id > 0 then
		return "rbxassetid://" .. tostring(t.id), t.flip
	end
	return t.builtin, nil
end

-- kinds that flash bright (skipped with Reduce flashing on)
FxPlan.FLASHY = { glow = true, core = true, crackle = true }

---------------------------------------------------------------------------
-- Every path's own look (overhaul plan step 6; Config.Fx.paths, drawn by CombatFx's path section)
---------------------------------------------------------------------------

-- the names a path row may use; CombatFx has one drawing for each (tests check both sides)
FxPlan.HEADS = {
	"none",
	"spike",
	"fireball",
	"rock",
	"glob",
	"tracer",
	"plasma",
	"kunai",
	"kiorb",
	"boulder",
	"lens",
	"psiring",
	"wisp",
	"lance",
	"thorn", -- Nature (2026-11-21): a spinning thorn dart with a leaf fletch
	"clockhand", -- Time (2026-11-21): a brass clock hand spinning end over end, ticks trailing
	"starshard", -- Space (the rework, 2026-11-21): a splinter of night sky with stars inside
	"spiritcore", -- Soul (the rework, 2026-11-21): a glowing spark core with a ghost-flame tail
	-- the Rogue rework (2026-11-21): every shot is conjured light, never a bullet
	"lightround", -- Marksman: a sleek round of light with hard-light rings round it
	"rivet", -- Engineer: a glowing hex rivet that spins end over end
	"knife", -- Trickster: a conjured throwing knife of violet light
	"card", -- Trickster (Wild Card): a glowing playing card spinning flat
	"inkskim", -- Dark (2026-11-21): a blot of ink skims low along the ground, a spike bursts up where it lands
	"soundring", -- Sound (2026-11-21): a ring of air flies flat-on down the aim, two smaller ripples behind it
	"lasher", -- Morph (2026-11-21): a living tendril with suckers whips out from the hand to the target
	"panelshot", -- Reality (2026-11-21): a little comic panel spins end over end, halftone dots behind it
	"lodestone", -- Magnetism (2026-11-21): a spun slug of iron filings, half red and half blue, a spiral behind it
	"plasmaorb", -- Energy (2026-11-21): a wobbling orb of magenta plasma round a white-hot core, a kinetic ripple behind
	"stretchfist", -- Mimic (2026-11-21): a quicksilver fist on a stretching liquid-metal arm shoots out and snaps back
	"airdart", -- Gale (2026-11-23): a spinning dart of packed air, a corkscrew of streaks round it
}
FxPlan.MARKS = {
	"none",
	"crystals",
	"puff",
	"rubble",
	"crown",
	"cross",
	"ricochet",
	"hexes",
	"ink",
	"pow",
	"kiring",
	"clang",
	"quake",
	"warp",
	"sigil",
	"soulflare",
	"prism",
	"claw",
	"thornburst", -- Nature (2026-11-21): thorns jab out of the hit, petals scatter
	"clockface", -- Time (2026-11-21): a clock face stamps on the hit, its hands spin backwards
	"rift", -- Space (the rework, 2026-11-21): space cracks like glass on the hit, stars behind the cracks
	"soulrend", -- Soul (the rework, 2026-11-21): a ghostly core is torn half out of the hit and snaps back
	"scope", -- Marksman (the Rogue rework, 2026-11-21): a crosshair ring closes on the hit, a bright hole
	"panel", -- Engineer: hard-light hex panels crack off the hit and fade
	"mirrorshard", -- Trickster: mirror shards and a puff of glitter
	"inkspike", -- Dark (2026-11-21): a shadow spike juts out of the ground under the hit, void cracks round it
	"soundwave", -- Sound (2026-11-21): rings of sound burst out of the hit and equalizer bars jump round it
	"chomp", -- Morph (2026-11-21): a pair of cartoon jaws snaps shut on the hit, teeth and a puff
	"halftone", -- Reality (2026-11-21): a yellow comic starburst pops on the hit in a spray of halftone dots
	"kineticring", -- Energy (2026-11-21): a flat kinetic shock ring snaps out of the hit, a hexagon flash at its heart
	"filings", -- Magnetism (2026-11-21): filings burst and snap into curved field lines between a red and a blue dot
	"mercurysplash", -- Mimic (2026-11-21): a crown of liquid metal splashes up off the hit and beads roll off it
	"gustburst", -- Gale (2026-11-23): a puff ring of air bursts on the hit, swirl lines curling off it
}
FxPlan.CASTS = {
	"none",
	"frostring",
	"flare",
	"stomp",
	"swirl",
	"glint",
	"muzzle",
	"reticle",
	"smoke",
	"crack",
	"aura",
	"steam",
	"footprint",
	"rings",
	"eye",
	"guardian",
	"halo",
	"snarl",
	"shrink",
	"growth",
	-- Nature (2026-11-21): a flower opens at the feet (the path's), seedlings pop up round the feet (Sprout
	-- Brood), a golden pollen puff (Pollen Burst), bark plates close round the body (Heartwood Bloom)
	"bloom",
	"sprout",
	"pollen",
	"bark",
	-- Time (2026-11-21): a dial opens behind the hero (the path's), a still frame snaps round the hand (Frozen Moment),
	-- sand runs back up into the hero (Rewind), gears spin up round the legs (Quickening), rust flakes off the hand
	-- (Rust of Ages)
	"dial",
	"freeze",
	"rewind",
	"haste",
	"rust",
	-- Space (the rework, 2026-11-21): a portal ring opens at the hand (the path's), a little star sphere cups in the
	-- hand (Pocket Dimension); Soul: a see-through copy steps out of the hero's back (the path's), a ghost hand
	-- reaches out and closes on a core (Core Rip)
	"portal",
	"pocket",
	"spectre",
	"rip",
	-- the Rogue rework (2026-11-21): the paths' conjures (a rifle of light snaps together at the hands; a wireframe
	-- blueprint builds at the hand; a flourish of cards and knives out of nowhere) and the moves' own (a scope lens,
	-- the piston arm, the dome, the vanish's glitter curtain)
	"lightrifle",
	"blueprint",
	"flourish",
	"scopelens",
	"piston",
	"dome",
	"vanish",
	-- Dark (2026-11-21): a cloud of dark swells behind the hero and two eyes open in it (the path's), ink hands climb
	-- out of a pool at the feet (Umbral Legion), tendrils curl off the hand (Ink Grasp), a ring of eyes opens round
	-- the hero (Dread Pulse), a void crack splits open in the palm (Night Siphon)
	"umbra",
	"legion",
	"grasp",
	"dread",
	"siphon",
	-- Sound (2026-11-21): equalizer bars pump up behind the hero (the path's), a subwoofer cone thumps under the feet
	-- (Bass Drop), a scream's mouth of rings (Shatter Shriek), a tuning fork rings in the hand (Resonance), a sonar
	-- sweep round the hero (Echo Pulse), a dome of ringing speaker grille (Sonic Shield)
	"eqbars",
	"subwoofer",
	"shriek",
	"tuningfork",
	"sonar",
	"speakerdome",
	-- Morph (2026-11-21): the cartoon morph burst, puffs and a spiral twist round the body and a pop
	"shift",
	-- Reality (2026-11-21): a comic panel's ink frame snaps round the hero (the path's), a toy box pops a rubber duck
	-- out (Rubber Reality), a little panel flips upside down in the hands (Flip Panel), pencil lines sketch a car in
	-- the air (Sketch Drop), colour-shifted slabs tear off the chopping arm (Glitch Slice), a cardboard flap stands up
	-- beside the hero (What-If Double)
	"pagepanel",
	"duckbox",
	"gravbox",
	"sketchcar",
	"glitchcut",
	"cutout",
	-- Magnetism (2026-11-21): a horseshoe of red and blue glows between the hands (the path's), blue field lines bend
	-- into the open palm (Attract), a red and a blue orb swap round the hand (Polarity Flip), a ring of scrap lifts and
	-- starts to turn (Scrap Orbit), a churning red and blue field opens at the aim (Plate Ripper), a red shove ring
	-- pushes out of both palms (Repel Wave)
	"poles",
	"attractlines",
	"polarity",
	"scrapring",
	-- Energy (2026-11-21): a white-hot core gathers between the hands, plasma spiralling into it (the path's); the
	-- body's outline glows and plasma streams into the chest (Kinetic Sink); the hand charges a ball of plasma that
	-- sparks (Primed Pitch); a spear of white light is drawn out of the air between both hands (Energy Lance); hexagon
	-- cells weave together into a panel ahead (Hex Barrier); a flare of magenta flame rolls up the body (Burn Bright)
	"plasmacore",
	"absorbfield",
	"primeglow",
	"lancecharge",
	"hexweave",
	"brightburn",
	"ripfield",
	"repelpush",
	-- Mimic (2026-11-21): a copy-scan line sweeps up the hero in the accent cyan (the path's), a scan grid copies the
	-- robot and the visor lights (Robot Guise), the palm slaps and a print of it spreads (Material Skin), the
	-- forearms run out into two blades (Blade Arms), a pane of liquid mirror rises up (Mirror Double), the palm
	-- ripples like a struck mirror (Echo Shot)
	"scanline",
	"guisescan",
	"palmslap",
	"armblades",
	"mirrorrise",
	"mirrorpalm",
	-- Gale (2026-11-23): air spirals into both palms (the path's); a ring of wind closes round the hero (Calm Eye); the
	-- air in front packs into a rippling pane (Pressure Front); streaks are torn out of the air ahead (Low Pressure)
	"windgather",
	"eyeform",
	"pressurebuild",
	"vacuumdraw",
}
-- fold (Space, the rework 2026-11-21): the hero folds away into a slit of night sky and unfolds at the end
-- swap (Trickster, the Rogue rework 2026-11-21): a puff of cards where the hero was, a pop where it lands
-- sonicboom (Sound, 2026-11-21): a vapour cone and a boom ring where the hero broke the sound barrier
-- stampede (Morph's Ramhorn Charge, 2026-11-21): hoof dust stamped along the charge, a puff at every stride
-- sketch (Reality, 2026-11-21): a pencil sketch of the hero is rubbed out, a dashed pencil line runs along the way
-- fieldline (Magnetism, 2026-11-21): red and blue field lines arc over where the hero went
-- pour (Mimic, 2026-11-21): the hero melts into a quicksilver puddle that flows along the way and splashes up at the end
-- pulsewake (Energy, 2026-11-21): flat kinetic shock rings left along the way, each one a beat after the last
FxPlan.DASHES = {
	"none",
	"afterimage",
	"plow",
	"trail",
	"smoke",
	"fold",
	"swap",
	"sonicboom",
	"stampede",
	"sketch",
	"fieldline",
	"pour",
	"pulsewake",
	"windwake", -- Gale (2026-11-23): long streaks of wind stretch along the way and curl off at the end
}
FxPlan.MOTIONS = { "fall", "rise", "swirl", "orbit", "pop" }
FxPlan.PIECES = {
	"none",
	"ball",
	"spike",
	"shard",
	"rock",
	"drop",
	"ember",
	"kunai",
	"plate",
	"tri",
	"ring",
	"hexcell", -- Energy (2026-11-21): a glowing hexagon cell of hard energy with a white-hot rim
	"flame",
	"flake",
	"thorn", -- Nature (2026-11-21): a hooked green thorn
	"petal", -- Nature: a blossom petal
	"cog", -- Time (2026-11-21): a brass gear wheel with teeth
	"star", -- Space (the rework, 2026-11-21): a four-point star of light
	"soulcore", -- Soul (the rework, 2026-11-21): a spark core in a ghost-flame shell
	"panel", -- Engineer (the Rogue rework, 2026-11-21): a hard-light hex panel with a bright rim
	"card", -- Trickster (the Rogue rework, 2026-11-21): a glowing playing card
	"inkblot", -- Dark (2026-11-21): a glossy black blot of ink with a violet sheen
	"note", -- Sound (2026-11-21): a cartoon musical note (head, stem and flag)
	"curl", -- Morph (2026-11-21): a curled living tendril tip with a pink sucker
	"comicpanel", -- Reality (2026-11-21): a little white comic panel with a black ink border
	"scrap", -- Magnetism (2026-11-21): a bent plate of scrap metal with a rivet
	"droplet", -- Mimic (2026-11-21): a bead of quicksilver with a bright highlight
	"gustcurl", -- Gale (2026-11-23): a pale curl of wind, a hooked ribbon with a bright edge
}
FxPlan.SUPERS = {
	"none",
	"icecrown",
	"sunfall",
	"overgrowth",
	"tsunami",
	"splitter",
	"highnoon",
	"mechdrop",
	"eclipse",
	"meteor",
	"heavenfall",
	"siege",
	"titanrise",
	"singularity",
	"psistorm",
	"supernova", -- Energy Go Nova (2026-11-21): the hero goes white-hot and rings of energy flatten the block outward
	"ascend",
	"dawn",
	"rampage",
	"elderwood", -- Nature Elderwood Rising (2026-11-21): a colossal tree erupts out of the street
	"zerohour", -- Time Zero Hour (2026-11-21): time stops in grey under a great clock in the sky
	"blackrift", -- Space Black Rift (the rework, 2026-11-21): a jagged tear in space rips up the block
	"bassquake", -- Sound Bassquake (2026-11-21): a giant speaker stack slams down and rings of bass roll out
	"colossus", -- Soul Soul Colossus (the rework, 2026-11-21): a giant spirit of torn-out cores slams down
	"railbreaker", -- Marksman Railbreaker (the Rogue rework, 2026-11-21): a giant hard-light railgun tears a trench
	"lightforge", -- Engineer Lightforge Mech: hard-light panels fly in and lock into a walking mech
	"mirrorhall", -- Trickster Hall of Mirrors: a ring of mirrors, a copy out of each, all strike, all shatter
	"nightfall", -- Dark Nightfall (2026-11-21): the block goes black, a giant shadow hand crushes it
	"chimera", -- Morph Chimera Stampede (2026-11-21): a giant creature of every form tramples the block, rears, slams
	"pagetear", -- Reality Page Tear (2026-11-21): the page rips open over the block, then folds it down like paper
	"maelstrom", -- Magnetism Iron Maelstrom (2026-11-21): a vortex of field lines crushes cars and robots into a ball
	"grandmimic", -- Mimic Grand Mimicry (2026-11-21): a giant quicksilver copy of a robot rises, attacks, melts in a splash
	"galefunnel", -- Gale Howling Funnel (2026-11-23): a tornado spins down and howls down the street, debris whirling in it
}

-- a path's look row, or nil (weapon moves and unknown sets keep the shapes alone)
function FxPlan.pathOf(F: any, set: string?): any?
	local look = FxPlan.weaponLook(set)
	if look then
		return weaponRow(F, look)
	end
	return set and F.paths[set] or nil
end

-- how many particles one moment draws (the sum of its plan)
function FxPlan.cost(L: any, element: string, moment: string, share: number, scale: number?): number
	local n = 0
	for _, e in FxPlan.plan(L, element, moment, share, scale) do
		n += e.count
	end
	return n
end

-- a super's whole moment: its burst (big), its own particles and a crit on superTargets robots
function FxPlan.superCost(L: any, element: string, share: number): number
	return FxPlan.cost(L, element, "burst", share, 1.6)
		+ FxPlan.cost(L, element, "super", share, 1)
		+ L.superTargets * FxPlan.cost(L, element, "impact", share, 1.5)
end

-- how many part-built pieces an accent draws on this preset (a share of n, at least one)
function FxPlan.pieces(L: any, preset: string, n: number, scale: number?): number
	local share = L.scale[preset] or L.scale.medium
	return math.max(1, math.floor(n * share * (scale or 1) + 0.5))
end

---------------------------------------------------------------------------
-- Every ability's own look (nate's playtest 2026-11-19: "Need more unique effects"; Config.FxMoves, drawn by
-- the client's Fx/AbilityFx on top of the path's look). Tests: tests/fx_unique_test.luau.
---------------------------------------------------------------------------

-- the names a recipe may use; AbilityFx has one drawing for each (tests check both sides)
-- vine (Nature, 2026-11-21): a thorny vine twists along behind
FxPlan.TRAILS = {
	"none",
	"ribbon",
	"spiral",
	"beads",
	"zigzag",
	"twin",
	"comet",
	"wake",
	"sparkle",
	"smoke",
	"vine",
	"ticks",
	"ghost",
	"starfield", -- Space (the rework, 2026-11-21)
	"chain", -- Soul (the rework, 2026-11-21)
	"rifling", -- Marksman (the Rogue rework, 2026-11-21): rings of light spin down the shot like rifling
	"plasmastream", -- Energy (2026-11-21): magenta plasma drips off the shot's path and fades upward
	"lancetrail", -- Energy: a white-hot streak with a magenta sheath burns along the lance's line
	"cable", -- Engineer: a cable of hard-light segments that blinks out from the hand
	"cards", -- Trickster: playing cards flutter along the path and flip away
	"inkdrip", -- Dark (2026-11-21): ink drips fall off the flight and splat
	"tendril", -- Dark: a black tendril writhes along behind and snaps back
	"notes", -- Sound (2026-11-21): musical notes tumble off the flight and float up
	"machrings", -- Sound: vapour rings stand along the dash and blow out
	-- Morph (2026-11-21): paw prints along the pounce, hoof dust down the charge, a living tendril stretched to the
	-- target that reels back in
	"pawtrail",
	"hoofdust",
	"sinew",
	"dotline", -- Reality (2026-11-21): a line of halftone print dots pops along the flight
	"pencil", -- Reality: a dashed pencil line is drawn along the way and rubbed out
	"glitchtrail", -- Reality: slabs of shifted colour jitter along the line and blink out
	"filingstream", -- Magnetism (2026-11-21): iron filings stream along the flight in a spiral
	"polarline", -- Magnetism: a red-to-blue field line strings out behind and snaps
	"stretch", -- Mimic (2026-11-21): a stretched quicksilver arm, beads along it, that springs back
	"slick", -- Mimic: a slick silver streak on the street that shines and dries
	"echotrail", -- Mimic: rings of mirror ripple spread along the shot like a struck mirror
	"gustline", -- Gale (2026-11-23): a corkscrew of air spins off the dart's line
	"frontwake", -- Gale: dust rolls up behind the pressure wall as it goes
}
FxPlan.HITS = {
	"none",
	"ring",
	"crater",
	"sparks",
	"shards",
	"splash",
	"pillar",
	"starburst",
	"petals",
	"spiral",
	"cross",
	"bloom",
	"shatter",
	"bubble",
	"rays",
	"cage",
	"rune",
	-- Nature (2026-11-21): thorns jab up round the hit, roots arch out of the ground, a puff of spores
	"thorns",
	"roots",
	"spores",
	-- Time (2026-11-21): a clock face, a ripple in the air, gears that spin out, a still frame, a sand burst, rust
	"clock",
	"ripple",
	"gears",
	"stillframe",
	"sand",
	"rust",
	-- Space (the rework, 2026-11-21): stars, a crease, a portal, a wormhole, glass, a nebula, a pocket
	"stars",
	"crease",
	"portal",
	"wormhole",
	"glass",
	"nebula",
	"pocket",
	-- Soul (the rework, 2026-11-21): a shackle, ghost fire, a harvest, a core breaking
	"shackle",
	"ghostfire",
	"harvest",
	"corebreak",
	-- the Rogue rework (2026-11-21). Marksman: a bank shot's angle line, a pierce hole, a scope ring, a flare, a
	-- weak spot locking on; Engineer: rivets, hex panels, weld sparks, a piston fist, a hex dome; Trickster:
	-- glitter, a burst of cards
	"bank",
	"pierce",
	"scopering",
	"flarepop",
	"weakspot",
	"rivets",
	"hexpanel",
	"weld",
	"piston",
	"domehex",
	"glitter",
	"cardburst",
	-- Dark (2026-11-21): an ink splatter, a void crack, an ink pool with hands, tendrils, eyes in the dark, a dome of
	-- gloom, motes drawn out of the target, a giant handprint pressed into the ground
	"splatter",
	"voidcrack",
	"inkpool",
	"tendrils",
	"eyes",
	"gloomdome",
	"drain",
	"handprint",
	-- Sound (2026-11-21): equalizer bars pop up, a boom ring, a sub-bass thump in the street, windows shattering, a
	-- humming shiver, a sonar ping, a shot knocked back, a speaker's bass ring
	"eqpop",
	"boomring",
	"subthump",
	"windowshatter",
	"hum",
	"ping",
	"deflect",
	"bassring",
	-- Morph (2026-11-21): sucker marks popping off the lash, an updraft of feathers, a giant paw print, a horn's V of
	-- cracks, a tendril coiling round and reeling, a bed of tendril spikes, a flurry of fist pops, hoofprints
	-- stamped round a trample
	"suckers",
	"updraft",
	"pawprint",
	"hornburst",
	"snatch",
	"spikebed",
	"fists",
	"trample",
	-- Energy (2026-11-21): a plasma pop with a ripple, a ground shock ring with dust, a white-hot release blast,
	-- a primed thing's detonation, a lance's pierce, hexagon cells cracking off, a burning detonation, a nova ring
	"plasmapop",
	"boundring",
	"sinkblast",
	"primeblast",
	"lancepierce",
	"hexcrack",
	"brightpop",
	"novaring",
	-- Reality (2026-11-21): a KAPOW starburst, an eraser's rub-out, rubber ducks squeaking up, arrows flipping
	-- upside down, a paper ball crumpling, pixel blocks scattering, cardboard flaps folding flat, strips of torn paper
	"kapow",
	"erase",
	"squeak",
	"upsidedown",
	"crumple",
	"pixels",
	"cardboard",
	"papertear",
	-- Magnetism (2026-11-21): filings bursting into a spiral, scrap kicked out, blue jaws clamping, a red and a blue
	-- disc slamming together, scrap grinding, armour plates peeling, a red shove ring, crushed scrap
	"filingburst",
	"scrapkick",
	"magclamp",
	"polarclash",
	"grind",
	"platepeel",
	"repelblast",
	"scrapcrush",
	-- Mimic (2026-11-21): liquid metal splashing off a fist, a puddle welling up under the robot, a copied visor
	-- blinking on, a palm print spreading in the skin's stuff, a blade's gleam slicing past, mirror glass bursting, a
	-- shot bouncing back off a mirror ring, a wave of chrome rolling out
	"dropsplash",
	"puddleup",
	"visorblink",
	"slapprint",
	"slicegleam",
	"glassburst",
	"rebound",
	"chromewave",
	-- the original eleven paths' own (the distinctness pass, 2026-11-21; Config.FxMoves says what each draws)
	"tesla",
	"lichtenberg",
	"ballspark",
	"snowpuff",
	"icespikes",
	"iceblock",
	"cinderburst",
	"flamelick",
	"firering",
	"mudsplat",
	"rockjut",
	"groundcrack",
	"whirlpool",
	"foamburst",
	"waterspout",
	"impactring",
	"powstar",
	"dustwave",
	"palmprint",
	"speedstrike",
	"kiwave",
	"girderclang",
	"dent",
	"steelspray",
	"debrisorbit",
	"mindwarp",
	"psicrush",
	"rainbow",
	"lightshaft",
	"glare",
	"sliceline",
	"crossarc",
	"bladerain",
	-- Gale (2026-11-23): a puff of air, the jet's wake, a curved wall of wind, a rising column, a flat wall of air, the
	-- air rushing back in, a ribbon of wind, grit and chunks whipping past in the funnel
	"gustpuff",
	"jetwash",
	"eyewall",
	"thermalpop",
	"frontslam",
	"vacuumpop",
	"tailgust",
	"funnelhit",
}
FxPlan.FLAIRS = {
	"none",
	"sigil",
	"crack",
	"burst",
	"spin",
	"pillar",
	"fan",
	"orbs",
	"vent",
	"halo",
	"flash",
	"wings",
	"lines",
	"rune",
	"dust",
	"blossom", -- Nature (2026-11-21): petals swirl up round the body
	"hourglass", -- Time (2026-11-21): an hourglass turns over before the chest, sand pours
	"gears", -- Time: gears mesh and spin round the hand
	"fold", -- Space (the rework, 2026-11-21): panes of space fold shut round the body
	"orbit", -- Space: three small planets orbit the hand
	"drift", -- Space: rings loosen off the feet, stardust drifts up
	"palm", -- Soul (the rework, 2026-11-21): a ghost hand shoots out past the real one
	"exodus", -- Soul: a see-through copy rises out of the body
	"mirror", -- Soul: a double flickers in beside the hero
	"scythe", -- Soul: a crescent of ghost light sweeps round the body
	"conjure", -- the Rogue rework (2026-11-21): hard-light panels snap together at the hand (a weapon conjured)
	"vanish", -- Trickster: a curtain of glitter sweeps up the body and the hero is gone
	"plasmaflick", -- Energy (2026-11-21): a glob of plasma flicked off the palm, the fingers glowing
	"coilrings", -- Energy: shock rings coil tight round the feet before the bound
	"drinkglow", -- Energy: the body's edges glow and the air round it is drawn in
	"chargehand", -- Energy: the open hand crackles with a magenta charge, a hex flash in the palm
	"lancedraw", -- Energy: a line of white light stretches between both hands
	"hexflash", -- Energy: three hexagon cells flash round the forearm like a bracer
	"flareup", -- Energy: magenta flame licks up both arms
	"novacore", -- Energy: a tiny white sun swells in the chest
	"inkrise", -- Dark (2026-11-21): ink pours up the body from the feet
	"gaze", -- Dark: two glowing eyes open over the shoulders and narrow
	"clap", -- Sound (2026-11-21): two palms clap and a flat ring bursts from between them
	"machburst", -- Sound: a cone of vapour bursts off the back
	"stamp", -- Sound: a foot stamps and a speaker cone pulses under it
	"scream", -- Sound: rings pour from the mouth
	"fork", -- Sound: a tuning fork in the hand, its prongs ringing
	"sonarsweep", -- Sound: a sonar sweep line turns round the hero
	"speakers", -- Sound: two little speakers pop up at the shoulders and thump
	-- Morph (2026-11-21): feathers burst and spiral off the body (the Skyhawk), stripes of fur ripple up it (the
	-- Prowler), two horns sprout from the head and gleam (the Ramhorn), arms sprout out of the back (Many Arms)
	"feathers",
	"pelt",
	"horns",
	"limbs",
	"inkflick", -- Reality (2026-11-21): a stroke of ink is flicked off the fingertips
	"outline", -- Reality: a pencil outline of the hero flickers round the body
	"toypop", -- Reality: a jack-in-the-box spring pops up over the hand
	"flip", -- Reality: a little panel turns over above the hand
	"sketchpad", -- Reality: a sketchpad page hangs in front, a pencil line drawn across it
	"glitch", -- Reality: the body's outline jumps aside in colour-shifted copies
	"paperfold", -- Reality: a paper sheet folds open beside the hero like a pop-up book
	"pagecurl", -- Reality: a giant page corner curls up behind the hero
	"polarsnap", -- Magnetism (2026-11-21): red and blue palms snap together, a glint between them
	"plateyank", -- Magnetism: a scrap plate tears up out of the street to the feet
	"bluepole", -- Magnetism: a blue pole glows in the open palm
	"polarswap", -- Magnetism: a red and a blue orb swap round the hand
	"scraprise", -- Magnetism: bolts and hubcaps lift off the ground round the hero
	"ripclaw", -- Magnetism: field-line claws hook out of the hand and pull back
	"redpole", -- Magnetism: a red pole flares between both thrust palms
	"chromeflex", -- Mimic (2026-11-21): a chrome shine runs down the punching forearm
	"melt", -- Mimic: the hero's outline sags and drips like it is melting
	"copyscan", -- Mimic: horizontal scan lines ripple up and down the body
	"skinwave", -- Mimic: a wave of the new skin's colour rolls up the body from the slapping hand
	"bladeform", -- Mimic: the forearms stretch into points that gleam
	"mirrorpane", -- Mimic: a tall mirror pane flashes beside the hero
	"echoripple", -- Mimic: rings ripple out from the open palm, like a mirror struck
	"liquidrise", -- Mimic: quicksilver rises off the street round the hero in columns
	-- the original eleven paths' own (the distinctness pass, 2026-11-21; Config.FxMoves says what each draws)
	"stormcoil",
	"ionburst",
	"staticup",
	"thunderhead",
	"icebloom",
	"frostbreath",
	"rimecoat",
	"crystalgrip",
	"snowswirl",
	"fireflick",
	"flametongue",
	"emberwhirl",
	"heatshimmer",
	"sunflare",
	"rockfist",
	"dustdevil",
	"boulderrise",
	"faultline",
	"quakestomp",
	"waterarc",
	"dropring",
	"foamcurl",
	"raincloud",
	"surfcrest",
	"knuckles",
	"bullrush",
	"flexrings",
	"dustkick",
	"warcry",
	"speedlines",
	"ghoststep",
	"kiflare",
	"lotus",
	"rivetfist",
	"sparkgrind",
	"steamvent",
	"plating",
	"siegeplates",
	"thirdeye",
	"levitate",
	"psiripple",
	"mindstorm",
	"lensflare",
	"prismcast",
	"sunhalo",
	"solarflare",
	"bladehalo",
	"drawgleam",
	"arcfan",
	"swordring",
	"skycleave",
	"palmgust", -- Gale (2026-11-23): two fingers flick and a tight curl of air spins off them
	"jetkick", -- Gale: a jet of wind kicks out under the feet
	"eyespin", -- Gale: a ring of grit starts to turn round the hero's knees
	"liftpalms", -- Gale: both palms sweep up and the air rises with them
	"pushpalms", -- Gale: both palms shove and the air in front ripples flat
	"drawin", -- Gale: a clawed hand pulls and streaks of air are drawn to it
	"backwind", -- Gale: a breeze gusts in behind the hero's back
	"funnelcall", -- Gale: one arm spins overhead and a little whirl forms
}
-- grey (Time's Zero Hour, 2026-11-21): the world drains to grey for the whole stop (one ColorCorrection, no recolour)
-- dusk (Dark's Nightfall, 2026-11-21): the world goes dark and violet for the whole night (one ColorCorrection)
-- equalizer (Sound's Bassquake, 2026-11-21): equalizer bars pump along the screen's bottom edge for the drop
-- roar (Morph's Chimera Stampede, 2026-11-21): the screen shudders twice with the roar, the edges flare in the tint
-- scanscreen (Mimic's Grand Mimicry, 2026-11-21): a copy-scan line sweeps down the screen in the accent cyan, the
-- world goes cool chrome for the copy (one ColorCorrection), scan bars flicker at the edges
-- comicpage (Reality's Page Tear, 2026-11-21): the screen turns into a comic page (thick ink panel borders, the
-- world printed bolder: one ColorCorrection), a tear rips across it as the page is redrawn
FxPlan.SCREENS = {
	"none",
	"flash",
	"bars",
	"vignette",
	"lines",
	"slash",
	"invert",
	"pulse",
	"slowmo",
	"grey",
	"dusk",
	"equalizer",
	"roar",
	"comicpage",
	"fieldlines", -- Magnetism Iron Maelstrom (2026-11-21): curved field lines sweep in from the screen's edges
	"scanscreen",
	"novaflash", -- Energy Go Nova (2026-11-21): the screen goes white-hot, then magenta rings sweep out from its middle
	-- the original eleven paths' supers (the distinctness pass, 2026-11-21): each opens on the letterbox bars (the
	-- cinema beat) and adds its path's own: a white thunder flash and a forked crack across the screen (Storm), frost
	-- creeping in from the edges (Frost), heat pulses (Fire), a quake's shudder (Earth), a blue undertow vignette
	-- (Tide), a meteor's flash and speed lines (Brawler), ki lines (Martial), a steel shutter's grey edges
	-- (Juggernaut), a psychic warp (Mind), a dawn flare (Light), a cross of two cuts (Blade)
	"thunder",
	"whiteout",
	"heatwave",
	"rumble",
	"undertow",
	"meteorfall",
	"kiburst",
	"ironcurtain",
	"psiwarp",
	"dawnflare",
	"splitscreen",
	"skyhowl", -- Gale Howling Funnel (2026-11-23): streaks of wind sweep round the screen's edge, the sky greys over
}
-- the skills with a screen of their own (the rest are supers'): Bullet Time's slow world (item 173)
-- (Smoke and Scope, the Rogue rework 2026-11-21: Bullet Time's id, its screen now a scope's vignette)
FxPlan.SKILL_SCREENS = { BulletTime = "vignette" }
-- screen moments that flash the whole screen (skipped with Reduce flashing on)
FxPlan.FLASHY_SCREENS = { flash = true, invert = true, pulse = true }
-- the shapes where something flies, so the move has a trail
FxPlan.TRAVEL = { bolt = true, chain = true, line = true, dash = true, leap = true }

-- an ability's recipe, or nil (weapon moves and unknown ids keep the path's look alone)
function FxPlan.recipeOf(M: any, id: string?): any?
	return id and M.moves[id] or nil
end

-- one particle count, scaled like FxPlan.plan (a one-off kind always shows; the rest scale, at least one)
function FxPlan.count(base: number, share: number, scale: number?): number
	if base <= 1 then
		return base
	end
	return math.max(1, math.floor(base * share * (scale or 1) + 0.5))
end

-- what one recipe moment draws on a preset: particles (each kind scaled) and pieces (FxPlan.pieces), times
-- `times` (a trail's points). kind is "trail", "hit" or "flair".
function FxPlan.momentCost(
	L: any,
	M: any,
	kind: string,
	name: string?,
	preset: string,
	scale: number?,
	times: number?
): (number, number)
	local row = name and M.kit[kind][name]
	if not row then
		return 0, 0
	end
	local share = L.scale[preset] or L.scale.medium
	local particles = 0
	for _, n in row.fx do
		particles += FxPlan.count(n, share, scale)
	end
	local parts = if row.parts > 0 then FxPlan.pieces(L, preset, row.parts, scale) else 0
	local k = times or 1
	return particles * k, parts
end

-- a whole move on a preset: its flair, its trail and its hit on `targets` robots (particles, pieces)
-- With `set`, the path's signature (Config.FxMoves.sig) is counted too: its cast (a super's big beat instead when
-- `slot` is "super") and its hit on every target.
function FxPlan.moveCost(
	L: any,
	M: any,
	recipe: any,
	preset: string,
	targets: number,
	scale: number?,
	set: string?,
	slot: string?
): (number, number)
	local p1, q1 = FxPlan.momentCost(L, M, "flair", recipe.flair, preset, scale)
	local p2, q2 = FxPlan.momentCost(L, M, "trail", recipe.trail, preset, scale, M.kit.trailPoints)
	local p3, q3 = FxPlan.momentCost(L, M, "hit", recipe.hit, preset, scale)
	local p, q = p1 + p2 + p3 * targets, q1 + q2 + q3 * targets
	local sig = set and M.sig and M.sig[set]
	if sig then
		local c1, d1 = FxPlan.sigCostOf(L, sig[if slot == "super" then "super" else "cast"], preset, scale)
		local c2, d2 = FxPlan.sigCostOf(L, sig.hit, preset, scale)
		p += c1 + c2 * targets
		q += d1 + d2 * targets
	end
	return p, q
end

-- The original eleven paths' signatures (Config.FxMoves.sig, drawn by AbilityFx on every move of the path): the
-- names a row may use (AbilityFx has one drawing each, tests check both sides) and what one moment costs.
FxPlan.PATH_SIGS = {
	"forkarc", -- Storm: forked arcs jump off the hand and fork down onto every hit; a giant bolt and thunder flash
	"rime", -- Frost: crystals grow at the feet and on every hit in frost fog; a ring of tall crystals in a fog bank
	"blaze", -- Fire: tongues of flame lick up, embers and a heat haze; a column of flame tongues
	"quake", -- Earth: cracks run from the feet, chunks pop out of every hit; a star of cracks and flying chunks
	"surf", -- Tide: an arc of water and foam, droplets off every hit; a curling wave crest crashes down
	"shockring", -- Brawler: an impact ring and a dust shockwave; three rings and a wall of dust
	"rush", -- Martial: speed lines and an afterimage; a storm of speed lines and afterimages
	"forge", -- Juggernaut: steel sparks and a dented plate on every hit; plates slam and sparks shower
	"psyche", -- Mind: psychic ripples and floating debris; big ripples lifting a field of debris
	"prism", -- Light: a prism and a lens flare, a beam on every hit; rainbow beams split out of a giant prism
	"edge", -- Blade: a slash arc of sword-light, a crossing cut on every hit; giant crossing arcs
}
function FxPlan.sigCostOf(L: any, row: any, preset: string, scale: number?): (number, number)
	if not row then
		return 0, 0
	end
	local share = L.scale[preset] or L.scale.medium
	local particles = 0
	for _, n in row.fx do
		particles += FxPlan.count(n, share, scale)
	end
	return particles, if row.parts > 0 then FxPlan.pieces(L, preset, row.parts, scale) else 0
end

-- the draw size of a recipe for a slot (a basic draws smaller), clamped so no move outgrows its path
function FxPlan.recipeSize(M: any, recipe: any, slot: string?): number
	local s = math.clamp(recipe.size or 1, 0.6, 1.6)
	return if slot == "basic" then s * M.kit.basicScale else s
end

-- what makes a recipe look like itself, for the "no two the same" checks
function FxPlan.recipeKey(recipe: any): string
	return table.concat({
		recipe.flair or "none",
		recipe.hit or "none",
		recipe.trail or "none",
		recipe.head or "-",
		recipe.mark or "-",
		recipe.cast or "-",
		recipe.screen or "none",
	}, "/")
end

-- where charge mote i of n sits around the hand: wide and slow when the charge starts, tight, quick and big
-- at full (level 0 to 1, t in seconds). Returns the offset (x, y, z) and the mote's size.
function FxPlan.orbit(charge: any, level: number, t: number, i: number): (number, number, number, number)
	local k = math.clamp(level, 0, 1)
	local n = math.max(1, charge.n)
	local r = charge.radius * (1.6 - 0.9 * k)
	local a = t * charge.spin * (1 + k) + (i - 1) / n * math.pi * 2
	-- each mote on its own tilted circle, so rings of motes read as an orb rather than a flat disc
	local tilt = ((i - 1) % 3 - 1) * 0.5
	local x = math.cos(a) * r
	local z = math.sin(a) * r
	local y = math.sin(a) * r * tilt + math.sin(t * 3 + i) * 0.3 * (1 - k)
	return x, y, z * math.cos(tilt), 0.3 + 0.5 * k
end

return FxPlan
