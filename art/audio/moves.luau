-- moves.luau: writes art/audio/moves.json, the moves that get their own cast and hit recordings from
-- art/audio/build.py build_path_moves (EL 888, Lane B 2026-11-23): every path move (not the weapons' moves, not
-- the supers, which have their own S_ rows) with no hand-made row in Config.Audio.moves.
-- Run from the repo root: lune run art/audio/moves.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Config = require("../../src/config")
local MoveSounds = require("../../src/config/MoveSounds")

local out = {}
for id, a in Config.Abilities.list do
	local own = Config.Audio.moves[id] ~= nil and MoveSounds.moves[id] == nil
	if a.set ~= "Weapon" and a.slot ~= "super" and not own and Config.Audio.paths[a.set] then
		table.insert(out, { id = id, set = a.set, slot = a.slot, shape = a.shape })
	end
end
table.sort(out, function(a, b)
	return a.id < b.id
end)
fs.writeFile("art/audio/moves.json", serde.encode("json", out, true))
print("moves.luau: " .. #out .. " moves")
