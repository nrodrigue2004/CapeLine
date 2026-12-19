--!strict
-- CraneLifts (gaps132, nate: "make it easier to get up crane towers. like this is difficult for everyone except
-- flight to get up"): a lift at the foot of each tall climb that only Flight made easy, the Docks' three gantry
-- cranes (the cat sits on one) and Crane Tower's deck, so every hero rides straight up with one press (CraneLiftService:
-- a prompt at the foot, shown as the comic prompt card with the device's key). Pure, so Lune checks the spots.
-- * list(Config, world, towerTop): { name, foot = { x, y, z }, top = { x, y, z } } for every lift on this map;
--   towerTop is Crane Tower's deck point (MapSites.layout(...).points.top), nil leaves the tower out

local CraneLifts = {}

export type Lift = { name: string, foot: { number }, top: { number } }

function CraneLifts.list(
	_Config: any,
	world: any,
	towerTop: { number }?,
	ground: ((number, number) -> number)?
): { Lift }
	local out: { Lift } = {}
	local spots = world and world.spots or {}
	for k = 1, 9 do
		local f, t = spots["craneFoot" .. k], spots["craneTop" .. k]
		if not (f and t) then
			break
		end
		table.insert(out, { name = "Dock Crane", foot = { f.x, f.y, f.z }, top = { t.x, t.y, t.z } })
	end
	if towerTop then
		-- off the tower's +z face, out past the spiral's ledges (34 studs out, 18 wide) on open ground
		local x, z = towerTop[1], towerTop[3] + 50
		local y = if ground then ground(x, z) else 0
		table.insert(
			out,
			{ name = "Crane Tower", foot = { x, y, z }, top = { towerTop[1], towerTop[2], towerTop[3] } }
		)
	end
	return out
end

return CraneLifts
