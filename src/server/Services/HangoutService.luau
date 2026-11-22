--!strict
-- HangoutService: the city's hangouts (Config.Hangouts, Everything Left 737: the Starlite Diner, the Rusty Hook,
-- the Vigil Rec Room, Crane Tower's lobby). Shared.HangoutLayout gives the doors and the rooms.
-- * Builds every room once in the sealed row (Workspace.Hangouts): the shell, the furniture, the seats (Roblox
--   Seats), the lights and signs; a door on the street for each (a frame, a lit name sign, an awning) with a
--   prompt (B, tap on a phone). The city kit's props in a room are drawn by each device (HangoutClient).
-- * In and out: the street door puts the hero inside by the room's door (hero.scene "hangout", player attribute
--   Hangout = the room id: no PvP, no events or boss pulls, no weather, the room's music); the room's EXIT puts
--   them back on the pavement. A room with a side lets only that side in (the toast says why). Dying, a teleport
--   or a fast travel out of a room clears the state (a 1 s check).
-- * The host: a person on the rig behind the counter, in their catalog face and hair (Config.NpcLooks.cast), who
--   waves and talks on every device (NpcGestures).
-- * The jukebox: one shared track per room (the room's Track attribute; the device's MusicPlan plays it).
-- * Terminals: the weekly boards and squads open the device's panels (Terminal attribute, as in the Hero Hall);
--   the Contract Board opens here (ContractService.openAt).
-- The furniture (jukeboxes, booths, stools, the pool and ping-pong tables, couches) is the city kit's Blender props
-- (art/blender/street.py), drawn on each device over invisible seats and collision boxes.
-- PLACEHOLDER ART: the rooms' shells, counters, screens, exhibits and the street doors are plain parts (Tasks.md).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local HangoutLayout = require(Shared:WaitForChild("HangoutLayout"))
local NpcRig = require(Shared:WaitForChild("NpcRig"))
local RigMath = require(Shared:WaitForChild("RigMath"))
local PeopleLooks = require(Shared:WaitForChild("PeopleLooks"))

local CityBuilder = require(script.Parent.CityBuilder)
local HeroService = require(script.Parent.HeroService)
local SafehouseService = require(script.Parent.SafehouseService)
local FlagService = require(script.Parent.FlagService)
local ContractService = require(script.Parent.ContractService)

local HangoutService = {}

local H = Config.Hangouts

type Visit = { id: string, since: number }

local folder: Folder? = nil
local rooms: { [string]: HangoutLayout.Room } = {}
local doors: { [string]: HangoutLayout.Door & { y: number } } = {}
local visits: { [Player]: Visit } = {}
local lastUse: { [Player]: number } = {}
local tracks: { [string]: number } = {}
local trackAt: { [string]: number } = {}

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local MATERIALS: { [string]: Enum.Material } = {
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Metal = Enum.Material.Metal,
	Glass = Enum.Material.Glass,
	Fabric = Enum.Material.Fabric,
	Marble = Enum.Material.Marble,
	Wood = Enum.Material.Wood,
}

-- Fixed words on a part's face (a sign, a screen, a plaque: never player text)
local function label(p: BasePart, text: string, face: Enum.NormalId, color: Color3?)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 30
	g.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.LuckiestGuy
	t.TextScaled = true
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.2
	t.Text = text
	t.Parent = g
	g.Parent = p
end

-- Is a city kit prop's Blender art imported (every piece in ReplicatedStorage.Art.Street)? Then the device draws
-- it (HangoutClient through CityProps) and its stand-in boxes here go invisible, keeping their seats and collision.
local artMemo: { [string]: boolean } = {}
local function artReady(name: string): boolean
	if artMemo[name] ~= nil then
		return artMemo[name]
	end
	local def = Config.City.kit.props[name]
	local art = ReplicatedStorage:FindFirstChild("Art")
	local street = art and art:FindFirstChild("Street")
	local ok = def ~= nil and street ~= nil
	if ok then
		for piece in def.pieces do
			if not (street :: Instance):FindFirstChild(piece, true) then
				ok = false
				break
			end
		end
	end
	artMemo[name] = ok
	return ok
end

local function makeBox(parent: Instance, b: { [string]: any }): BasePart
	local p: BasePart = if b.seat then Instance.new("Seat") else Instance.new("Part")
	p.Name = b.kind
	p.Anchored = true
	p.Size = Vector3.new(b.sx, b.sy, b.sz)
	p.CFrame = CFrame.new(b.cx, b.cy, b.cz) * CFrame.Angles(0, math.rad(b.ry or 0), 0)
	p.Color = rgb(b.color)
	p.Material = if b.neon then Enum.Material.Neon else (MATERIALS[b.mat] or Enum.Material.SmoothPlastic)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = not b.deco
	p.CanCollide = not b.deco or b.kind == "tile"
	p.CanQuery = not b.deco
	p.CanTouch = b.seat == true
	if b.kind == "door" then
		p.Transparency = 0.35
	end
	if b.art and artReady(b.art) then
		p.Transparency = 1
		p.CastShadow = false
	end
	if b.sign then
		local face = Enum.NormalId.Front -- -z: a room faces its door from the back wall's signs
		if b.kind == "sign" or b.kind == "frame" then
			face = Enum.NormalId.Back -- the room-side face of the door wall's sign (+z looks into the room)
		elseif b.face then
			face = if b.face > 0 then Enum.NormalId.Left else Enum.NormalId.Right
		end
		label(p, b.sign, face, if b.neon then Color3.new(1, 1, 1) else Color3.fromRGB(255, 230, 160))
	end
	p.Parent = parent
	return p
end

local function promptOn(part: BasePart, action: string, object: string, range: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = "HangoutPrompt"
	p.RequiresLineOfSight = false
	p.MaxActivationDistance = range or H.range
	p.KeyboardKeyCode = Enum.KeyCode.B -- E is Skill 2 (as every terminal)
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.Parent = part
	return p
end

local function anchor(parent: Instance, name: string, at: { number }): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.Position = Vector3.new(at[1], at[2], at[3])
	p.Parent = parent
	return p
end

local function toast(player: Player, kind: string, data: { [string]: any }?)
	local packet: { [string]: any } = { id = "hangout", kind = kind }
	for k, v in data or {} do
		packet[k] = v
	end
	Net.fire("Toast", player, packet)
end

local function heroNear(player: Player, at: Vector3, r: number): any?
	local hero = HeroService.get(player)
	local pos = hero and hero.alive and HeroService.position(hero)
	if not pos or (pos - at).Magnitude > r then
		return nil
	end
	return hero
end

local function cooled(player: Player): boolean
	local now = os.clock()
	if now - (lastUse[player] or -math.huge) < H.cooldown then
		return false
	end
	lastUse[player] = now
	return true
end

local function clear(player: Player)
	local v = visits[player]
	if not v then
		return
	end
	visits[player] = nil
	player:SetAttribute("Hangout", nil)
	local hero = HeroService.get(player)
	if hero and hero.scene == "hangout" then
		hero.scene = nil
	end
end

function HangoutService.enter(player: Player, id: string): (boolean, string?)
	local st = H.rooms[id]
	local room = rooms[id]
	local d = doors[id]
	if not (st and room and d) then
		return false, "closed"
	end
	local hero = heroNear(player, Vector3.new(d.x, d.y + 3, d.z), H.doorRange + 6)
	if not hero then
		return false, "far"
	end
	if not hero.loaded or hero.downed or (hero.scene and hero.scene ~= "hangout") or hero.phase then
		return false, "busy"
	end
	if st.side and hero.side ~= st.side then
		toast(player, "side", { room = st.name, side = st.side })
		return false, "side"
	end
	if FlagService.inPvpCombat(hero) then
		toast(player, "combat", { room = st.name })
		return false, "combat"
	end
	if not cooled(player) then
		return false, "cooldown"
	end
	local e = room.spots.entry
	local at = Vector3.new(e[1], e[2], e[3])
	visits[player] = { id = id, since = os.clock() }
	hero.scene = "hangout"
	player:SetAttribute("Hangout", id)
	SafehouseService.place(hero, CFrame.lookAt(at, at + Vector3.new(0, 0, 1)))
	toast(player, "in", { room = st.name, blurb = st.blurb, host = st.host.name })
	return true, nil
end

function HangoutService.leave(player: Player)
	local v = visits[player]
	if not v then
		return
	end
	local d = doors[v.id]
	local hero = HeroService.get(player)
	clear(player)
	if hero and d and player.Parent then
		local at = Vector3.new(d.x + d.fx * H.exitStep, d.y + 3, d.z + d.fz * H.exitStep)
		SafehouseService.place(hero, CFrame.lookAt(at, at + Vector3.new(d.fx, 0, d.fz)))
	end
end

-- Who is in a room now
function HangoutService.inside(player: Player): string?
	local v = visits[player]
	return v and v.id
end

local function playTrack(id: string, model: Model)
	local i = tracks[id] or 1
	local t = H.jukebox.tracks[i]
	model:SetAttribute("Track", t[1])
	model:SetAttribute("TrackName", t[2])
end

local function wireRoom(id: string, model: Model, room: HangoutLayout.Room)
	local st = H.rooms[id]
	-- EXIT
	local exit = anchor(model, "Exit", room.spots.exit)
	promptOn(exit, "Leave", st.name).Triggered:Connect(function(player)
		if visits[player] and visits[player].id == id and cooled(player) then
			HangoutService.leave(player)
		end
	end)
	-- the jukebox
	if room.spots.jukebox then
		local jb = anchor(model, "Jukebox", room.spots.jukebox)
		local p = promptOn(jb, "Next song", "Jukebox")
		p.Triggered:Connect(function(player)
			if not (visits[player] and visits[player].id == id) then
				return
			end
			local now = os.clock()
			if now - (trackAt[id] or -math.huge) < H.jukebox.gap then
				return
			end
			trackAt[id] = now
			tracks[id] = (tracks[id] or 1) % #H.jukebox.tracks + 1
			playTrack(id, model)
			for other, v in visits do
				if v.id == id then
					toast(
						other,
						"track",
						{ track = model:GetAttribute("TrackName"), by = player.DisplayName }
					)
				end
			end
		end)
	end
	-- the terminals
	for _, name in st.terminals or {} do
		local at = room.spots[name]
		local T = H.terminals[name]
		if at and T then
			local part = anchor(model, "Terminal_" .. name, at)
			local p = promptOn(part, T.action, st.name)
			if T.terminal then
				p:SetAttribute("Terminal", T.terminal)
			else
				p.Triggered:Connect(function(player)
					if visits[player] and visits[player].id == id then
						ContractService.openAt(player, part.Position)
					end
				end)
			end
		end
	end
end

local npcLayout = RigMath.layout(Config.HeroRig, nil, 1)

local function hostRig(id: string, model: Model, room: HangoutLayout.Room)
	local h = H.rooms[id].host
	local at = room.spots.host
	if not (h and at) then
		return
	end
	local rig = NpcRig.person(
		npcLayout,
		"Host_" .. id,
		rgb(h.shirt),
		rgb(h.pants),
		Color3.fromRGB(225, 185, 150),
		Color3.fromRGB(60, 40, 30)
	)
	NpcRig.wearCast(rig, PeopleLooks.castPick(Config, h.cast))
	rig.model.Parent = model
	-- behind the counter, facing the room (-z)
	local feet = Vector3.new(at[1], room.cy, at[3])
	NpcRig.place(rig, CFrame.lookAt(feet, feet + Vector3.new(0, 0, -1)))
	rig.model:SetAttribute("Gesture", "helper")
	CollectionService:AddTag(rig.model, "NpcGesture")
	local head = rig.parts.Head
	if head then
		local tag = Instance.new("BillboardGui")
		tag.Size = UDim2.fromOffset(160, 40)
		tag.StudsOffset = Vector3.new(0, 2.6, 0)
		tag.MaxDistance = 50
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = Color3.new(1, 1, 1)
		t.TextStrokeTransparency = 0.4
		t.Text = h.name .. "\n" .. h.role -- fixed words from Config.Hangouts
		t.Parent = tag
		tag.Parent = head
	end
end

local function buildRoom(id: string)
	local room = HangoutLayout.room(Config, id)
	rooms[id] = room
	local model = Instance.new("Model")
	model.Name = id
	model:SetAttribute("Room", id)
	for _, b in room.boxes do
		makeBox(model, b)
	end
	for _, l in room.lights do
		local a = anchor(model, "Light", { l.x, l.y, l.z })
		local pl = Instance.new("PointLight")
		pl.Range = l.range
		pl.Brightness = 1.4
		pl.Color = rgb(l.color)
		pl.Shadows = false
		pl.Parent = a
	end
	model.Parent = folder
	playTrack(id, model)
	wireRoom(id, model, room)
	hostRig(id, model, room)
end

-- The street door: a frame against the building's face, a dark glass door, an awning and the lit name sign
local function buildDoor(id: string, d: HangoutLayout.Door & { y: number })
	local st = H.rooms[id]
	local P = st.palette
	local model = Instance.new("Model")
	model.Name = "Door_" .. id
	model:SetAttribute("Door", id)
	local out = Vector3.new(d.fx, 0, d.fz)
	local face = Vector3.new(d.x, d.y, d.z) - out * 5.6 -- the building's wall
	local cf = CFrame.lookAt(face, face - out) -- -z (LookVector) into the building, so the front (+z) faces the street
	local function part(name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = cf * offset
		p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	part(
		"Glass",
		Vector3.new(6, 9, 0.4),
		CFrame.new(0, 4.5, 0.25),
		Color3.fromRGB(30, 32, 40),
		Enum.Material.Glass
	)
	part("PostL", Vector3.new(1, 10, 1), CFrame.new(-3.5, 5, 0.3), rgb(P.trim))
	part("PostR", Vector3.new(1, 10, 1), CFrame.new(3.5, 5, 0.3), rgb(P.trim))
	part("Lintel", Vector3.new(8, 1, 1), CFrame.new(0, 10.5, 0.3), rgb(P.trim))
	part("Step", Vector3.new(9, 0.4, 3), CFrame.new(0, 0.2, 1.6), Color3.fromRGB(120, 120, 128))
	part(
		"Awning",
		Vector3.new(11, 0.4, 4),
		CFrame.new(0, 11.6, 2.2) * CFrame.Angles(math.rad(-12), 0, 0),
		rgb(P.sign),
		Enum.Material.Fabric
	)
	local sign = part("Sign", Vector3.new(14, 2.6, 0.5), CFrame.new(0, 13.6, 0.4), Color3.fromRGB(25, 25, 30))
	label(sign, st.name, Enum.NormalId.Back, rgb(P.sign))
	local glow = Instance.new("PointLight")
	glow.Color = rgb(P.sign)
	glow.Range = 14
	glow.Brightness = 1.2
	glow.Parent = sign
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			p.CanCollide = p.Name == "Step"
			p.CanQuery = p.Name ~= "Awning"
		end
	end
	local pr = promptOn(
		model:FindFirstChild("Glass") :: BasePart,
		"Enter",
		st.name
			.. (if st.side == "hero" then " (heroes)" elseif st.side == "villain" then " (villains)" else ""),
		H.doorRange
	)
	pr.Triggered:Connect(function(player)
		HangoutService.enter(player, id)
	end)
	model.Parent = folder
end

-- Where each door is, for the device (its map marker)
function HangoutService.doors(): { [string]: any }
	return doors
end

local function check()
	for player, v in visits do
		local hero = HeroService.get(player)
		local pos = hero and hero.alive and HeroService.position(hero)
		if not pos or HangoutLayout.at(Config, pos.X, pos.Y, pos.Z) ~= v.id then
			clear(player)
		end
	end
end

function HangoutService.init()
	local world = CityBuilder.world
	if not (H.on and world) then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "Hangouts"
	f.Parent = Workspace
	folder = f
	for _, id in H.order do
		local d = HangoutLayout.door(Config, world, id)
		if d and HangoutLayout.known(id) then
			local y = CityBuilder.heightAt(d.x, d.z)
			doors[id] = { x = d.x, z = d.z, fx = d.fx, fz = d.fz, y = y }
			f:SetAttribute("door_" .. id, Vector3.new(d.x, y, d.z)) -- the map's marker (MapScreen)
			buildRoom(id)
			buildDoor(id, doors[id])
		else
			warn("[HangoutService] no door for", id)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		visits[player] = nil
		lastUse[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			check()
		end
	end)
end

return HangoutService
