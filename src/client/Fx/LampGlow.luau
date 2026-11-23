--!strict
-- LampGlow (EL 856, nate 2026-11-23: "the game still needs to be more cinematic... maybe the graphics/world"): the
-- street lamps nearest the camera pool warm light on the pavement from dusk to dawn (Lighting.ClockTime past `from` or before `to`). A
-- SpotLight on each picked lamp's bulb, pointing down, no shadows, faded in and out; `count` by preset
-- (Config.Life.lamps: Low none, the bulbs still glow under the bloom). Lights move between lamps only every
-- `every` seconds, nearest first. Client only, looks only.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FrameProf = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameProf"))

local Controllers = script.Parent.Parent.Controllers
local CityProps = require(Controllers.CityProps)
local QualityController = require(Controllers.QualityController)
local WorldClient = require(Controllers.WorldClient)

local LampGlow = {}

local L = Config.Life.lamps
local lights: { [Model]: SpotLight } = {}
local acc = math.huge

local function lightOn(m: Model): SpotLight?
	local have = lights[m]
	if have and have.Parent then
		return have
	end
	local bulb = m:FindFirstChild("Bulb")
	if not (bulb and bulb:IsA("BasePart")) then
		return nil
	end
	local s = Instance.new("SpotLight")
	s.Name = "LampGlow"
	s.Face = Enum.NormalId.Bottom
	s.Angle = L.angle
	s.Range = L.reach
	s.Color = Color3.fromRGB(L.color[1], L.color[2], L.color[3])
	s.Shadows = false
	s.Brightness = 0
	s.Parent = bulb
	lights[m] = s
	return s
end

local function step(dt: number)
	acc += dt
	local fadeStep = dt * L.brightness / L.fade
	-- by the sky's own clock (a story's held dusk lights them too): from dusk to dawn
	local h = Lighting.ClockTime
	local on = (WorldClient.clockStart ~= 0 or WorldClient.clockOverride ~= nil) and (h >= L.from or h < L.to)
	if acc >= L.every then
		acc = 0
		local cam = Workspace.CurrentCamera
		local want = if on and cam then (L.count[QualityController.name] or L.count.medium) else 0
		local keep: { [Model]: boolean } = {}
		if want > 0 and cam then
			for _, m in CityProps.nearBuilt("StreetLamp", cam.Focus.Position, L.range, want) do
				if lightOn(m) then
					keep[m] = true
				end
			end
		end
		for m, s in lights do
			if not keep[m] then
				s:SetAttribute("Out", true)
			else
				s:SetAttribute("Out", nil)
			end
		end
	end
	for m, s in lights do
		if not (s.Parent and m.Parent) then
			s:Destroy()
			lights[m] = nil
		elseif s:GetAttribute("Out") then
			s.Brightness = math.max(0, s.Brightness - fadeStep)
			if s.Brightness <= 0 then
				s:Destroy()
				lights[m] = nil
			end
		elseif s.Brightness < L.brightness then
			s.Brightness = math.min(L.brightness, s.Brightness + fadeStep)
		end
	end
end

function LampGlow.init()
	RunService.Heartbeat:Connect(FrameProf.wrap("LampGlow", step))
end

return LampGlow
