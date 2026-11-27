-- SafehouseService: the 16 safehouses (spec: Map layout > Safehouses; Defeat and death; Banking; Screens >
-- Loadout and Skills "swap needs a safehouse unless Quick Swap").
-- * Terminals are ProximityPrompts on the terminal parts: Bank (hold 3 s: every on-hand Credit goes to the
--   bank), Loadout (opens the loadout screen on the client) and Respawn (this safehouse becomes the hero's
--   respawn point).
-- * A 2 Hz pass marks a safehouse visited when a hero walks onto it (respawn choices) and keeps
--   hero.safehouse set while the hero stands inside its safe radius (40 studs, PvP-free in M8).
-- * Respawns: after a defeat the hero lands at the nearest visited safehouse; a returning player joins at
--   their last chosen safehouse; a brand-new hero lands on the plaza (the opening disaster is M7).
-- * near(hero): at a safehouse or HQ, where loadout swaps and respec are allowed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Travel = require(Shared:WaitForChild("Travel"))
local HqRules = require(Shared:WaitForChild("HqRules"))
local DeepLayout = require(Shared:WaitForChild("DeepLayout"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local CityBuilder = require(script.Parent.CityBuilder)
local HeroService = require(script.Parent.HeroService)
local MoveGuard = require(script.Parent.MoveGuard)
local DataService = require(script.Parent.DataService)

local SafehouseService = {}
SafehouseService.Board = Signal.new() -- (player, safehouseId) the Contract Board terminal was used
-- (polish pass 15) (hero) the server is about to move this hero's body (a mission pocket and back, the HQ, a fall's
-- set-down, a Crater edge): what they carry is set down where they stand first (ThrowService, SiteKit), so a car, a
-- held robot or a street citizen never rides along into a pocket or home from one
SafehouseService.Moving = Signal.new()

local W = Config.World
local S = W.safehouse
local deathSpot: { [number]: Vector3 } = {} -- hero id -> where they were defeated
local chosen: { [number]: number } = {} -- hero id -> the safehouse picked on the Defeated screen (M8)
local joined: { [Player]: boolean } = {} -- first spawn handled
local lost: { [number]: boolean } = {} -- hero id -> defeated with no usable spot (polish pass 2)
local catching: { [number]: number } = {} -- hero id -> a fall's set-down is on its way until then (polish pass 2)

local function char(player: Player): any?
	local profile = DataService.get(player)
	return profile and ProfileSchema.active(profile)
end

-- The safehouse a point stands in (within the safe radius), or nil
function SafehouseService.at(pos: Vector3): number?
	local world = CityBuilder.world
	local r2 = S.safeRadius * S.safeRadius
	for id, s in world.safehouses do
		local dx, dz = s.x - pos.X, s.z - pos.Z
		if dx * dx + dz * dz <= r2 and math.abs(pos.Y - s.y) < 30 then
			return id
		end
	end
	return nil
end

-- The two HQs count as safe places too (spec: "free players swap at safehouses and HQ"). (polish pass 40)
-- HqRules.safeAt: round Crane's Hero Hall (everyone, up to the tower's top) and the Foundry door (the Syndicate's own
-- only, at the door's height); two flat circles of any height for either side before
function SafehouseService.near(hero: any): boolean
	if hero.scene == "hq" then
		return true -- inside the Hero HQ (M9)
	end
	local pos = HeroService.position(hero)
	if not pos then
		return false
	end
	return SafehouseService.at(pos) ~= nil
		or HqRules.safeAt(Config, CityBuilder.world, hero.side, pos.X, pos.Y, pos.Z)
end

-- (polish pass 40) In a real fight (HeroService.inCombat: hit or cast in the last 5 s), except in the HQ, where the
-- dummies and the boss sim are practice: the loadout, respec, move and weapon swaps read it, so the training room's
-- POWERS swap right after a test (every cast at a dummy said "Not while fighting" for 5 s), and a visit asks it
function SafehouseService.fighting(hero: any): boolean
	return hero.scene ~= "hq" and HeroService.inCombat(hero)
end

-- (polish pass 40) HqService sets it: leave the HQ (out by its door) for something that starts from the HQ's command
-- table (a story or prologue replay from the Journal)
SafehouseService.leaveHq = nil :: ((Player) -> ())?

-- Loadout swaps: at a safehouse or HQ, or anywhere with the Quick Swap pass. Bots always may.
function SafehouseService.canSwap(hero: any): (boolean, string?)
	if not hero.player then
		return true, nil
	end
	local profile = DataService.get(hero.player)
	if profile and profile.purchases.passes.quickSwap then
		return true, nil
	end
	if SafehouseService.near(hero) then
		return true, nil
	end
	return false, "safehouse"
end

local function respawnCFrame(id: number): CFrame?
	local s = CityBuilder.world.safehouses[id]
	if not s then
		return nil
	end
	local p = s.respawn[math.random(1, #s.respawn)]
	-- face away from the shelter, toward the open side of the pad
	return CFrame.lookAt(Vector3.new(p.x, p.y, p.z), Vector3.new(p.x, p.y, p.z + 20))
end

-- A story scene (the opening, a mission pocket) can say where its hero comes back: return a CFrame or nil
SafehouseService.spawnOverride = nil :: ((any) -> CFrame?)?

-- (polish pass 38) Does this hero's scene say where it comes back (spawnOverride: a mission pocket's checkpoint or
-- squadmate, the opening's beat)? There the Defeated screen's safehouse pick does nothing (pass 36)
function SafehouseService.ownRespawn(hero: any): boolean
	local override = SafehouseService.spawnOverride
	return override ~= nil and override(hero) ~= nil
end

-- (polish pass 38) a new body's moment to stand: robot and boss hits miss it for Pvp.downed.respawnGrace s from where
-- it lands (HeroService.reviveSafe), until its first cast or throw (a robot pack by the safehouse pad shot it as it
-- stood). PvP keeps its own spawn protection.
local function landed(hero: any)
	local now = os.clock()
	hero.reviveSafeUntil = now + (Config.Pvp.downed.respawnGrace or 0)
	hero.reviveSafeFrom = now
end

local function placeCharacter(hero: any, cf: CFrame)
	local player = hero.player
	local model = player and player.Character
	if not model then
		return
	end
	SafehouseService.Moving:Fire(hero)
	pcall(player.RequestStreamAroundAsync, player, cf.Position, 5)
	local root = model:WaitForChild("HumanoidRootPart", 5)
	if root and model.Parent then
		model:PivotTo(cf)
		hero.placedAt = os.clock() -- a fast travel still in the air does not land them back out (Travel.landOk)
		MoveGuard.reset(hero)
	end
end

-- Move a hero's character (streams the spot in first and resets the speed check)
function SafehouseService.place(hero: any, cf: CFrame)
	placeCharacter(hero, cf)
end

local function onSpawned(hero: any)
	local player = hero.player
	if not player then
		return
	end
	local override = SafehouseService.spawnOverride and SafehouseService.spawnOverride(hero)
	if override then
		deathSpot[hero.id] = nil
		chosen[hero.id] = nil -- (polish pass 2) a pick made in a pocket never steers a later city respawn
		joined[player] = true
		task.spawn(function()
			placeCharacter(hero, override)
			landed(hero)
		end)
		return
	end
	local c = char(player)
	if not c then
		return -- not loaded yet; the plaza spawn stands
	end
	local died = deathSpot[hero.id]
	deathSpot[hero.id] = nil
	local pick = chosen[hero.id]
	chosen[hero.id] = nil
	local id = 0
	local defeated = died ~= nil or lost[hero.id] == true
	lost[hero.id] = nil
	if defeated and pick and Travel.has(c.safehouses, pick) then
		id = pick
	elseif not died and defeated then
		-- (polish pass 2) defeated with no spot to go by (the body fell out of the world, or was gone before the
		-- defeat was read): the last chosen safehouse, never the plaza's default spawn
		id = Travel.respawnAt(CityBuilder.world.safehouses, c.safehouses, c.lastSafehouse, S.homeSafehouse)
	elseif died then
		id = Travel.respawnAt(
			CityBuilder.world.safehouses,
			c.safehouses,
			c.lastSafehouse,
			S.homeSafehouse,
			died.X,
			died.Z
		)
	elseif not joined[player] and c.lastSafehouse ~= 0 then
		id = c.lastSafehouse
	end
	joined[player] = true
	local cf = id ~= 0 and respawnCFrame(id)
	if cf then
		task.spawn(function()
			placeCharacter(hero, cf)
			landed(hero)
		end)
	else
		landed(hero)
	end
end

-- (polish pass 15) a hero defeated in a mission pocket whose run sent them home before the respawn: they come back by
-- the safehouse nearest where they came in (pos), not the one nearest the pocket's own map spot
function SafehouseService.backHome(hero: any, pos: Vector3)
	if deathSpot[hero.id] then
		deathSpot[hero.id] = pos
	end
end

-- The Defeated screen's pick (Respawn.Choose): a visited safehouse, or 0 for the nearest. Once only.
function SafehouseService.chooseRespawn(hero: any, id: number): boolean
	local c = hero.player and char(hero.player)
	if not c or (id ~= 0 and not Travel.has(c.safehouses, id)) then
		return false
	end
	-- (polish pass 38) not where the scene has its own respawn: the pick did nothing there but said it was set
	if SafehouseService.ownRespawn(hero) then
		return false
	end
	if id ~= 0 then
		chosen[hero.id] = id
	else
		chosen[hero.id] = nil
	end
	return true
end

-- Visited safehouses for the respawn picker
function SafehouseService.visited(hero: any): { number }
	local c = hero.player and char(hero.player)
	local out = {}
	if c then
		for id in CityBuilder.world.safehouses do
			if Travel.has(c.safehouses, id) then
				table.insert(out, id)
			end
		end
	end
	table.sort(out)
	return out
end

local function bank(player: Player)
	local profile = DataService.get(player)
	local hero = HeroService.get(player)
	if not profile or not hero then
		return
	end
	local moved = Travel.deposit(profile.currency)
	DataService.changed(player, true)
	if moved > 0 then
		DataService.saveSoon(player)
	end
	Net.fire("Toast", player, { id = "banked", credits = moved })
end

local function setRespawn(player: Player, id: number)
	local c = char(player)
	if not c then
		return
	end
	c.lastSafehouse = id
	c.safehouses = Travel.add(c.safehouses, id)
	DataService.changed(player)
	DataService.saveSoon(player)
	Net.fire("Toast", player, { id = "respawnSet", name = CityBuilder.world.safehouses[id].name })
end

local function addPrompt(part: BasePart, kind: string, id: number)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Terminal"
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = S.terminalRange
	prompt.KeyboardKeyCode = Enum.KeyCode.B -- E is Skill 2
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	if kind == "bank" then
		prompt.ActionText = "Bank Credits"
		prompt.ObjectText = "Safehouse bank"
		prompt.HoldDuration = S.bankHold
	elseif kind == "loadout" then
		prompt.ActionText = "Loadout"
		prompt.ObjectText = "Safehouse"
		prompt.HoldDuration = 0
	elseif kind == "contracts" then
		prompt.ActionText = "Contract Board"
		prompt.ObjectText = "Safehouse"
		prompt.HoldDuration = 0
	elseif kind == "weapons" then
		prompt.ActionText = "Weapon Rack"
		prompt.ObjectText = "Safehouse"
		prompt.HoldDuration = 0
	else
		prompt.ActionText = "Respawn here"
		prompt.ObjectText = "Safehouse"
		prompt.HoldDuration = 0.5
	end
	prompt:SetAttribute("Terminal", kind)
	prompt:SetAttribute("Safehouse", id)
	prompt.Triggered:Connect(function(player)
		local hero = HeroService.get(player)
		if not hero or not hero.alive then
			return
		end
		if kind == "bank" then
			bank(player)
		elseif kind == "respawn" then
			setRespawn(player, id)
		elseif kind == "contracts" then
			SafehouseService.Board:Fire(player, id)
		end
		-- "loadout" and "weapons" are opened by the client (it hears the same prompt)
	end)
	prompt.Parent = part
end

-- (polish pass 2) a hero who fell out of the world is set down at the nearest visited safehouse (10 Hz: a fall is fast).
-- (polish pass 16) a Downed hero too (alive is false while Downed): one knocked into a hole or off the map fell
-- for good, out of every ally's reach, and Roblox's fallen-parts floor could take the body with the count still on.
-- They are set down still Downed (the count, a revive or Give Up go on as before).
local function fallPass()
	for _, hero in HeroService.all() do
		local player = hero.player
		local pos = player and (hero.alive or hero.downed) and HeroService.position(hero)
		local now = os.clock()
		-- (polish pass 19) stuck in the seabed's Terrain (Config.Deep.stuck: far under the area's floor, deeper than any
		-- crater): set back on the floor right above, Downed or not; the fall catch below only worked under y -280
		local up = pos
			and not hero.traveling
			and not hero.scene
			and now >= (catching[hero.id] or 0)
			and DeepLayout.stuckUnder(Config, pos.X, pos.Y, pos.Z)
		if up and pos then
			catching[hero.id] = now + 2
			task.spawn(placeCharacter, hero, CFrame.new(pos.X, up, pos.Z))
			continue
		end
		if
			pos
			and not hero.traveling
			and not hero.scene
			and Travel.fellOut(W, pos.Y)
			and now >= (catching[hero.id] or 0)
		then
			catching[hero.id] = now + 2 -- one set-down at a time (placing streams the spot in first)
			local c = char(player)
			local to = if c
				then Travel.respawnAt(
					CityBuilder.world.safehouses,
					c.safehouses,
					c.lastSafehouse,
					S.homeSafehouse,
					pos.X,
					pos.Z
				)
				else S.homeSafehouse
			local cf = respawnCFrame(to)
			if cf then
				local model = player.Character
				local root = model and model:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					root.AssemblyLinearVelocity = Vector3.zero
				end
				task.spawn(placeCharacter, hero, cf)
			end
		end
	end
end

local function visitPass()
	for _, hero in HeroService.all() do
		local player = hero.player
		local pos = player and hero.alive and HeroService.position(hero)
		if pos then
			local id = SafehouseService.at(pos)
			hero.safehouse = id
			local c = id and char(player)
			if c and not Travel.has(c.safehouses, id) then
				c.safehouses = Travel.add(c.safehouses, id)
				if c.lastSafehouse == 0 then
					c.lastSafehouse = id
				end
				DataService.changed(player)
				Net.fire("Toast", player, { id = "safehouse", name = CityBuilder.world.safehouses[id].name })
			end
		end
	end
end

function SafehouseService.init()
	local city = CityBuilder.folder
	for _, part in (city :: Folder):GetDescendants() do
		if part:IsA("BasePart") then
			local tag = part:GetAttribute("Tag")
			if
				tag == "bank"
				or tag == "loadout"
				or tag == "respawn"
				or tag == "contracts"
				or tag == "weapons"
			then
				addPrompt(part, tag, part:GetAttribute("Ref") :: number)
			end
		end
	end
	HeroService.Defeated:Connect(function(hero)
		local pos = HeroService.position(hero)
		if pos and not Travel.fellOut(Config.World, pos.Y) then
			deathSpot[hero.id] = pos
		else
			lost[hero.id] = true
		end
	end)
	HeroService.Spawned:Connect(onSpawned)
	DataService.Loaded:Connect(function(player)
		-- the character spawned before the profile arrived: place it now
		local hero = HeroService.get(player)
		if hero and player.Character and not joined[player] then
			onSpawned(hero)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		joined[player] = nil
		catching[player.UserId] = nil -- (polish pass 6, leaks) a hero's id is its user id; the row stayed for good
	end)
	task.spawn(function()
		local n = 0
		while true do
			task.wait(0.1)
			fallPass()
			n += 1
			if n % 5 == 0 then
				visitPass()
			end
		end
	end)
	Workspace:SetAttribute("Safehouses", #W.safehouses)
end

return SafehouseService
