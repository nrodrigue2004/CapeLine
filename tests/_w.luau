local Config = require("../src/config")
local WorldMap = require("../src/shared/WorldMap")
local HL = require("../src/shared/HangoutLayout")
local w = WorldMap.build(Config, 202647)
for _, id in Config.Hangouts.order do
	local b = HL.building(Config, w, id)
	local d = HL.door(Config, w, id)
	local r = HL.room(Config, id)
	local n = 0
	for _ in r.spots do
		n += 1
	end
	print(
		id,
		b and string.format("b %.0f %.0f h%.0f", b.x, b.z, b.h or (b.top - b.base)) or "-",
		d and string.format("door %.0f %.0f %d %d", d.x, d.z, d.fx, d.fz) or "NODOOR",
		#r.boxes,
		n,
		#r.props,
		#r.lights
	)
end
