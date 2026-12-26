--!strict
-- WetStreets (EL 857, nate 2026-11-23: "the game still needs to be more cinematic... maybe the graphics/world"): rain
-- soaks the streets. The road parts (workspace.City.Base, Asphalt) darken and take a sheen (Future lighting mirrors
-- the sky, the low sun and the lit windows in them) as the wetness builds (Shared.WeatherPlan.wetness), and flat
-- shiny puddles lie on the road near the camera, a seeded spot per street cell (WeatherPlan.puddle) so they stay put
-- and match for everyone. Counts by preset (Config.Weather.wet: Low has no puddles, only the sheen). Local looks only;
-- the roads' own colours come back as they dry. Fx.WeatherFx calls step every frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local WeatherPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeatherPlan"))

local WetStreets = {}

local W = Config.Weather
local Wc = W.wet
WetStreets.wet = 0 -- how wet the streets are now (0..1)

local roads: { [BasePart]: { color: Color3, reflect: number } } = {}
local scanAcc = math.huge
local placeAcc = 0
local shown = -1
local puddles: { BasePart } = {}
local folder: Folder? = nil

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- the road parts: re-read every few seconds while wet (a slab cut or a restore makes new pieces)
local function scan()
	local city = Workspace:FindFirstChild("City")
	local base = city and city:FindFirstChild("Base")
	if not base then
		return
	end
	for _, p in base:GetChildren() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Asphalt and not roads[p] then
			roads[p] = { color = p.Color, reflect = p.Reflectance }
			shown = -1 -- a new road takes the wet look on the next step
		end
	end
	for p in roads do
		if not p.Parent then
			roads[p] = nil
		end
	end
end

local function apply(wet: number)
	local dark = Color3.new(0, 0, 0)
	for p, r in roads do
		if p.Parent then
			p.Color = r.color:Lerp(dark, wet * Wc.darken)
			p.Reflectance = r.reflect + wet * Wc.sheen
		end
	end
end

local function puddleFor(i: number): BasePart
	local p = puddles[i]
	if p then
		return p
	end
	local part = Instance.new("Part")
	part.Name = "Puddle"
	part.Shape = Enum.PartType.Cylinder
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Glass
	part.Color = rgb(Wc.color)
	part.Reflectance = Wc.reflect
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "WetStreets"
		f.Parent = Workspace
		folder = f
	end
	puddles[i] = part
	return part
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function place(cam: Vector3, preset: string)
	local want = if WetStreets.wet > 0.15 then (Wc.puddles[preset] or Wc.puddles.medium) else 0
	local n = 0
	if want > 0 then
		local city = Workspace:FindFirstChild("City")
		local base = city and city:FindFirstChild("Base")
		if base then
			rayParams.FilterDescendantsInstances = { base }
			local cell, range = Wc.cell, Wc.range
			local cx0, cz0 = math.floor(cam.X / cell), math.floor(cam.Z / cell)
			local reach = math.ceil(range / cell)
			local spots = {}
			for dx = -reach, reach do
				for dz = -reach, reach do
					local cx, cz = cx0 + dx, cz0 + dz
					local ox, oz, d, turn = WeatherPlan.puddle(W, cx, cz)
					if ox and oz and d and turn then
						local x, z = (cx + ox) * cell, (cz + oz) * cell
						local d2 = (x - cam.X) ^ 2 + (z - cam.Z) ^ 2
						if d2 <= range * range then
							table.insert(spots, { x = x, z = z, d = d, turn = turn, d2 = d2 })
						end
					end
				end
			end
			table.sort(spots, function(a, b)
				return a.d2 < b.d2
			end)
			local grow = math.clamp((WetStreets.wet - 0.15) / 0.5, 0, 1)
			for _, s in spots do
				if n >= want then
					break
				end
				local hit =
					Workspace:Raycast(Vector3.new(s.x, cam.Y + 200, s.z), Vector3.new(0, -600, 0), rayParams)
				if hit and hit.Instance.Material == Enum.Material.Asphalt and hit.Normal.Y > 0.95 then
					n += 1
					local p = puddleFor(n)
					local d = s.d * (0.4 + 0.6 * grow)
					p.Size = Vector3.new(0.06, d, d * 0.7)
					p.CFrame = CFrame.new(hit.Position + Vector3.new(0, 0.04, 0))
						* CFrame.Angles(0, s.turn, 0)
						* CFrame.Angles(0, 0, math.pi / 2)
					p.Transparency = 0.25 + 0.5 * (1 - grow)
					p.Parent = folder
				end
			end
		end
	end
	for i = n + 1, #puddles do
		puddles[i].Parent = nil
	end
end

function WetStreets.step(rain: number, cam: Vector3, preset: string, dt: number)
	if not (Wc and W.on) then
		return
	end
	-- never fully dry (tone pass, Config.Weather.wet.base): the rain soaks from there and the sun dries back to it
	local wet = math.max(WeatherPlan.wetness(W, WetStreets.wet, rain, dt), Wc.base or 0)
	WetStreets.wet = wet
	if wet <= 0 and shown <= 0 then
		return
	end
	scanAcc += dt
	if scanAcc >= 5 then
		scanAcc = 0
		scan()
	end
	-- the roads in steps of 1/50 (a property write per road only when the look really moved)
	local q = math.floor(wet * 50 + 0.5) / 50
	if q ~= shown then
		shown = q
		apply(q)
	end
	placeAcc += dt
	if placeAcc >= Wc.every then
		placeAcc = 0
		place(cam, preset)
	end
end

return WetStreets
