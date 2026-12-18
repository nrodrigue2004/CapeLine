--!strict
-- FakeRules: the famous fakes and the evil twin as plain rules (nate's lore, build plan step 4). Silas Crane
-- replaces the city's famous heroes with robots; the public never ties them to him. Pure, so Lune tests it;
-- EnemySim, EnemyService and EnemyRenderer share it.
-- * look: a fake's fixed hero look (Config.Enemies.<Kind>.fake.look: piece names per creator slot, palette
--   colours, materials by name) as a LookCodec look, built from the hero creator's own pieces.
-- * cracked / shellHealth: a fake's face cracks once its health falls to Config.Enemies.fakes.crack (it is
--   unmasked); its shell stays whole until then and breaks off over the rest of its health after.
-- * plate: what its name plate shows: the hero name and title like a real hero's until unmasked, then FAKE.
-- * twinCfg: an evil twin's config for a power path: the twin's base with its path's fighting style on top.
-- * fake.costumed (lore step 11, chain 2: The Gala Heist's villains): a costumed villain fighting in a powered
--   suit wears its hero look the same way but is not one of Crane's fakes: its face never cracks (no unmask,
--   no FAKE plate, no news); EnemyRenderer breaks its costume off over the health below the crack instead.
-- * fake.creature (lore step 11, chain 4: the Harvest King's Bramblebeast) with costumed: a cartoon creature,
--   not a machine: the same never-cracking rules, but its body stays whole (no shell, no sparks) and it bursts
--   into light when beaten (EnemyRenderer.lightBurst), never into metal parts.
-- * dress (lore step 11, chain 6: The Pit's Pitboss): a side quest finale may dress an existing costumed type in
--   its own fixed look, name and title (Config.SideQuests.dress), sent as the robot's EnemyIdentity like an evil
--   twin's, so a chain villain needs no robot type of its own (Enemy.Delta's typeId has 5 bits, all used).
--   (lore step 11, the character lines: with `famous`, over a famous fake instead: Lodestar's partner Vesper,
--   whose face cracks to metal and whose plate turns FAKE over her own name.)
--   (WP5: the Suspicious Hero incident's generic costumed fakes are dresses too, in Config.Incidents.dress.)

local LookCodec = if script then require(script.Parent.LookCodec) else (require :: any)("./LookCodec")
local CreatorRules = if script
	then require(script.Parent.CreatorRules)
	else (require :: any)("./CreatorRules")

local FakeRules = {}

-- the LookCodec record (repeated here: the pure-module require pattern drops cross-module types)
export type Look = {
	pieces: { [string]: number },
	colors: { number },
	hair: number,
	skin: number,
	anime: boolean,
	gender: number,
	build: number,
	height: number,
	eyeColor: number,
	tints: { [string]: { number } },
	mats: { [string]: number },
}

export type Plate = { name: string, sub: string, red: boolean }

local looks: { [any]: { [string]: Look } } = {}
local twins: { [any]: { [string]: any } } = {}

-- A fixed hero look from a config def (piece names per creator slot, palette colours, materials by name).
-- Errors on a piece or material name the creator does not have, so a typo fails the tests, not the game.
local function fromDef(Config: any, def: any, label: string): Look
	local byTab = CreatorRules.index(Config).byTab
	local pieces: { [string]: number } = {}
	for _, slot in LookCodec.ALL do
		pieces[slot] = 0
	end
	for slot, name in def.pieces do
		local list = byTab[slot]
		local found = 0
		for i, p in list or {} do
			if p.name == name then
				found = i
				break
			end
		end
		assert(found > 0, string.format("FakeRules: %s has no %s piece %q", label, slot, name))
		pieces[slot] = found
	end
	local mats: { [string]: number } = {}
	for slot, name in def.mats or {} do
		local m = table.find(Config.Creator.materials, name)
		assert(m, string.format("FakeRules: %s has no material %q", label, name))
		mats[slot] = m
	end
	local tints: { [string]: { number } } = {}
	for slot, t in def.tints or {} do
		tints[slot] = table.clone(t)
	end
	return {
		pieces = pieces,
		colors = table.clone(def.colors),
		hair = def.hair,
		skin = def.skin,
		anime = false,
		gender = def.gender,
		build = def.build,
		height = def.height,
		eyeColor = def.eyeColor or 0,
		tints = tints,
		mats = mats,
	}
end

-- A fake's fixed look; a kind with no `fake.look` (the twin, before it knows its hero) wears the default look.
function FakeRules.look(Config: any, kind: string): Look
	local cache = looks[Config]
	if not cache then
		cache = {}
		looks[Config] = cache
	end
	local hit = cache[kind]
	if hit then
		return LookCodec.copy(hit :: any) :: any
	end
	local cfg = Config.Enemies[kind]
	local def = cfg and cfg.fake and cfg.fake.look
	local look: Look = if def then fromDef(Config, def, kind) else CreatorRules.defaultLook(Config) :: any
	cache[kind] = look
	return LookCodec.copy(look :: any) :: any
end

-- A story character's fixed hero look (lore step 3: Lodestar, Config.Story.opening.lodestar.look), built the
-- same way from earnable creator pieces
function FakeRules.lookFrom(Config: any, def: any, label: string): Look
	return fromDef(Config, def, label)
end

-- The health fraction at which a fake's face cracks
function FakeRules.crackAt(Config: any): number
	return Config.Enemies.fakes.crack
end

-- Is a fake at this health fraction (0 to 1) unmasked?
function FakeRules.cracked(Config: any, health: number): boolean
	return health <= Config.Enemies.fakes.crack + 1e-9
end

-- The health a fake's shell breaks by (RobotDamage.count): whole until the face cracks, then the shell breaks
-- off over the health that is left, so it is all metal near defeat like any robot
function FakeRules.shellHealth(Config: any, health: number, unmasked: boolean): number
	if not unmasked then
		return 1
	end
	local c = Config.Enemies.fakes.crack
	return math.clamp(health / c, 0, 1)
end

-- (polish pass 4, 2026-11-23; nate: Skylance "didn't show damage") How many hairline cracks a masked fake's face
-- shows at this health (0 to Config.Enemies.fakes.hairlines): one more each equal step of the health between full
-- and the crack, so a hurt fake reads as hurt long before its mask breaks. Unmasked: the full crack shows instead (0).
function FakeRules.hairlines(Config: any, health: number, unmasked: boolean): number
	local F = Config.Enemies.fakes
	local n = F.hairlines or 0
	if unmasked or n <= 0 then
		return 0
	end
	local lost = (1 - math.clamp(health, 0, 1)) / math.max(1e-6, 1 - F.crack)
	return math.clamp(math.floor(lost * (n + 1) + 1e-6), 0, n)
end

-- What a fake's plate shows. ident (an evil twin): the copied hero's name and title. Until unmasked it reads
-- like a real hero's plate (the name big, the title under it, no robot tag); then FAKE in red over the name.
function FakeRules.plate(Config: any, kind: string, unmasked: boolean, ident: { [string]: any }?): Plate
	local cfg = Config.Enemies[kind]
	local name = if ident and type(ident.name) == "string" and ident.name ~= "" then ident.name else cfg.name
	local title = if ident
		then (if type(ident.title) == "string" then ident.title else "")
		else cfg.fake.title
	if unmasked then
		return { name = Config.Enemies.fakes.word, sub = string.upper(name), red = true }
	end
	return { name = string.upper(name), sub = title or "", red = false }
end

-- The fighting style an evil twin takes for a power path (the default path's for an unknown one)
function FakeRules.styleOf(Config: any, path: string?): string
	local t = Config.Enemies.EvilTwin.twin
	return t.paths[path or ""] or t.paths[t.default]
end

-- An evil twin's config for a power path: the twin's base, then its style's fields on top (cached; treat it
-- as read-only). fake.path is the path, so its attacks are drawn in that path's look.
-- Parity (missions lane sweep 2026-11-22, Everything Left 695): mob is its hero's mobility pick and wfam the
-- family of the weapon its hero fights with (nil: fighting with powers). A weapon hero's twin takes that
-- family's brain (twin.weapons); a twin whose hero cannot fly fights on foot (twin.grounded for the blaster);
-- a ground twin gets its pick's run speed, gap closer and sidestep (twin.mobility). With neither, as before.
function FakeRules.twinCfg(Config: any, path: string?, mob: string?, wfam: string?): any
	local base = Config.Enemies.EvilTwin
	local t = base.twin
	local p = if path and t.paths[path] then path else t.default
	local m = if mob and t.mobility and t.mobility[mob] then mob else nil
	local w = if wfam and t.weapons and t.weapons[wfam] then wfam else nil
	local cache = twins[Config]
	if not cache then
		cache = {}
		twins[Config] = cache
	end
	local key = p .. "|" .. (m or "") .. "|" .. (w or "")
	local hit = cache[key]
	if hit then
		return hit
	end
	local style = if w then t.weapons[w] else t.paths[p]
	if m and m ~= "flight" and style == "blaster" and t.grounded then
		style = t.grounded
	end
	local out = table.clone(base)
	for k, v in t.styles[style] do
		out[k] = v
	end
	out.fake = { title = base.fake.title, path = p }
	out.style = style
	if m then
		local row = t.mobility[m]
		out.mob = m
		out.speed = (out.speed or 0) * (row.speedMult or 1)
		if out.ai ~= "flyer" then
			out.travel = row.travel
			out.dodge = row.dodge
		end
	end
	out.wfam = w
	cache[key] = out
	return out
end

-- The robot colours a dress may change (cfg.body keys: the endoskeleton's metal, the eyes, suit and trim)
FakeRules.DRESS_BODY = { "metal", "eye", "suit", "trim" }

-- A side quest finale's dress (lore step 11, chain 6: Config.SideQuests.dress[id]): what EnemyService sends
-- as the robot's EnemyIdentity so every device draws a costumed villain's suit (an existing type, fake.costumed)
-- in this fixed look, with this name and title on its plate: { words (the LookCodec record), name, title,
-- dress = true, creature (false: a machine that sparks apart), body (colour overrides) }, or nil.
function FakeRules.dress(Config: any, id: string): { [string]: any }?
	local d = Config.SideQuests.dress and Config.SideQuests.dress[id]
	if d == nil then
		-- WP5: the Suspicious Hero incident's costumed fakes (Config.Incidents.dress, ids apart from these)
		d = Config.Incidents.dress and Config.Incidents.dress[id]
	end
	if d == nil then
		-- Act 3 (2026-11-22): a story mission boss's own look (Config.Story.dress: the gatekeepers' Mk II, Crane)
		d = Config.Story and Config.Story.dress and Config.Story.dress[id]
	end
	if d == nil then
		-- (2026-12-18) a rival hero or villain (Config.Rivals.roster: its own look, name, title and path)
		d = Config.Rivals and Config.Rivals.roster and Config.Rivals.roster[id]
	end
	if type(d) ~= "table" or type(d.look) ~= "table" then
		return nil
	end
	local body = {}
	for _, k in FakeRules.DRESS_BODY do
		local c = d.body and d.body[k]
		if type(c) == "table" then
			body[k] = table.clone(c)
		end
	end
	return {
		words = LookCodec.write(fromDef(Config, d.look, id) :: any),
		name = d.name,
		title = d.title,
		dress = true,
		dressId = id, -- which dress (its finale model, outfit and creature clips are looked up by it on devices)
		creature = d.creature == true,
		body = body,
		-- lore step 11, the Underwater chain: a dress over a plain robot, its path's look, height and trident
		robot = d.robot == true,
		path = d.path,
		height = d.height,
		trident = d.trident == true,
		-- lore step 11, the character lines: a dress over a famous fake cracks and reads FAKE like one
		famous = d.famous == true,
	}
end

return FakeRules
