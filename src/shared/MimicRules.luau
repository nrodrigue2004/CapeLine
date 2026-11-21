--!strict
-- MimicRules: the Mimic path's sums as plain maths (Shapeshifter, 2026-11-21; Config.Mimic), so the server
-- (CombatService, StealthService, HeroService) and the devices (Fx.MimicFx) agree and Lune tests them.
-- * pickSkin / skinBuff: what Material Skin's slap touched (water, a car, a wall, else the hero's own quicksilver)
--   and the buff that skin gives; apply lays the skin's fields over the basic jab while it lasts.
-- * echo: the families a hit or an ally's skill is remembered as (familyOfRobot, familyOfShape), how long
--   (echoNow), and what Echo Shot becomes (apply). A fixed table: an echo never copies a player's move, weapon,
--   Robux item or stats, only the kind of hit and (for an ally or a player) that path's colour.
-- * armsPick / hammers: Blade Arms at a full charge swings hammers.
-- * ambush: the first attack out of Robot Guise.
-- * strongest: the robot Grand Mimicry copies (a boss first, else the most max health).
-- * drawSet: which heroes' skins and guises a device draws (its own always, then the nearest by preset).

local MimicRules = {}

export type Echo = { fam: string, set: string?, ally: boolean?, at: number }

local DEEP = { "status", "statusDur", "knock", "slow" }

-- The skin a slap gives: water first (the feet in it), then a car beside the hero, then a wall, else quicksilver
function MimicRules.pickSkin(wet: boolean?, car: boolean?, wall: boolean?): string
	if wet then
		return "water"
	elseif car then
		return "steel"
	elseif wall then
		return "brick"
	end
	return "quicksilver"
end

function MimicRules.isSkin(M: any, name: any): boolean
	return type(name) == "string" and M.skins[name] ~= nil
end

-- A skin's wire id (1..4), or 0 for none
function MimicRules.skinId(M: any, name: string?): number
	local s = name and M.skins[name]
	return if s then s.id else 0
end

function MimicRules.skinOf(M: any, id: number?): string?
	for name, s in M.skins do
		if s.id == id then
			return name
		end
	end
	return nil
end

-- Material Skin's numbers for the skin it took (eff changed in place): the skin's buff and value (Hard Copy's
-- skinMult more), its extras for the duration
function MimicRules.skinBuff(M: any, eff: any, skin: string): any
	local s = M.skins[skin] or M.skins.quicksilver
	eff.buff = s.buff
	eff.value = s.value * (1 + (eff.skinMult or 0))
	local extra = {}
	for _, x in s.extra do
		table.insert(extra, { x[1], x[2] })
	end
	eff.extra = extra
	eff.skinName = skin
	return eff
end

-- The remembered hit or ally skill, if it is still fresh (within memory s)
function MimicRules.echoNow(rec: Echo?, now: number, memory: number): Echo?
	if rec and now - rec.at <= memory then
		return rec
	end
	return nil
end

-- A robot's hit as a family: a melee blow is a slam, a bomber's (and a boss's) a blast, the rest shots
function MimicRules.familyOfRobot(ai: string?, melee: boolean?, boss: boolean?): string
	if boss then
		return "blast"
	elseif melee then
		return "slam"
	elseif ai == "bomber" then
		return "blast"
	end
	return "shot"
end

local SHAPE_FAMILY = {
	bolt = "shot",
	chain = "shot",
	line = "shot",
	cone = "shot",
	nova = "blast",
	field = "blast",
	place = "blast",
	throw = "blast",
	leap = "blast",
	arc = "slam",
	dash = "slam",
}

-- A hero's move as a family (an ally's skill, or a player's hit in PvP), or nil (a buff, a wall: nothing to echo)
function MimicRules.familyOfShape(shape: string?): string?
	return if shape then SHAPE_FAMILY[shape] else nil
end

-- The family's wire id (r.ef)
function MimicRules.familyId(M: any, fam: string?): number
	local f = fam and M.echo.families[fam]
	return if f then f.id else 1
end

function MimicRules.familyOf(M: any, id: number?): string
	for name, f in M.echo.families do
		if f.id == id then
			return name
		end
	end
	return "self"
end

-- eff: a fresh effective Mimic row (changed in place, returned). skin: the hero's skin now (nil outside one).
-- echo: the remembered hit now (MimicRules.echoNow), nil when there is none.
function MimicRules.apply(M: any, eff: any, skin: string?, echo: Echo?): any
	if eff.set ~= "Mimic" then
		return eff
	end
	if eff.slot == "basic" and skin and M.skins[skin] then
		-- the jab is a fist of the skin: brick breaks walls, steel knocks back, water splashes
		for key, v in M.skins[skin].basic do
			if key == "radius" then
				eff.radius = math.max(eff.radius or 0, v)
			else
				eff[key] = v
			end
		end
		eff.mimicSkin = skin
	end
	if eff.echo then
		local fam = if echo then echo.fam else "self"
		local F = M.echo.families[fam] or M.echo.families.self
		if not M.echo.families[fam] then
			fam = "self"
		end
		eff.coeff = (eff.coeff or 0) * F.coeff
		if echo and echo.ally then
			eff.coeff *= M.echo.ally
		elseif fam ~= "self" and eff.echoBonus then
			-- Return to Sender: a robot's (or a rival's) own hit comes back harder
			eff.coeff *= 1 + eff.echoBonus
		end
		for _, key in DEEP do
			if F[key] ~= nil then
				eff[key] = F[key]
			end
		end
		if F.radius then
			eff.radius = math.max(eff.radius or 0, F.radius)
		end
		eff.echoFam = fam
		eff.echoSet = if echo then echo.set else nil
	end
	return eff
end

-- Blade Arms: blades, or hammers at a full charge
function MimicRules.armsPick(chargeLevel: number?): string
	return if (chargeLevel or 0) >= 0.99 then "hammers" else "blades"
end

-- The hammers' numbers over the blades' (eff changed in place): a stun, a narrower smash, more wall damage
function MimicRules.hammers(M: any, eff: any): any
	local H = M.arms
	eff.status = "stun"
	eff.statusDur = H.hammerStun
	eff.knock = nil
	eff.cone = (eff.cone or 90) * H.hammerCone
	eff.structDmg = math.floor((eff.structDmg or 0) * H.hammerStruct + 0.5)
	eff.hammer = true
	return eff
end

-- The first attack out of a guise (eff changed in place): ambush more damage (on the end hit too), and Inside Job's
-- stun. guise: the Robot Guise row as cast (its ambush and ambushStun)
function MimicRules.ambush(eff: any, guise: any): any
	local k = 1 + (guise.ambush or 0)
	if eff.coeff then
		eff.coeff *= k
	end
	if eff.endCoeff then
		eff.endCoeff *= k
	end
	if guise.ambushStun and not eff.status2 then
		eff.status2, eff.status2Dur = "stun", guise.ambushStun
	end
	eff.ambushed = true
	return eff
end

export type Foe = { id: number, kind: string, maxHp: number, boss: boolean? }

-- The robot Grand Mimicry copies: a boss in range first, else the one with the most max health (the lowest id on a
-- tie, so every server agrees); nil with none in range
function MimicRules.strongest(list: { Foe }): Foe?
	local best: Foe? = nil
	local function rank(f: Foe): number
		return (if f.boss then 1e9 else 0) + f.maxHp
	end
	for _, f in list do
		local b = best
		if not b or rank(f) > rank(b) or (rank(f) == rank(b) and f.id < b.id) then
			best = f
		end
	end
	return best
end

-- list: { { key, d2 (squared distance to the camera), mine } }; the keys a device draws a skin or guise for: its
-- own always, then the nearest up to M.draw[preset]
function MimicRules.drawSet(M: any, preset: string, list: { { any } }): { [any]: boolean }
	local cap = M.draw[preset] or M.draw.medium
	local out: { [any]: boolean } = {}
	local others = {}
	for _, row in list do
		if row[3] then
			out[row[1]] = true
		else
			table.insert(others, row)
		end
	end
	table.sort(others, function(a, b)
		return a[2] < b[2]
	end)
	for i = 1, math.min(cap, #others) do
		out[others[i][1]] = true
	end
	return out
end

-- What a cast copied, for analytics (mimic_copy's "what")
function MimicRules.copyLabel(kind: string, what: string?): string
	return kind .. ":" .. (what or "none")
end

return MimicRules
