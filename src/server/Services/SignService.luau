-- SignService: drop a billboard on a crowd (2026-12-25, nate's overhaul doc 3D: "City as a weapon: ... drop a billboard on a
-- crowd"; Config.Brawl.drop). The city's roof billboards stand on two posts: a strong enough hit beside one (a power, a
-- thrown car, a robot put through the parapet) breaks them. It creaks and tips out over the street side for `time` s with
-- its shadow growing under it, then lands: a heavy blow on every robot under it, credited to the hero who broke it, a
-- crater and dust. The board itself goes from its roof on every device (its parts are hidden, their words too) and the
-- devices drop a copy (BrawlFx "sign"); it is back after `respawn` s once nobody is near.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PerfMonitor = require(script.Parent.PerfMonitor)
local SignDrop = require(Shared:WaitForChild("SignDrop"))

local BrawlKit = require(script.Parent.BrawlKit)
local BuildingService = require(script.Parent.BuildingService)
local CityBuilder = require(script.Parent.CityBuilder)
local CombatService = require(script.Parent.CombatService)
local CraterService = require(script.Parent.CraterService)
local EnemyService = require(script.Parent.EnemyService)
local HeroService = require(script.Parent.HeroService)

local SignService = {}

local D = Config.Brawl.drop

type Sign = SignDrop.Sign & {
	parts: { [BasePart]: { t: number, c: boolean, q: boolean } }?,
	downAt: number?,
}
local signs: { Sign } = {}
SignService.signs = signs

-- The parts of a board and its posts, in the world now
local function partsOf(s: Sign): { BasePart }
	local out = {}
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	local city = Workspace:FindFirstChild("City")
	op.FilterDescendantsInstances = { city or Workspace }
	local cf = CFrame.new(s.x, s.y - 2, s.z)
	for _, p in Workspace:GetPartBoundsInBox(cf, Vector3.new(s.w + 1, s.h + 9, 5), op) do
		-- (only what belongs to the board: never the roof under it or a wall behind)
		if p.Size.Y <= 17 and p.Position.Y > s.base and math.min(p.Size.X, p.Size.Z) < 4 then
			table.insert(out, p)
		end
	end
	return out
end

local function hide(s: Sign)
	local kept = {}
	for _, p in partsOf(s) do
		kept[p] = { t = p.Transparency, c = p.CanCollide, q = p.CanQuery }
		p.Transparency = 1
		p.CanCollide = false
		p.CanQuery = false
		for _, g in p:GetChildren() do
			if g:IsA("SurfaceGui") then
				g.Enabled = false
			end
		end
	end
	s.parts = kept
end

local function show(s: Sign)
	for p, k in s.parts or {} do
		if p.Parent then
			p.Transparency, p.CanCollide, p.CanQuery = k.t, k.c, k.q
			for _, g in p:GetChildren() do
				if g:IsA("SurfaceGui") then
					g.Enabled = true
				end
			end
		end
	end
	s.parts = nil
	s.downAt = nil
	s.down = nil
end

function SignService.drop(s: Sign, hero: any)
	s.down = true
	s.downAt = os.clock()
	local fx, fz, fy = SignDrop.landing(s, function(x: number, z: number): number
		return EnemyService.heightAt(x, z, s.base)
	end)
	local to = Vector3.new(fx, fy, fz)
	BrawlKit.near(Vector3.new(s.x, s.y, s.z), EnemyService.soloKey(hero), {
		k = "sign",
		x = s.x,
		y = s.y,
		z = s.z,
		w = s.w,
		h = s.h,
		nx = s.nx,
		nz = s.nz,
		tx = to.X,
		ty = to.Y,
		tz = to.Z,
		t = D.time,
	})
	-- (the devices copy its parts first)
	task.delay(0.12, hide, s)
	CombatService.after(D.time, function()
		if HeroService.byId(hero.id) ~= hero then
			return
		end
		CombatService.strikeArea(hero, to, D.radius, D.coeff, D.knock, nil, nil, true)
		CraterService.blast(to, D.radius * 0.6, D.struct, hero.phase)
	end)
end

-- A blast of `dmg` at `at`: the nearest standing board whose posts are in its reach comes down (one a blast)
function SignService.hit(hero: any, at: Vector3, radius: number, dmg: number)
	if hero.phase ~= nil or hero.scene ~= nil then
		return
	end
	local s = SignDrop.hit(D, signs, at.X, at.Y, at.Z, radius, dmg)
	if s then
		SignService.drop(s :: Sign, hero)
	end
end

function SignService.init()
	for _, s in SignDrop.find(CityBuilder.world.hubBoxes, D.max) do
		table.insert(signs, s :: Sign)
	end
	CombatService.structHook = SignService.hit
	-- a board whose building went down is down with it
	BuildingService.Fell:Connect(function(b: any)
		for _, s in signs do
			if math.abs(s.x - b.x) < b.sx / 2 + 1 and math.abs(s.z - b.z) < b.sz / 2 + 1 then
				s.bid = b.id
			end
		end
	end)
	PerfMonitor.watch("signsDown", function()
		local n = 0
		for _, s in signs do
			if s.down then
				n += 1
			end
		end
		return n
	end)
	task.spawn(function()
		while true do
			task.wait(3)
			local now = os.clock()
			for _, s in signs do
				if s.downAt and now - s.downAt > D.respawn then
					local near = false
					for _, h in HeroService.all() do
						local p = HeroService.position(h)
						if p and (p - Vector3.new(s.x, s.y, s.z)).Magnitude < 90 then
							near = true
							break
						end
					end
					if not near and (not s.bid or BuildingService.state(s.bid) == 0) then
						show(s)
					end
				end
			end
		end
	end)
end

return SignService
