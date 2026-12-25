-- travel_sim: a bot of each mobility pick crossing the city, moved frame by frame by the game's own pure moves
-- (MoveMath, SwingMath, ClimbMath) with the travel momentum (Shared.Momentum), the way MoveController plays them. Used by
-- tests/overhaul_mobility_test.luau for the comparison between the picks, the swing's climbs and the server's speed
-- check. Pure: no Roblox. (The mobility rework, 2026-12-25)
local SwingMath = require("../src/shared/SwingMath")
local MoveMath = require("../src/shared/MoveMath")
local MoveRanks = require("../src/shared/MoveRanks")
local ClimbMath = require("../src/shared/ClimbMath")
local Momentum = require("../src/shared/Momentum")

export type Sample = {
	t: number,
	x: number,
	y: number,
	z: number,
	speed: number,
	flat: number,
	mode: string,
	k: number,
}
export type Result = {
	path: { Sample },
	time: number?, -- when it got there (nil: not inside `most` s)
	lines: number,
	air: number, -- lines that grabbed the air
	top: number,
	high: number,
	bumps: number,
}

local len2, len3 = MoveMath.len2, MoveMath.len3
local DT = 1 / 60

-- o: pick, rank, boxes (the towers), ground, start {x, y, z}, goal (studs along +z), climb (a height to reach instead),
-- skill (the arc phases a swinger lets go at, in turn), pull (the swinger pulls the line every nth swing), look (the
-- camera's look Y), dive (the flyer dives and climbs), fight (function(t): is it in a fight then), most (seconds)
return function(Config: any, o: any): Result
	local base = MoveRanks.config(Config.Move, o.pick, o.rank or 0)
	local st = Momentum.new()
	local g0 = o.ground or 0
	local cast = SwingMath.boxCast(o.boxes or {}, g0)
	local px, py, pz = o.start[1], o.start[2], o.start[3]
	local vx, vy, vz = 0, 0, base.run.speed
	local out: Result = { path = {}, time = nil, lines = 0, air = 0, top = 0, high = py, bumps = 0 }
	local stamina = base.stamina.max
	local sprint, baseRun = base.run.speed, base.run.speed
	local mode = "ground"
	local t = 0
	local stand = 3
	local diving = false
	-- the swing
	local qx, qy, qz, len = 0, 0, 0, 0
	local releasedAt, letAt, nth, pulled = -9, 0.55, 0, false
	-- the acrobat
	local jumps, jumpAt = 0, 0
	local function floor(x: number, z: number, y: number): number
		local _, hy = cast(x, y, z, 0, -(y - g0) - 1, 0)
		return hy or g0
	end
	local function M(): any
		return Momentum.config(base, o.pick, Momentum.level(base, st.k))
	end
	while t < (o.most or 90) do
		local fight = if o.fight then o.fight(t) else false
		local cfg = M()
		local row = base.mobility[o.pick].travel
		local speed = len3(vx, vy, vz)
		local ground = floor(px, pz, py)
		local going, most, rate = true, nil :: number?, row.rate
		if o.pick == "flight" then
			mode = "fly"
			local wy = o.look or 0
			if o.dive then
				-- a flyer riding the dive: up for a while, then down again
				if py < 60 then
					diving = false
				elseif py > 190 then
					diving = true
				end
				wy = if diving then -0.4 else 0.22
			end
			local wl = math.sqrt(1 + wy * wy)
			local on
			vx, vy, vz, on = MoveMath.flightStep(cfg, vx, vy, vz, py, stamina, {
				wishX = 0,
				wishY = wy / wl,
				wishZ = 1 / wl,
				vertical = 0,
				boost = true,
				omni = true,
				forward = 1,
				surge = st.surge,
			}, DT)
			if not fight then
				Momentum.addSurge(base, st, Momentum.diveGain(base, vx, vy, vz) * DT)
			end
			stamina = MoveMath.staminaStep(cfg, stamina, false, on, DT, 1)
			going = true
		elseif o.pick == "speed" then
			sprint = MoveMath.sprintStep(cfg, sprint, true, DT)
			vx, vy, vz = 0, 0, sprint
		elseif o.pick == "leap" then
			if mode == "ground" then
				if t >= 0.25 then -- the first leap's crouch
					vx, vy, vz = MoveMath.leapBound(cfg, vx, vz, 0, 1)
					mode = "air"
				end
			else
				vx, vy, vz = MoveMath.airStep(cfg, vx, vy, vz, DT)
				if py <= ground + stand and vy <= 0 then
					if not fight then
						Momentum.trick(st, row.grow)
					end
					vx, vy, vz = MoveMath.leapBound(M(), vx, vz, 0, 1)
				end
			end
		elseif o.pick == "acrobat" then
			most = if st.chain > 0 then nil else row.ground
			if mode == "ground" then
				baseRun = ClimbMath.sprintStep(cfg, baseRun, true, DT)
				local run = cfg.mobility.acrobat.run
					+ (baseRun - cfg.run.speed) * cfg.mobility.acrobat.sprintGain
				vx, vy, vz = 0, 0, run
				if t - jumpAt > 0.35 then
					vx, vy, vz = MoveMath.acroSpring(cfg, vx, vz, 0, 1, run)
					mode, jumps, jumpAt = "air", 0, t
					if not fight then
						Momentum.trick(st, row.trick, row.chain)
					end
				end
			else
				vx, vy, vz = MoveMath.airStep(cfg, vx, vy, vz, DT)
				local A = cfg.mobility.acrobat.air
				vx, vz = MoveMath.airSteer(vx, vz, 0, 1, A.accel, A.max, DT)
				if vy < -10 and jumps < MoveMath.airJumps(cfg, 1) then
					jumps += 1
					vx, vy, vz = MoveMath.acroJump(cfg, vx, vz, 0, 1)
					if not fight then
						Momentum.trick(st, row.trick, row.chain)
					end
				elseif py <= ground + stand and vy <= 0 then
					mode, vy, jumpAt = "ground", 0, t
				end
			end
		else -- swing
			local sw = cfg.mobility.swing
			local look = o.look or 0
			if mode == "ground" then
				vx, vy, vz = 0, base.mobility.swing.groundPop, base.run.speed
				mode, releasedAt = "air", -9
			end
			if mode == "air" then
				vx, vy, vz = MoveMath.airStep(cfg, vx, vy, vz, DT)
				if
					(
						SwingMath.refire(cfg, vy, SwingMath.highness(cfg, py - ground, look))
						and vy < 0
						and t - releasedAt >= sw.rearm
					) or releasedAt < 0
				then
					releasedAt = 0
					-- the next line: under a pivot made for the speed, held by a building when one is there
					local flat = len2(vx, vz)
					local under = floor(px, pz + flat * 0.4, py)
					local x, y, z, l = SwingMath.plan(
						cfg,
						px,
						py,
						pz,
						0,
						1,
						len3(vx, vy, vz),
						look,
						math.max(ground, under),
						SwingMath.highness(cfg, py - ground, look)
					)
					local a = SwingMath.findAnchor(
						cfg,
						px,
						py,
						pz,
						0,
						math.max(look, 0.1),
						1,
						vx,
						vz,
						SwingMath.range(base, 1),
						cast
					)
					out.lines += 1
					if a and SwingMath.takes(cfg, py, a.y, y) then
						qx, qy, qz, len = x, y, z, l
					else
						local s, sl = SwingMath.skyAnchor(cfg, px, py, pz, x, y, z, cast)
						if s then
							qx, qy, qz, len = s.x, s.y, s.z, sl
							out.air += 1
						end
					end
					nth += 1
					local skill = o.skill or { 0.55 }
					letAt = skill[(nth - 1) % #skill + 1]
					pulled = false
					mode = "swing"
				end
			else
				local nx, ny, nz
				nx, ny, nz, vx, vy, vz, len = SwingMath.step(
					cfg,
					px,
					py,
					pz,
					vx,
					vy,
					vz,
					qx,
					qy,
					qz,
					len,
					len,
					0,
					1,
					DT,
					true,
					st.surge
				)
				local ph = SwingMath.phase(nx, ny, nz, qx, qy, qz, vy, vx, vz)
				if o.pull and not pulled and nth % o.pull == 0 and ph > -0.2 then
					pulled = true
					local add
					vx, vy, vz, add = SwingMath.yank(cfg, vx, vy, vz, look)
					Momentum.addSurge(base, st, add)
				end
				px, py, pz = nx, ny, nz
				if (vy > 0 and ph >= letAt) or SwingMath.atTop(cfg, ny, qy, vy, ph) then
					local grade
					vx, vy, vz, _, grade = SwingMath.release(
						cfg,
						vx,
						vy,
						vz,
						ph,
						look,
						SwingMath.highness(cfg, ny - ground, look)
					)
					if not fight then
						Momentum.trick(st, row.chain[grade])
					end
					mode, releasedAt = "air", t
				end
			end
		end
		if fight and o.pick ~= "flight" and o.pick ~= "speed" then
			vx, vz = Momentum.fightDrag(vx, vz, MoveMath.speedCap(cfg, { [o.pick] = true }, true))
		end
		if mode ~= "swing" then
			px, py, pz = px + vx * DT, py + vy * DT, pz + vz * DT
		end
		if py < floor(px, pz, math.max(py, ground) + 1) + stand then
			py = floor(px, pz, math.max(py, ground) + 1) + stand
		end
		t += DT
		Momentum.step(base, st, len3(vx, vy, vz), going, fight, rate, most, DT)
		speed = len3(vx, vy, vz)
		out.top = math.max(out.top, speed)
		out.high = math.max(out.high, py)
		table.insert(
			out.path,
			{ t = t, x = px, y = py, z = pz, speed = speed, flat = len2(vx, vz), mode = mode, k = st.k }
		)
		if (o.climb and py >= o.climb) or (o.goal and pz - o.start[3] >= o.goal) then
			out.time = t
			break
		end
	end
	return out
end
