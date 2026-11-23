--!strict
-- PadScheme: the controller scheme's rules (console lane, Everything Left 890, 2026-11-23; Config.Input). Pure, so
-- Lune tests it.
-- * platform(str, img): "ps" or "xbox" from what UserInputService says ButtonA is (GetStringForKeyCode gives
--   "ButtonCross" on a PlayStation pad; GetImageForKeyCode an image path naming the pad).
-- * glyph(Config, button, platform): a button's name on that pad ("A" / "✕", "LB" / "L1").
-- * hint(Config, action, platform) and hints(Config, platform): what a prompt shows for an action ("RS hold",
--   "VIEW+A"), from the play, hold, quick, via and situational layers. moveKeys(Config, platform): the move cards'
--   words for a pad (Config.Move.moveKeys.gamepad with each button named for that pad). translate(Config, text,
--   platform): an Xbox button word in a text to the pad's own.
-- * where(Config, action): every binding of an action, and conflicts(Config): two actions on one button in one
--   layer, a hold button also in the play layer, a quick button that is the modifier: the empty list when sound.
-- * tenFootFit(Config, w, h, minW, minH, maxW, maxH, k): a fitted panel's size and UIScale on a TV.
-- * assistAngle(Config, isPlayer, on), friction(Config, angle, on) and camTurn(Config, x, y, speed, friction, dt):
--   the light aim assist and the right stick's camera speed.

local PadScheme = {}

-- What UserInputService reports for ButtonA: a PlayStation pad's Cross, or anything else (Xbox and generic pads)
function PadScheme.platform(str: string?, img: string?): string
	local s = string.lower((str or "") .. " " .. (img or ""))
	if
		string.find(s, "cross", 1, true)
		or string.find(s, "playstation", 1, true)
		or string.find(s, "ps4", 1, true)
	then
		return "ps"
	end
	if string.find(s, "ps5", 1, true) or string.find(s, "dualsense", 1, true) then
		return "ps"
	end
	return "xbox"
end

function PadScheme.glyph(Config: any, button: string, platform: string?): string
	local G = Config.Input.glyphs
	local set = G[platform or "xbox"] or G.xbox
	return set[button] or G.xbox[button] or button
end

-- Every binding of an action: { layer, button } rows (layer: play, also, hold, tap, quick, flick, via, situational;
-- prefer and situationalHold: a situational hold, prefer when its hint wins)
function PadScheme.where(Config: any, action: string): { { layer: string, button: string } }
	local P = Config.Input.pad
	local out = {}
	for button, a in P.play do
		if a == action then
			table.insert(out, { layer = "play", button = button })
		end
	end
	for button, a in P.also do
		if a == action then
			table.insert(out, { layer = "also", button = button })
		end
	end
	for button, h in P.holds do
		if h.tap == action then
			table.insert(out, { layer = "tap", button = button })
		end
		if h.hold == action then
			table.insert(out, { layer = "hold", button = button })
		end
	end
	for button, a in P.quick do
		if a == action then
			table.insert(out, { layer = "quick", button = button })
		end
	end
	for button, a in P.flick do
		if a == action then
			table.insert(out, { layer = "flick", button = button })
		end
	end
	if P.via[action] then
		table.insert(out, { layer = "via", button = P.via[action] })
	end
	for _, s in P.situational do
		if s.action == action then
			table.insert(out, {
				layer = if s.prefer then "prefer" elseif s.hold then "situationalHold" else "situational",
				button = s.button,
			})
		end
	end
	return out
end

-- the order a hint prefers its bindings in (the play layer first: what the HUD buttons show)
local RANK = {
	prefer = 0,
	situationalHold = 6,
	play = 1,
	tap = 2,
	hold = 3,
	flick = 4,
	quick = 5,
	situational = 6,
	also = 7,
	via = 8,
}

function PadScheme.hint(Config: any, action: string, platform: string?): string?
	local rows = PadScheme.where(Config, action)
	table.sort(rows, function(a, b)
		return RANK[a.layer] < RANK[b.layer]
	end)
	local r = rows[1]
	if not r then
		return nil
	end
	local G = Config.Input.glyphs
	if r.layer == "via" then
		return PadScheme.hint(Config, r.button, platform)
	elseif r.layer == "hold" or r.layer == "prefer" or r.layer == "situationalHold" then
		return PadScheme.glyph(Config, r.button, platform) .. G.hold
	elseif r.layer == "quick" then
		return PadScheme.glyph(Config, Config.Input.pad.mod, platform)
			.. G.join
			.. PadScheme.glyph(Config, r.button, platform)
	elseif r.layer == "flick" then
		return PadScheme.glyph(Config, r.button, platform)
	end
	return PadScheme.glyph(Config, r.button, platform)
end

-- The hint for every action in Config.Input.actions (plus anything else bound)
function PadScheme.hints(Config: any, platform: string?): { [string]: string }
	local out: { [string]: string } = {}
	for _, a in Config.Input.actions do
		local h = PadScheme.hint(Config, a.id, platform)
		if h then
			out[a.id] = h
		end
	end
	return out
end

-- An Xbox button word in a text (whole words only: "press LT") as the pad's own
function PadScheme.translate(Config: any, text: string, platform: string?): string
	if (platform or "xbox") == "xbox" then
		return text
	end
	local G = Config.Input.glyphs
	local back: { [string]: string } = {}
	for button, word in G.xbox do
		back[word] = PadScheme.glyph(Config, button, platform)
	end
	return (
		string.gsub(text, "%f[%w]([%u][%u%-]*)%f[^%w%-]", function(w: string): string
			return back[w] or w
		end)
	)
end

-- The move cards' words for a pad (Config.Move.moveKeys.gamepad named for this pad)
function PadScheme.moveKeys(Config: any, platform: string?): { [string]: string }
	local out: { [string]: string } = {}
	for k, words in Config.Move.moveKeys.gamepad do
		out[k] = PadScheme.translate(Config, words, platform)
	end
	return out
end

-- Two actions on one button in one layer, and the layers that may not share a button: the empty list when sound
function PadScheme.conflicts(Config: any): { string }
	local P = Config.Input.pad
	local out = {}
	-- (a Luau table key is unique, so within one map a button has one action; these are the cross-layer rules)
	for button in P.holds do
		if P.play[button] then
			table.insert(out, button .. " is a tap and hold button and in the play layer")
		end
		if P.quick[button] then
			table.insert(out, button .. " is a tap and hold button and in the quick layer")
		end
	end
	if P.quick[P.mod] then
		table.insert(out, "the quick layer's modifier " .. P.mod .. " has a quick action")
	end
	if P.play[P.mod] ~= "Menu" then
		table.insert(out, "a tap of the modifier " .. P.mod .. " is not Menu")
	end
	for button, a in P.also do
		if not P.play[button] then
			table.insert(out, button .. " fires " .. a .. " also, but has no play action")
		end
	end
	-- one action per button and context in the situational list
	local seen: { [string]: string } = {}
	for _, s in P.situational do
		local key = s.context .. "|" .. s.button
		if seen[key] and seen[key] ~= s.action then
			table.insert(out, s.context .. ": " .. s.button .. " is " .. seen[key] .. " and " .. s.action)
		end
		seen[key] = s.action
	end
	-- the quick layer and the play layer both reach every screen action at most once per layer
	local quickSeen: { [string]: string } = {}
	for button, a in P.quick do
		if quickSeen[a] then
			table.insert(out, a .. " is on " .. quickSeen[a] .. " and " .. button .. " in the quick layer")
		end
		quickSeen[a] = button
	end
	return out
end

-- The actions with no pad binding at all (the empty list when every action is reachable)
function PadScheme.unbound(Config: any, actions: { string }): { string }
	local out = {}
	for _, a in actions do
		if #PadScheme.where(Config, a) == 0 then
			table.insert(out, a)
		end
	end
	return out
end

-- A fitted panel on a TV: drawn at its design size times up to k (Config.Input.tenFoot.panel), never past the
-- screen less the TV-safe margin; returns its design width and height and the UIScale
function PadScheme.tenFootFit(
	Config: any,
	w: number,
	h: number,
	minW: number,
	minH: number,
	maxW: number,
	maxH: number,
	k: number?
): (number, number, number)
	local T = Config.Input.tenFoot
	local margin = math.max(Config.Ui.phone.panelMargin, T.safe * math.min(w, h))
	local aw, ah = w - 2 * margin, h - 2 * margin
	local s = math.min(k or T.panel, aw / minW, ah / minH)
	s = math.max(s, Config.Ui.phone.minPanelScale)
	local pw = math.clamp(aw / s, minW, maxW)
	local ph = math.clamp(ah / s, minH, maxH)
	return math.floor(pw), math.floor(ph), s
end

-- The TV-safe inset in pixels a side
function PadScheme.safeInset(Config: any, w: number, h: number): number
	return math.floor(Config.Input.tenFoot.safe * math.min(w, h))
end

-- How far off the crosshair (degrees) a pad's cast still picks a target: robots get the light assist (when on),
-- heroes only the mouse's slack (no edge in PvP)
function PadScheme.assistAngle(Config: any, isPlayer: boolean, on: boolean): number
	local A = Config.Input.assist
	if isPlayer then
		return A.playerAngle
	end
	return if on then A.angle else A.offAngle
end

-- The camera's speed share while a robot is `angle` degrees off the crosshair (1 when none is near, or it is off)
function PadScheme.friction(Config: any, angle: number?, on: boolean): number
	local A = Config.Input.assist
	if not on or angle == nil or angle >= A.frictionAngle then
		return 1
	end
	-- eased: full friction at the centre, none at the edge of the cone
	local t = math.clamp(angle / A.frictionAngle, 0, 1)
	return A.friction + (1 - A.friction) * t * t
end

-- The camera turn (yaw, pitch radians) to add to Roblox's own for the right stick at (x, y), the speed setting
-- (1 = Roblox's) and the friction share, over dt seconds. Under the dead zone: none.
function PadScheme.camTurn(
	Config: any,
	x: number,
	y: number,
	speed: number,
	friction: number,
	dt: number
): (number, number)
	local C = Config.Input.camera
	local m = math.sqrt(x * x + y * y)
	if m < C.dead then
		return 0, 0
	end
	local k = speed * friction - 1
	if math.abs(k) < 1e-3 then
		return 0, 0
	end
	-- the push past the dead zone, rescaled to 0..1
	local push = math.clamp((m - C.dead) / (1 - C.dead), 0, 1) / m
	return -x * push * C.yaw * k * dt, y * push * C.pitch * k * dt
end

return PadScheme
