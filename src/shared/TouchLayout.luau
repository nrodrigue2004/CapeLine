--!strict
-- TouchLayout: where the HUD's buttons go on any screen (overhaul plan step 8, the phone pass). Pure, so
-- Lune tests it. Screen numbers are in Roblox GUI pixels (points on phones) inside a ScreenGui's safe area.
-- * compact(w, h): a phone-sized screen (landscape height under Config.Ui.phone.compactBelow).
-- * stickZone(w, h, mode): the move stick's touch area as a box (Roblox's dynamic thumbstick on the left;
--   our own on the right for left-handed and one-hand play), so no button lands in it.
-- * clusterScale(Config, w, h, opts): the action cluster's size: as big as Config.Ui.phone wants on this
--   device times the player's Button size setting, but never bigger than fits under the top row.
-- * cluster(Config, w, h, opts): every action button's centre and size (mirrored for left-handed).
-- * dock(Config, items, lo, hi, w, h, fromLo): the top row of screen buttons, from one end by order; menu
--   items and the ones that do not fit go in the MENU drawer.
-- * hud(Config, w, h, opts): the display parts' boxes (status card, wallet, buffs, radar, tracker, squad
--   list) and the top row's span, phone or not, left-handed or not.
-- * panelScale(Config, w, h, designW, designH): the UIScale for a panel drawn at a design size, so it fits the
--   screen (text never shrinks under Config.Ui.phone.minPanelScale; the panel scrolls instead).

local TouchLayout = {}

export type Slot = { x: number, y: number, d: number, optional: boolean? }
export type Placed = { x: number, y: number, size: number }
export type Box = { x: number, y: number, w: number, h: number }

-- The action cluster at design size: each button's centre from the Basic button's centre (x left is
-- negative, y up is negative) and its diameter. Rings of 4 skills around the basic, the super outside them,
-- movement to the left, the rarer buttons (swap, gadget, Awaken, Down) at the edges. Catch (the opening's
-- verb) shares the super's spot (they never show together). Block (Hero MMO H1) is the shield above Fly and
-- Leap; a button named Block in the cluster takes it, and the cluster sizes for it only once it exists.
TouchLayout.SLOTS = {
	Basic = { x = 0, y = 0, d = 84 },
	Skill1 = { x = -126, y = 0, d = 60 },
	Skill2 = { x = -109, y = -63, d = 60 },
	Skill3 = { x = -63, y = -109, d = 60 },
	Skill4 = { x = 0, y = -126, d = 60 },
	Super = { x = -160, y = -160, d = 64 },
	Catch = { x = -160, y = -160, d = 84 },
	-- (polish pass 12) the rarer buttons 54 -> 55 and LOCK 50 -> 55 (moved 4 out and 6 down, clear of FLY): at a phone's
	-- fit (0.8) or the 80% Button size every cluster button is at least 44 px (LOCK was 40, the rest 43)
	Swap = { x = 0, y = -200, d = 55 },
	Awaken = { x = -74, y = -200, d = 55 },
	Leap = { x = -224, y = 0, d = 66 },
	Fly = { x = -224, y = -84, d = 58 },
	Gadget = { x = -304, y = -210, d = 55 }, -- H1 moved it up a column so Block sits above Fly
	Boost = { x = -304, y = -42, d = 58 },
	Down = { x = -304, y = -126, d = 55 },
	Block = { x = -224, y = -168, d = 58, optional = true }, -- H1: the shield above LEAP and FLY (spec)
	-- lock-on (nate's playtest 2026-11-19): LOCK in the gap between FLY and the skill ring (inside the cluster's
	-- extent, so nothing else moves or shrinks); shown while Settings hardLock is on
	Lock = { x = -172, y = -52, d = 55 },
} :: { [string]: Slot }

-- Pairs that share a spot on purpose
TouchLayout.SHARED = { Catch = "Super" }

-- The stamina dots ring the Boost button this far out (design pixels) and count as part of it
TouchLayout.RING = 10

-- The buttons players press most: these never shrink under Config.Ui.phone.minPrimary
TouchLayout.PRIMARY = { "Basic", "Skill1", "Skill2", "Skill3", "Skill4", "Super", "Leap", "Fly", "Boost" }

function TouchLayout.compact(Config: any, w: number, h: number): boolean
	return math.min(w, h) < Config.Ui.phone.compactBelow
end

-- The move stick's touch area. "default" is Roblox's dynamic thumbstick (the left 40%, the lower two
-- thirds); "left" and "oneHand" are InputController's own stick (the right 45%, the lower 60%).
function TouchLayout.stickZone(w: number, h: number, mode: string?): Box
	if mode == "left" or mode == "oneHand" then
		return { x = w * 0.55, y = h * 0.4, w = w * 0.45, h = h * 0.6 }
	end
	return { x = 0, y = h / 3, w = w * 0.4, h = h * 2 / 3 }
end

-- The cluster's extent at design size (left, top, right, bottom from the Basic centre), counting the
-- Boost ring and leaving out optional slots nobody uses
function TouchLayout.extent(present: { [string]: boolean }?): (number, number, number, number)
	local l, t, r, b = 0, 0, 0, 0
	for id, s in TouchLayout.SLOTS do
		if not s.optional or (present and present[id]) then
			local rad = s.d / 2 + (if id == "Boost" then TouchLayout.RING else 0)
			l = math.min(l, s.x - rad)
			t = math.min(t, s.y - rad)
			r = math.max(r, s.x + rad)
			b = math.max(b, s.y + rad)
		end
	end
	return l, t, r, b
end

-- The height the top row takes (its margin, its buttons and a gap under it)
function TouchLayout.topReserve(Config: any, w: number, h: number): number
	local P = Config.Ui.phone
	local row = if TouchLayout.compact(Config, w, h) then P.rowCompact else P.row
	return Config.Ui.safe + row + P.gap
end

export type ClusterOpts = {
	user: number?, -- the Button size setting (1 = 100%)
	touch: boolean?, -- touch draws full size; mouse and gamepad a little smaller
	leftHanded: boolean?,
	present: { [string]: boolean }?, -- optional slots in use (Block)
	boss: boolean?, -- (Lane C) the world boss bar is up: on a phone it takes the tracker's top
	stealth: boolean?, -- (Lane C) the stealth eye meter shows (a phone's tracker column gives it its top)
	fakeBoss: boolean?, -- (Lane C) the prologue's Skylance bar is up: the same spot
	bare: boolean?, -- gaps151: the phone's bare screen (Hud's 4-button layout is on)
}

function TouchLayout.clusterScale(Config: any, w: number, h: number, opts: ClusterOpts?): number
	local o: ClusterOpts = opts or {}
	local P = Config.Ui.phone
	local l, t, r, b = TouchLayout.extent(o.present)
	local m = Config.Ui.safe
	local fitH = (h - TouchLayout.topReserve(Config, w, h) - m) / (b - t)
	local fitW = (w * P.clusterWidth - m) / (r - l)
	local want = (if o.touch == false then P.desktopScale else 1) * (o.user or 1)
	if o.touch ~= false and TouchLayout.compact(Config, w, h) then
		-- gaps149: a phone draws the cluster smaller, never under the floor that keeps the primaries over
		-- minPrimary (a smaller Button size setting stops there too)
		want = math.max(want * (P.clusterPhone or 1), math.min(want, P.clusterPhoneFloor or 0))
	end
	return math.clamp(math.min(fitH, fitW, want, P.maxScale), P.minScale, P.maxScale)
end

-- Every slot placed on a w x h safe area: centre and diameter in pixels
function TouchLayout.cluster(
	Config: any,
	w: number,
	h: number,
	opts: ClusterOpts?
): ({ [string]: Placed }, number)
	local o: ClusterOpts = opts or {}
	local s = TouchLayout.clusterScale(Config, w, h, o)
	local m = Config.Ui.safe
	local _, _, r, b = TouchLayout.extent(o.present)
	-- the Basic centre: the cluster's right and bottom edges sit on the safe margin
	local cx = w - m - r * s
	local cy = h - m - b * s
	local out: { [string]: Placed } = {}
	for id, slot in TouchLayout.SLOTS do
		local x = cx + slot.x * s
		if o.leftHanded then
			x = w - x
		end
		out[id] = { x = x, y = cy + slot.y * s, size = slot.d * s }
	end
	return out, s
end

-- The cluster's bounding box on screen
function TouchLayout.clusterBox(Config: any, w: number, h: number, opts: ClusterOpts?): Box
	local o: ClusterOpts = opts or {}
	local placed, s = TouchLayout.cluster(Config, w, h, o)
	local l, t, r, b = TouchLayout.extent(o.present)
	local basic = placed.Basic
	local x0 = basic.x + l * s
	local x1 = basic.x + r * s
	if o.leftHanded then
		x0, x1 = basic.x - r * s, basic.x - l * s
	end
	return { x = x0, y = basic.y + t * s, w = x1 - x0, h = (b - t) * s }
end

-- A button's width in the top row for its label at row height
function TouchLayout.labelWidth(Config: any, text: string, row: number): number
	local P = Config.Ui.phone
	local n = utf8.len(text) or #text
	return math.max(row, math.floor(n * row * P.glyph + P.padX + 0.5))
end

-- menu: the item lives in the MENU drawer whatever the room (the declutter pass, nate's playtest 2026-11-19:
-- "wayyy too much on screen, especially the bar at the top with buttons")
export type DockItem = { id: string, text: string, order: number, menu: boolean? }
export type DockPlan = {
	row: { [string]: Box }, -- the buttons in the top row
	drawer: { string }, -- the rest, in order, for the MENU drawer
	more: Box?, -- the MENU button when the drawer has any
	height: number,
}

-- The top row between x = lo and x = hi: the row items by order from the hi end towards lo (from the lo end
-- when fromLo, for the left-handed phone layout). Menu items, the row items that do not fit and everything
-- after the first that does not, go in the drawer in order; MENU (Config.Ui.dock.menu) then takes the outer
-- end.
function TouchLayout.dock(
	Config: any,
	items: { DockItem },
	lo: number,
	hi: number,
	w: number,
	h: number,
	fromLo: boolean?
): DockPlan
	local P = Config.Ui.phone
	local row = if TouchLayout.compact(Config, w, h) then P.rowCompact else P.row
	local m, gap = Config.Ui.safe, P.gap
	local list = table.clone(items)
	-- the row items first (the drawer lists the overflow, then the menu items), each part by order
	table.sort(list, function(a, b)
		if (a.menu == true) ~= (b.menu == true) then
			return not a.menu
		end
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.id < b.id
	end)
	local function at(dist: number, bw: number): Box
		return if fromLo
			then { x = lo + dist, y = m, w = bw, h = row }
			else { x = hi - dist - bw, y = m, w = bw, h = row }
	end
	local function place(withMore: boolean): ({ [string]: Box }, { string }, Box?)
		local cursor = 0 -- distance used from the outer end
		local more: Box? = nil
		if withMore then
			local mw = TouchLayout.labelWidth(Config, Config.Ui.dock.menu, row)
			more = at(0, mw)
			cursor = mw + gap
		end
		local placed: { [string]: Box } = {}
		local rest: { string } = {}
		for _, it in list do
			local bw = TouchLayout.labelWidth(Config, it.text, row)
			if not it.menu and #rest == 0 and cursor + bw <= hi - lo then
				placed[it.id] = at(cursor, bw)
				cursor += bw + gap
			else
				table.insert(rest, it.id)
			end
		end
		return placed, rest, more
	end
	local placed, rest, more = place(false)
	if #rest > 0 then
		placed, rest, more = place(true)
	end
	return { row = placed, drawer = rest, more = more, height = row }
end

export type HudBoxes = {
	status: Box,
	buffs: Box,
	wallet: Box,
	radar: Box,
	radarText: Box, -- the first of three text lines under the radar (clock, boss timer, friend boost)
	tracker: Box, -- the incident tracker; its height fits whole rows
	trackerRows: number,
	squad: Box, -- the squad list
	dockLo: number, -- the top row's span
	dockHi: number,
	dockFromLo: boolean,
	compact: boolean,
	radarTaps: boolean, -- false when the radar sits in the move stick's zone (MAP opens the map instead)
	boss: Box?, -- (Lane C) a phone's world boss bar, when one is up (elsewhere WorldHud places it in the top's free span)
	stealth: Box?, -- (Lane C) a phone's stealth eye meter, while it shows (elsewhere StealthHud centres it under the row)
	bare: boolean?, -- gaps151: the phone's bare screen (Config.Ui.phone.bare)
}

-- The HUD's display parts for a w x h safe area. Elsewhere it is the M10 layout (status, buffs and radar
-- down the left; wallet and tracker under the top row on the right). On a phone the radar, status card,
-- wallet, buffs and tracker share the top-left corner (all display, so the move stick works under them),
-- mirrored to the right for left-handed, and the tracker shows only the rows that fit.
function TouchLayout.hud(Config: any, w: number, h: number, opts: ClusterOpts?): HudBoxes
	local o: ClusterOpts = opts or {}
	local P = Config.Ui.phone
	local m, gap = Config.Ui.safe, P.gap
	local compact = TouchLayout.compact(Config, w, h)
	local row = if compact then P.rowCompact else P.row
	local rowH = P.trackerRow
	local cb = TouchLayout.clusterBox(Config, w, h, o)
	-- the cluster's nearest edge to the corner group (the Boost ring counted), for the parts beside it
	local placed, s = TouchLayout.cluster(Config, w, h, o)
	local inner = w
	for id, p in placed do
		local slot = TouchLayout.SLOTS[id]
		if not slot.optional or (o.present and o.present[id]) then
			local rad = p.size / 2 + (if id == "Boost" then TouchLayout.RING * s else 0)
			inner = math.min(inner, if o.leftHanded then w - (p.x + rad) else p.x - rad)
		end
	end
	local out: HudBoxes
	if compact then
		local r = P.radarCompact
		local sx = m + r + gap
		-- (Lane C mobile pass, 2026-11-26) on a 640 to 700 px wide phone the cluster's top-left button (GADGET)
		-- reached into the status card: the card (and the wallet and buffs under it) narrows to stay clear of
		-- every button beside its rows, never under statusMinW
		local sideOf = m + 104 + 44
		local reach = w
		for id, p in placed do
			local slot = TouchLayout.SLOTS[id]
			if not slot.optional or (o.present and o.present[id]) then
				local rad = p.size / 2 + (if id == "Boost" then TouchLayout.RING * s else 0)
				if p.y - rad < sideOf then
					reach = math.min(reach, if o.leftHanded then w - (p.x + rad) else p.x - rad)
				end
			end
		end
		local sw = math.clamp(math.floor(reach - gap - sx), P.statusMinW, P.statusCompactW)
		local ty = m + 104 + 46
		local maxRows = P.trackerRowsCompact or 2 -- gaps149: a phone shows one tracker row
		local rows = math.clamp(math.floor((h - m - ty + 6) / rowH), 0, maxRows)
		out = {
			status = { x = sx, y = m, w = sw, h = 104 },
			wallet = { x = sx, y = m + 104 + 4, w = sw, h = 16 },
			buffs = { x = sx, y = m + 104 + 22, w = sw, h = 22 },
			radar = { x = m, y = m, w = r, h = r },
			radarText = { x = m, y = m + r + 2, w = r, h = 16 },
			tracker = { x = sx, y = ty, w = math.min(sw, inner - gap - sx), h = math.max(0, rows * rowH - 6) },
			trackerRows = rows,
			squad = { x = m, y = m + r + 54, w = r, h = 100 },
			dockLo = sx + sw + gap,
			dockHi = w - m,
			dockFromLo = false,
			compact = true,
			radarTaps = false,
		}
		if o.boss or o.fakeBoss then
			-- (Lane C mobile pass, 2026-11-26) a phone's boss bar (and the prologue's Skylance bar, FakeBossHud): the top of the tracker's column, the tracker's rows
			-- under it. Centred under the top row it sat over the status card, the shield and SUPER (667 to 844 px wide)
			local bh = Config.Ui.bossBar.hCompact
			out.boss = { x = sx, y = ty, w = out.tracker.w, h = bh }
			local ty2 = ty + bh + gap
			local rows2 = math.clamp(math.floor((h - m - ty2 + 6) / rowH), 0, maxRows)
			out.tracker = { x = sx, y = ty2, w = out.tracker.w, h = math.max(0, rows2 * rowH - 6) }
			out.trackerRows = rows2
		end
		if o.stealth then
			-- (Lane C mobile pass, 2026-11-27) the stealth eye meter heads the tracker column too (under the boss
			-- bar when both show): centred under the top row it covered the status card's right end and GADGET
			-- (a short phone with the boss bar up too: the meter shrinks to the room left, never under stealthMinH)
			local sh = math.clamp(h - m - out.tracker.y, P.stealthMinH, P.stealthH)
			local sy = math.min(out.tracker.y, h - m - sh)
			out.stealth = { x = sx, y = sy, w = out.tracker.w, h = sh }
			local ty3 = sy + sh + gap
			local rows3 = math.clamp(math.floor((h - m - ty3 + 6) / rowH), 0, maxRows)
			out.tracker = { x = sx, y = ty3, w = out.tracker.w, h = math.max(0, rows3 * rowH - 6) }
			out.trackerRows = rows3
		end
		if o.bare then
			-- gaps151 (nate, live 2026-12-20: "the stuff on the left side of the screen are too much"; picked the bare
			-- screen): the phone's 4-button layout keeps a thin health bar with the level, one goal chip under it and
			-- the buffs; the radar, its lines, the wallet and the squad list are off (all in MENU)
			local B = P.bare
			local bw = math.min(B.w, math.floor(inner - gap - m))
			local cy = m + B.barH + gap
			out.status = { x = m, y = m, w = bw, h = B.barH }
			out.wallet = { x = m, y = m + B.barH, w = bw, h = 0 }
			out.radar = { x = m, y = m, w = 0, h = 0 }
			out.radarText = { x = m, y = m, w = 0, h = 0 }
			out.squad = { x = m, y = m, w = 0, h = 0 }
			local ty = cy
			if out.boss then
				out.boss = { x = m, y = ty, w = bw, h = out.boss.h }
				ty += out.boss.h + gap
			end
			if out.stealth then
				out.stealth = { x = m, y = ty, w = bw, h = out.stealth.h }
				ty += out.stealth.h + gap
			end
			out.tracker = { x = m, y = ty, w = bw, h = B.chipH }
			out.trackerRows = 1
			out.buffs = { x = m, y = ty + B.chipH + gap, w = bw, h = 22 }
			-- the row holds MENU (and LEAVE HQ): its span stops at rowW, so corner cards keep their full width
			out.dockLo = math.max(m + bw + gap, w - m - B.rowW)
			out.bare = true
		end
		if o.leftHanded then
			-- the cluster is on the left: the corner group moves to the right and the row fills from the left
			for _, key in
				{ "status", "wallet", "buffs", "radar", "radarText", "tracker", "squad", "boss", "stealth" }
			do
				local b = (out :: any)[key]
				if b then
					b.x = w - b.x - b.w
				end
			end
			local edge = if out.bare
				then math.max(m + out.status.w + gap, w - m - P.bare.rowW)
				else sx + sw + gap
			out.dockLo, out.dockHi, out.dockFromLo = m, w - edge, true
		end
	else
		local size = 132
		local ty = m + row + gap + 18 + 4
		-- whole rows that fit above the cluster when it is on the same side
		local bottom = if o.leftHanded then h - m else cb.y - gap
		local rows = math.clamp(math.floor((bottom - ty + 6) / rowH), 0, 6)
		out = {
			status = { x = m, y = m, w = 250, h = 104 },
			buffs = { x = m, y = m + 110, w = 250, h = 22 },
			wallet = { x = w - m - 260, y = m + row + 4, w = 260, h = 18 },
			radar = { x = m, y = m + 150, w = size, h = size },
			radarText = { x = m, y = m + 150 + size + 2, w = size + 40, h = 18 },
			tracker = { x = w - m - 250, y = ty, w = 250, h = math.max(0, rows * rowH - 6) },
			trackerRows = rows,
			squad = { x = m, y = m + 150 + size + 60, w = 200, h = 100 },
			dockLo = m + 250 + gap,
			dockHi = w - m,
			dockFromLo = false,
			compact = false,
			radarTaps = true,
		}
		-- the radar column beside the status card instead of under it, so the squad list sits higher
		local function besideStatus()
			local rx = m + 250 + gap
			out.radar = { x = rx, y = m, w = size, h = size }
			out.radarText = { x = rx, y = m + size + 2, w = size + 40, h = 18 }
			out.squad = { x = rx, y = m + size + 60, w = 200, h = 100 }
			out.dockLo = rx + size + gap
		end
		if o.leftHanded then
			-- the mirrored cluster takes the bottom left: the squad list stops above it
			local room = cb.y - gap
			if out.squad.y + out.squad.h > room then
				besideStatus()
				out.squad.h = math.max(40, math.min(out.squad.h, room - out.squad.y))
			end
		elseif o.touch then
			-- a tablet: the move stick owns the lower left, so the radar goes beside the status card
			local zone = TouchLayout.stickZone(w, h, "default")
			if out.squad.y + out.squad.h > zone.y then
				besideStatus()
			end
		end
	end
	return out
end

-- (Lane C mobile pass, 2026-11-27) A phone's open strip under the top row of screen buttons, beside the status
-- card: the widest span between the card's edge (plus a gap), the screen's edge and the action buttons whose circles
-- reach into the strip's `tall` px (the Boost ring counted). The stealth eye meter and the combo count sit here on a phone (centred under the row
-- the meter covered the status card's right end, and the count sat over the cluster's top buttons). nil when not
-- a phone (the old places stand); w may come out narrower than a caller wants (it then overlaps the least).
function TouchLayout.freeTop(Config: any, w: number, h: number, opts: ClusterOpts?, tall: number): Box?
	if not TouchLayout.compact(Config, w, h) then
		return nil
	end
	local o: ClusterOpts = opts or {}
	local P = Config.Ui.phone
	local m, gap = Config.Ui.safe, P.gap
	local hud = TouchLayout.hud(Config, w, h, o)
	local st = hud.status
	local y = m + P.rowCompact + gap
	local lo, hi
	if o.leftHanded then
		lo, hi = m, st.x - gap
	else
		lo, hi = st.x + st.w + gap, w - m
	end
	return TouchLayout.freeBand(Config, w, h, o, y, tall, lo, hi)
end

-- (Lane C) The widest span of the band y..y+tall between lo and hi (default: the safe area's edges) that no action
-- button reaches into (each button's circle plus a gap; the Boost ring counted; optional buttons only when present).
-- On a phone a note that comes up while playing (the toasts) sits in it, so it never takes a tap meant for BLOCK,
-- GADGET or SUPER. Nil when the screen is not compact.
function TouchLayout.freeBand(
	Config: any,
	w: number,
	h: number,
	opts: ClusterOpts?,
	y: number,
	tall: number,
	lo: number?,
	hi: number?
): Box?
	if not TouchLayout.compact(Config, w, h) then
		return nil
	end
	local o: ClusterOpts = opts or {}
	local m, gap = Config.Ui.safe, Config.Ui.phone.gap
	local a, b = lo or m, hi or (w - m)
	local placed, s = TouchLayout.cluster(Config, w, h, o)
	-- the buttons reaching into the band block their spans; the widest open span wins
	local cuts = {}
	for id, p in placed do
		local slot = TouchLayout.SLOTS[id]
		if not slot.optional or (o.present and o.present[id]) then
			local rad = p.size / 2 + (if id == "Boost" then TouchLayout.RING * s else 0)
			if p.y - rad < y + tall and p.y + rad > y then
				table.insert(cuts, { p.x - rad - gap, p.x + rad + gap })
			end
		end
	end
	table.sort(cuts, function(p, q)
		return p[1] < q[1]
	end)
	local bestLo, bestW = a, -1
	local at = a
	for _, c in cuts do
		local span = math.min(c[1], b) - at
		if span > bestW then
			bestLo, bestW = at, span
		end
		at = math.max(at, c[2])
	end
	if b - at > bestW then
		bestLo, bestW = at, b - at
	end
	return { x = bestLo, y = y, w = math.max(0, bestW), h = tall }
end

-- The UIScale for a panel drawn at designW x designH so it fits a w x h safe area with a margin
-- A card that must not cover the top row of screen buttons (the boss result card, item 247: on a phone it sat
-- over POWERS, GEAR and MAP): its UIScale and its top edge (pixels from the safe area's top), so it sits in the
-- space under the row, centred there, shrunk as needed (never under half size)
function TouchLayout.cardBelowRow(
	Config: any,
	w: number,
	h: number,
	cardW: number,
	cardH: number
): (number, number)
	local P = Config.Ui.phone
	local row = (if math.min(w, h) < P.compactBelow then P.rowCompact else P.row) + P.gap
	local avail = h - row - P.gap
	local k = math.clamp(math.min(avail / cardH, (w - 2 * P.gap) / cardW), 0.5, 1)
	return k, row + math.max(0, (avail - cardH * k) / 2)
end

-- A small card that comes up while playing on a touch screen (the missions lane's phone pass, 2026-11-23: the carry
-- ask, a trial's pad card and run bar; Config.Ui.phone.card): over the display-only corner group (the radar and the
-- status card: nothing there takes a tap), under Roblox's top bar, between the screen's edge and the top row, and
-- above the move stick's zone, so it never sits over an action button, the top row or under the thumb that moves.
-- Mirrored with the corner group for left-handed play. Its height is the room above the stick (minH to maxH).
function TouchLayout.cornerCard(Config: any, w: number, h: number, opts: ClusterOpts?): Box
	local o: ClusterOpts = opts or {}
	local P = Config.Ui.phone
	local C = P.card
	local m, gap = Config.Ui.safe, P.gap
	local hb = TouchLayout.hud(Config, w, h, o)
	local zone = TouchLayout.stickZone(w, h, if o.leftHanded then "left" else "default")
	local x0, x1
	if hb.dockFromLo then
		-- the left-handed phone: the corner group is on the right, the top row fills from the left
		x0, x1 = hb.dockHi + gap, w - m
	else
		x0, x1 = m, hb.dockLo - gap
	end
	-- above the stick; narrowed to keep clear of the action cluster when its top comes up beside the card. The
	-- left-handed stick is InputController's own, which reads the whole screen (its lower 60%), so its top in the safe
	-- area is taken with the tallest top bar
	local top = zone.y
	if o.leftHanded then
		local bar = P.topBar or 0
		top = math.min(top, 0.4 * (h + bar) - bar)
	end
	local ch = math.clamp(top - gap - m, C.minH, C.maxH)
	local cb = TouchLayout.clusterBox(Config, w, h, o)
	if cb.y < m + ch + gap then
		if cb.x >= (x0 + x1) / 2 then
			x1 = math.min(x1, cb.x - gap)
		else
			x0 = math.max(x0, cb.x + cb.w + gap)
		end
	end
	return { x = x0, y = m, w = math.max(0, x1 - x0), h = ch }
end

-- The pixel size of a world prompt (a BillboardGui button over a thing or a hero: GRAB, CARRY, LET GO); held: the
-- two-line hands-full prompt
function TouchLayout.prompt(Config: any, touch: boolean, held: boolean?): (number, number)
	local p = Config.Ui.phone.prompt
	if touch then
		return p.w, if held then p.heldH else p.h
	end
	return p.desktopW, p.desktopH
end

-- (polish pass 12) Where the touch and gamepad crosshair sits in the viewport (pixels from its top-left, the space
-- Camera:ViewportPointToRay takes): the HUD draws it at Config.Ui.aimY of its safe area, which starts under Roblox's
-- top bar (`top`) and inside the side insets, so the aim ray must be cast there too (it was cast at aimY of the whole
-- viewport: 25 to 30 px above the crosshair on a phone, so a touch or pad cast landed over what the crosshair was on)
function TouchLayout.aimPoint(
	Config: any,
	vw: number,
	vh: number,
	top: number?,
	left: number?,
	right: number?
): (number, number)
	local t, l, r = top or 0, left or 0, right or 0
	return l + (vw - l - r) * 0.5, t + (vh - t) * (Config.Ui.aimY or 0.45)
end

-- (polish pass 12) Does this input skip a super's cut-in or a boss shot ("any key or tap")? Moving does not: a stick
-- nudged on a pad (Thumbstick1 or 2), the mouse moving, or a finger landing in the move stick's zone (Roblox's on the
-- left, or the right-side stick in the left-handed and one-hand modes) kept every phone and pad player from seeing a
-- boss's 2.2 s entrance while they moved. kind and key are the UserInputType and KeyCode names, (x, y) the touch.
function TouchLayout.skipsShot(
	kind: string,
	key: string,
	x: number,
	y: number,
	w: number,
	h: number,
	mode: string?
): boolean
	if kind == "MouseMovement" or kind == "MouseWheel" or key == "Thumbstick1" or key == "Thumbstick2" then
		return false
	end
	if kind == "Touch" then
		local z = TouchLayout.stickZone(w, h, mode)
		return not (x >= z.x and x <= z.x + z.w and y >= z.y and y <= z.y + z.h)
	end
	return true
end

function TouchLayout.panelScale(Config: any, w: number, h: number, designW: number, designH: number): number
	local P = Config.Ui.phone
	local fit = math.min((w - 2 * P.panelMargin) / designW, (h - 2 * P.panelMargin) / designH)
	return math.clamp(fit, P.minPanelScale, 1)
end

return TouchLayout
