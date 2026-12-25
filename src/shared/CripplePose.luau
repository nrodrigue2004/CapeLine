--!strict
-- CripplePose: how a torn robot moves (nate's overhaul doc 3D, 2026-12-25: "damaged robots keep coming"). Pure data for the
-- device: a crawl on its arms with no legs, a hop on one, a blind grope with no head, a kick with no arms, and the push
-- back up after a knock-down. LimbRules.gait picks which.
-- body(): what the whole body does, added to where it stands: dy (studs), pitch, roll (degrees)
-- joints(): each R15 joint's turn in degrees { x, y, z }; x swings a limb forward (90 is straight out in front)

local CripplePose = {}

-- a crawler lies face down with its chest a little up; its body's middle ends this share of its height lower
CripplePose.LIE = 0.36
CripplePose.RISE = 0.7 -- s the push up takes on screen

function CripplePose.body(gait: string?, phase: number, t: number, height: number): (number, number, number)
	if gait == "crawl" then
		-- it drags itself: a heave with each pull
		return -height * CripplePose.LIE + math.abs(math.sin(phase)) * height * 0.03, -76, math.sin(phase) * 7
	elseif gait == "hop" then
		return math.abs(math.sin(phase)) * height * 0.09, -7, math.sin(phase * 0.5) * 5
	elseif gait == "blind" then
		return 0, math.sin(t * 1.9) * 5, math.sin(t * 2.7 + 1) * 8
	elseif gait == "kick" then
		return 0, -9, 0
	end
	return 0, 0, 0
end

-- Getting up from flat on its back, u 0..1
function CripplePose.rise(u: number, height: number): (number, number)
	u = math.clamp(u, 0, 1)
	local lie = 1 - u * u * (3 - 2 * u)
	return -height * 0.4 * lie, 85 * lie
end

-- acting: it is striking now. mask: LimbRules bits (which side it still has). Writes into out and returns it
function CripplePose.joints(
	gait: string?,
	phase: number,
	t: number,
	mask: number,
	acting: boolean,
	out: { [string]: { number } }?
): { [string]: { number } }
	local o: { [string]: { number } } = out or {}
	table.clear(o)
	if gait == "crawl" then
		local s = math.sin(phase)
		o.Neck = { 38, 0, 0 }
		o.Waist = { 10, s * 9, 0 }
		for _, side in { -1, 1 } do
			local name = if side < 0 then "Left" else "Right"
			local pull = s * side
			if acting then
				o[name .. "Shoulder"] = { 172, 0, side * 6 }
				o[name .. "Elbow"] = { 4, 0, 0 }
			else
				o[name .. "Shoulder"] = { 128 + 40 * pull, 0, side * (14 - 8 * pull) }
				o[name .. "Elbow"] = { 30 + 38 * math.max(0, -pull), 0, 0 }
			end
		end
	elseif gait == "hop" then
		local bend = 1 - math.abs(math.sin(phase))
		local leg = if bit32.band(mask, 8) ~= 0 then "Right" else "Left"
		o.Waist = { -6, 0, 0 }
		o[leg .. "Hip"] = { 14 * bend, 0, 0 }
		o[leg .. "Knee"] = { -30 * bend, 0, 0 }
		if not acting then
			o.LeftShoulder = { 10, 0, -38 - 14 * bend }
			o.RightShoulder = { 10, 0, 38 + 14 * bend }
		end
	elseif gait == "blind" then
		-- arms out, feeling for you
		for _, side in { -1, 1 } do
			local name = if side < 0 then "Left" else "Right"
			local sway = math.sin(t * 2.3 + side)
			if acting then
				o[name .. "Shoulder"] = { 95 + 55 * math.sin(t * 13 + side), side * -20, 0 }
				o[name .. "Elbow"] = { 10, 0, 0 }
			else
				o[name .. "Shoulder"] = { 82 + 12 * sway, 0, side * (10 + 12 * math.sin(t * 1.7)) }
				o[name .. "Elbow"] = { 14 + 10 * sway, 0, 0 }
			end
		end
		o.Waist = { -5, math.sin(t * 1.4) * 16, 0 }
	elseif gait == "kick" then
		if acting then
			o.Waist = { 24, 0, 0 }
			o.RightHip = { 96, 0, 0 }
			o.RightKnee = { -6, 0, 0 }
			o.LeftHip = { -12, 0, 0 }
			o.LeftKnee = { -14, 0, 0 }
		else
			o.Waist = { -12, 0, 0 }
		end
	end
	return o
end

return CripplePose
