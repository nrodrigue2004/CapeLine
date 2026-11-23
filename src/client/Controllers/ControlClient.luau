-- ControlClient: this device's copy of map control (Everything Left 490; ControlService, Config.Control). `state` is
-- the last ControlState: the points (where, holder 0/1/2, progress -100..100, contested) and each region's holder this
-- week. Fx.ControlFx draws the rings, the Radar marks the points.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local ControlClient = {}

ControlClient.Changed = Signal.new()
ControlClient.state = nil :: { [string]: any }?

local C = Config.Control

-- A holder code's colour (0 nobody, 1 the Vigil, 2 the Syndicate)
function ControlClient.color(o: number?): Color3
	local c = if o == 1 then C.colors.vigil elseif o == 2 then C.colors.syndicate else C.colors.none
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- Each point with its name and region from the config (in the server's order)
function ControlClient.points(): { { [string]: any } }
	local st = ControlClient.state
	local out = {}
	if not st or type(st.points) ~= "table" then
		return out
	end
	local i = 0
	for r, region in C.regions do
		for _, def in region.points do
			i += 1
			local p = st.points[i]
			if type(p) == "table" then
				table.insert(out, {
					id = i,
					name = def.name,
					region = r,
					regionName = region.name,
					x = p.x,
					y = p.y,
					z = p.z,
					o = p.o or 0,
					p = p.p or 0,
					c = p.c == true,
				})
			end
		end
	end
	return out
end

function ControlClient.init()
	if not C.on then
		return
	end
	Net.listen("ControlState", function(d)
		if type(d) ~= "table" or type(d.points) ~= "table" then
			return
		end
		ControlClient.state = d
		ControlClient.Changed:Fire()
	end)
end

return ControlClient
