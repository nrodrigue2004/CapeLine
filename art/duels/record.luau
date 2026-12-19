-- gaps129 (2026-12-19): records seeded rival fights for the mobility previews (art/duels/rivals.py draws them).
-- lune run art/duels/record.luau [out.json]  (default /tmp/capeline_rivals.json)
-- One rival of each mobility pick fights the scripted hero (tests/gaps129_world.luau: it fights, runs off, stands on
-- a roof, flies) on the small test city; a hero's knockback is thrown in once so the recovery shows. Every 0.1 s:
-- the rival's and the hero's spots and the move the rival is on (close, chase, escape, flank, aerial, recover).

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Config = require("../../src/config")
local EnemySim = require("../../src/shared/EnemySim")
local World = require("../../tests/gaps129_world")

local out = process.args[1] or "/tmp/capeline_rivals.json"

local PICKS = {
	{ id = "Hexfrost", from = 0, to = 58, knock = 9 },
	{ id = "Gutterstorm", from = 0, to = 46, knock = 8 },
	{ id = "Cinderjaw", from = 0, to = 46, knock = 12 },
	{ id = "Razorwake", from = 0, to = 46, knock = 10 },
	{ id = "Undertow", from = 0, to = 46, knock = 11 },
	{ id = "Dawnstrike", from = 0, to = 58, knock = 7 },
}

local result = { blocks = World.blocks(), fights = {} }
for _, p in PICKS do
	local knocked = false
	local track, events, e = World.fight(Config, p.id, p.to, {
		tick = function(t: number, sim: any, e: any, hero: any)
			if not knocked and t >= p.knock and not (e.duel and e.duel.hop) then
				-- the hero's heavy hit throws it back (a launch, like any robot's)
				knocked = true
				local dx, dz = e.x - hero.x, e.z - hero.z
				EnemySim.launch(sim, e.id, dx, dz, 36, 14, 50, 1)
				e.duel.knockMark = t
			end
			-- hurt badly for a few seconds (so it gets away with its pick), then back to fighting health
			if t >= p.knock + 7 and t < p.knock + 7 + 1 / 30 then
				e.health = e.maxHealth * 0.15
			elseif t >= p.knock + 12 and t < p.knock + 12 + 1 / 30 then
				e.health = e.maxHealth
			end
		end,
	})
	local row = Config.Rivals.roster[p.id]
	local rows = {}
	for _, s in track do
		if s.t >= p.from then
			table.insert(rows, {
				math.floor(s.t * 100) / 100,
				math.floor(s.x * 10) / 10,
				math.floor(s.y * 10) / 10,
				math.floor(s.z * 10) / 10,
				math.floor(s.floor * 10) / 10,
				math.floor(s.hx * 10) / 10,
				math.floor(s.hy * 10) / 10,
				math.floor(s.hz * 10) / 10,
				s.hop or "",
				s.kind or "",
			})
		end
	end
	local evs = {}
	for _, ev in events do
		if ev.k == "travel" and (ev.stage == 2 or ev.stage == 3) then
			table.insert(evs, {
				k = "travel",
				t = ev.at,
				stage = ev.stage,
				kind = ev.kind,
				x = ev.x,
				y = ev.y,
				z = ev.z,
				tx = ev.tx,
				ty = ev.ty,
				tz = ev.tz,
				ax = ev.ax,
				ay = ev.ay,
				az = ev.az,
			})
		elseif ev.k == "warn" and ev.arc == nil and (ev.r or 0) <= 24 then -- (a landing ring, not a lane or a super)
			table.insert(evs, { k = "warn", t = ev.at, x = ev.x, y = ev.y, z = ev.z, r = ev.r })
		elseif ev.k == "hit" and ev.hero == 1 then
			table.insert(evs, { k = "hit", t = ev.at })
		end
	end
	table.insert(result.fights, {
		id = p.id,
		name = row.name,
		title = row.title,
		path = row.path,
		pick = e.duel and e.duel.pick or row.mob,
		pers = row.pers,
		knock = p.knock,
		rows = rows,
		events = evs,
		half = if e.ai == "flyer" then 0 else EnemySim.halfHeight(e.cfg),
	})
end
fs.writeFile(out, serde.encode("json", result))
print("wrote " .. out)
