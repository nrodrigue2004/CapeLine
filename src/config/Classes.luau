-- Archetypes (nate, 2026-11-16: "a couple large classes that have subclasses"). A hero picks an archetype,
-- one of its paths (the power set, Abilities.sets) and a mobility (Move.mobility). The archetype sets the base
-- numbers and the passive; the path sets the 8 abilities. Old saves move over in ProfileSchema (Bruiser ->
-- Powerhouse, Blaster -> Elemental, Speedster -> Rogue, Controller -> Mystic). Path ids: the 5 launch sets keep
-- their ids so saves, combos and gear stay put (Volt is shown as Storm, Titan as Brawler, Pulse as Space (Gravity
-- before the 2026-11-21 rework), Spirit as Soul (the same rework), Blade as Swordsman; Abilities.setName). The Shapeshifter (nate 2026-11-21: "Own 5th class", "kinda like ant man +
-- beast boy") is fifth, so the creator's archetype numbers 1 to 4 and old saves keep theirs; its Size path is the
-- old Colossus (id kept, shown as Size), and Powerhouse took the Beast path in its place (Decisions.md 2026-11-21).
return {
	order = { "Elemental", "Rogue", "Powerhouse", "Mystic", "Shapeshifter" },
	Elemental = {
		name = "Elemental",
		role = "Ranged and area damage",
		healthMult = 0.95,
		damageMult = 1.1,
		basicRange = 60,
		-- Nature sixth (nate 2026-11-21: "a power with plants maybe. nature."; the 19th path id, so saves keep theirs);
		-- Sound seventh (nate 2026-11-21: "missing shapeshifting, sound, energy, magnetism", the Mix pick; appended to
		-- Abilities.sets, so saves keep theirs); Magnetism eighth (the same message and pick, id Magnet, appended too);
		-- Energy ninth (the same message and pick, appended too); Gale tenth (2026-11-23, Hero Pass season 2's free
		-- path, appended too)
		paths = { "Volt", "Frost", "Fire", "Earth", "Tide", "Nature", "Sound", "Magnet", "Energy", "Gale" },
		-- Attunement: every 5th hit is 30% stronger (drawn as a crit)
		passive = { id = "Attunement", everyNth = 5, bonus = 0.30 },
	},
	Rogue = {
		name = "Rogue",
		role = "Burst damage and tricks",
		healthMult = 0.95,
		damageMult = 1.15,
		cooldowns = -0.05,
		-- ids kept; shown as Swordsman, Marksman, Engineer and Trickster (the Rogue rework 2026-11-21, Abilities.setName):
		-- every Rogue path fights with weapons conjured out of energy (Fx.ConjureFx)
		paths = { "Blade", "Gunslinger", "Gadgeteer", "Shadow" },
		-- Opening: a hit on a robot that is not fighting you (or from stealth) is a critical hit
		passive = { id = "Opening" },
	},
	Powerhouse = {
		name = "Powerhouse",
		role = "Tank and melee",
		healthMult = 1.35,
		damageMult = 0.9,
		taunt = 25,
		paths = { "Titan", "Martial", "Juggernaut", "Beast" },
		passive = { id = "StandFirm", mitigation = 0.15 },
	},
	Mystic = {
		name = "Mystic",
		role = "Control and support",
		healthMult = 1.0,
		damageMult = 0.9,
		supportBonus = 0.25,
		ccBonus = 0.20,
		-- Time fifth (nate 2026-11-21: "For mystic we can go dark, time, space, reality, soul."; Time first, the others
		-- later; the 20th path id, so saves keep theirs)
		-- Dark sixth (2026-11-21: the 21st path id, so saves keep theirs; its shadow soldiers are nate's 03:08Z
		-- "Summoned minions (shadow soldiers, plant creatures, bone minions)")
		-- Reality seventh (2026-11-21: the last of nate's five; appended, so saves keep every older path id)
		paths = { "Pulse", "Mind", "Spirit", "Light", "Time", "Dark", "Reality" },
		passive = { id = "Anchor", radius = 25, mitigation = 0.08 },
	},
	Shapeshifter = {
		name = "Shapeshifter",
		role = "Size and form shifting",
		-- between the Rogue and the Powerhouse: sturdier than a Rogue, hits harder than a Powerhouse
		healthMult = 1.1,
		damageMult = 1.0,
		-- paths in nate's order (2026-11-21): Size first, then Time (later steps); Nature went to the Elemental (2026-11-21)
		-- Morph second (2026-11-21: the beast-boy half of nate's "kinda like ant man + beast boy"; the 23rd path id,
		-- so saves keep theirs)
		-- Mimic third (2026-11-21: nate picked Mix for the paths plan, which listed Size, Morph, Mimic; the copycat; its
		-- path id comes after every older one, so saves keep theirs)
		paths = { "Colossus", "Morph", "Mimic" },
		-- Adapt: every change of form (into or out of Grow, Shrink, Titan Form or a Morph form, Many Arms too; a Mimic
		-- guise or skin too) gives `duration` seconds of
		-- `bonus` more damage and `mitigation` less damage taken (CombatService.rollDamage, HeroService.mitigate)
		passive = { id = "Adapt", duration = 4, bonus = 0.15, mitigation = 0.15 },
	},
	default = "Elemental",
	-- saves from before the archetypes
	renamed = { Bruiser = "Powerhouse", Blaster = "Elemental", Speedster = "Rogue", Controller = "Mystic" },
}
