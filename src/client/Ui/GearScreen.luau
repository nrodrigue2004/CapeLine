-- GearScreen: the GEAR screen (spec: Stats, gear, loot and upgrades; Style collection; Drops "odds are shown
-- in the Loot Info screen"). Three tabs:
-- * STASH: the 8 slots with what is worn, the stash filtered by slot, and a card for the picked piece with
--   EQUIP or TAKE OFF, UPGRADE (Lumen Dust), RETUNE a bonus stat (Credits) and SALVAGE (one, or every
--   unworn Common at once).
-- * STYLES: every gear style by slot; unlocked ones can be shown over any gear in that slot.
-- * LOOT INFO: the drop odds per source, the pity rules and this player's pity counters.
-- Opens with the GEAR button, I on a keyboard, or Select on a gamepad. Every button only asks; the server
-- checks and answers with a notice. PLACEHOLDER look until the UI pass (M10).

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local GearMath = require(Shared:WaitForChild("GearMath"))
local LootTable = require(Shared:WaitForChild("LootTable"))

local Kit = require(script.Parent.Kit)
local Thumb = require(script.Parent.Thumb)
local State = require(script.Parent.Parent.State)
local InputController = require(script.Parent.Parent.Controllers.InputController)

local GearScreen = {}

local G = Config.Gear
local gui: ScreenGui
local panel: Frame
local header: TextLabel
local wallet: TextLabel
local noticeLabel: TextLabel
local pages: { [string]: Frame } = {}
local tabButtons: { [string]: TextButton } = {}
local slotButtons: { TextButton } = {}
local stashList: ScrollingFrame
local card: Frame
local cardTitle: TextLabel
local cardBody: TextLabel
local cardButtons: GuiObject
local stylesList: ScrollingFrame
local lootList: ScrollingFrame

local tab = "STASH"
local slotFilter = 0 -- 0 = every slot
local picked: number? = nil -- piece id
local confirmSalvage: number? = nil -- (polish pass 7) the piece whose SALVAGE was tapped once: a second tap salvages
local styleSlot = 1

local REASONS = {
	["wrong slot"] = "That piece goes in another slot",
	level = "Your level is too low for that item level",
	["worn by another hero"] = "Another of your heroes wears it",
	worn = "Take it off before salvaging",
	dust = "Not enough Lumen Dust",
	credits = "Not enough Credits",
	locked = "Locked",
	max = "Already +10",
	gadget = "Gadgets cannot be upgraded",
	["not owned"] = "That piece is gone",
	invested = "Upgraded, retuned and Mythic pieces salvage one at a time",
	count = "Pick 1 to 20 pieces",
}

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function notice(text: string, good: boolean?)
	noticeLabel.Text = text
	noticeLabel.TextColor3 = if good then Color3.fromRGB(120, 230, 140) else Color3.fromRGB(255, 150, 120)
	Kit.pulse(noticeLabel, 0.08)
end

-- "Rare Coil Gauntlets", "Epic Stormcaller Head", "Uncommon Smoke Bomb"
function GearScreen.pieceName(piece: any): string
	local tier = GearMath.tierName(Config, piece)
	if piece.gadget > 0 then
		return tier .. " " .. G.gadgets[G.gadgetOrder[piece.gadget]].name
	end
	local row = GearMath.styleRow(Config, piece.style)
	local slot = G.slots[GearMath.slotName(Config, piece)].name
	return tier .. " " .. (if row then row.name else slot)
end

local function tierColor(piece: any): Color3
	return rgb(G.tiers[GearMath.tierName(Config, piece)].color)
end

-- gap-icons (2026-11-19): a piece's icon is its slot symbol in its tier's frame (Kit.gearIcon)
function GearScreen.pieceIcon(piece: any, props: { [string]: any }?): ImageLabel?
	return Kit.gearIcon(GearMath.slotName(Config, piece), GearMath.tierName(Config, piece), props)
end

-- Sets a Kit button's icon at its left (replacing any old one) and moves its text over for it
local function leftIcon(b: TextButton, icon: ImageLabel?, size: number)
	local old = b:FindFirstChild("GearIcon")
	if old then
		old:Destroy()
	end
	local pad = b:FindFirstChildOfClass("UIPadding")
	local left = if icon then size + 10 else 8
	if pad and pad.PaddingLeft.Offset ~= left then
		pad.PaddingLeft = UDim.new(0, left)
		if b:FindFirstChild("InkLine") then
			Kit.ink(b) -- re-place the ink shadow (it undoes the padding)
		end
	end
	if icon then
		icon.Name = "GearIcon"
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Size = UDim2.fromOffset(size, size)
		icon.Position = UDim2.new(0, 4 - (if pad then left else 0), 0.5, 0)
		icon.ZIndex = b.ZIndex
		icon.Parent = b
	end
end

local function find(id: number?): any?
	if not id then
		return nil
	end
	for _, p in State.profile.stash do
		if p.id == id then
			return p
		end
	end
	return nil
end

local function isWorn(id: number): boolean
	return table.find(State.profile.equipment, id) ~= nil
end

-- (polish pass 7) worn by another of the account's heroes (the server refuses to salvage or equip it here)
local function wornElsewhere(id: number): boolean
	local list = State.profile.wornElsewhere
	return list ~= nil and table.find(list, id) ~= nil
end

-- (polish pass 7) the piece the active hero wears in this piece's slot, and whether this one beats it
local function wornIn(slot: number): any?
	local eq = State.profile.equipment
	return find(eq and eq[slot])
end

local function isBetter(piece: any): boolean
	return not isWorn(piece.id)
		and not wornElsewhere(piece.id)
		and GearMath.better(Config, piece, wornIn(piece.slot), State.hero.level or 1)
end

-- a piece worth a second tap before it is salvaged: Rare or better, or one with work or a set or perk in it
local function askFirst(piece: any): boolean
	return piece.tier >= 3 or GearMath.valued(Config, piece)
end

local function clear(frame: Instance)
	for _, c in frame:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function listFrame(parent: Instance, pos: UDim2, size: UDim2, cell: UDim2?): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Position = pos
	s.Size = size
	s.ScrollBarThickness = 6
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	if cell then
		local gl = Instance.new("UIGridLayout")
		gl.CellSize = cell
		gl.CellPadding = UDim2.fromOffset(6, 6)
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.Parent = s
	else
		local ll = Instance.new("UIListLayout")
		ll.Padding = UDim.new(0, 6)
		ll.SortOrder = Enum.SortOrder.LayoutOrder
		ll.Parent = s
	end
	s.Parent = parent
	return s
end

---------------------------------------------------------------------------
-- STASH
---------------------------------------------------------------------------

local function cardButton(text: string, color: Color3, fn: () -> ())
	local b = Kit.button({
		Text = text,
		Size = UDim2.new(0.5, -4, 0, 40),
		BackgroundColor3 = color,
		maxText = 15,
		pending = true,
	}, fn)
	b.Parent = cardButtons
end

local function refreshCard()
	clear(cardButtons)
	local oldIcon = card:FindFirstChild("PieceIcon")
	if oldIcon then
		oldIcon:Destroy()
	end
	cardTitle.Size = UDim2.new(1, -16, 0, 30)
	cardBody.Position = UDim2.fromOffset(8, 40)
	local piece = find(picked)
	if not piece then
		cardTitle.Text = "Pick a piece"
		cardTitle.TextColor3 = Kit.color.paper
		cardBody.Text =
			"Gear gives stats. Looks are separate: any style you have unlocked can show over any gear (STYLES)."
		return
	end
	local icon = GearScreen.pieceIcon(piece, {
		Name = "PieceIcon",
		Size = UDim2.fromOffset(48, 48),
		Position = UDim2.new(1, -54, 0, 4),
	})
	if icon then
		icon.Parent = card
	end
	cardTitle.Size = UDim2.new(1, if icon then -70 else -16, 0, 30)
	cardBody.Position = UDim2.fromOffset(8, if icon then 54 else 40)
	cardTitle.Text = GearScreen.pieceName(piece) .. (if piece.up > 0 then " +" .. piece.up else "")
	cardTitle.TextColor3 = tierColor(piece)
	local lines = GearMath.describe(Config, piece)
	table.insert(
		lines,
		1,
		string.format("Item level %d  |  Budget %d", piece.ilvl, GearMath.budget(Config, piece))
	)
	local canWear = GearMath.canWear(Config, State.hero.level, piece)
	if not canWear then
		table.insert(lines, string.format("Needs level %d", piece.ilvl - G.equipSlack))
	end
	-- (polish pass 7) how it compares with what this hero wears in the slot
	local now = wornIn(piece.slot)
	-- (after polish pass 39) the stat changes, not the budget: "BETTER: +12 Might, +4 Focus vs your ..."; a
	-- gadget is BETTER only into an empty slot (GearMath.better's own rule)
	if now and now.id ~= piece.id and piece.gadget == 0 and now.gadget == 0 then
		local diff = GearMath.budget(Config, piece) - GearMath.budget(Config, now)
		local delta = GearMath.deltaText(Config, piece, now)
		local name = GearScreen.pieceName(now)
		table.insert(
			lines,
			if delta == ""
				then "The same stats as your " .. name
				elseif diff > 0 then string.format("BETTER: %s vs your %s", delta, name)
				else string.format("%s vs your %s", delta, name)
		)
	elseif not now and canWear then
		table.insert(lines, "BETTER: that slot is empty")
	end
	local elsewhere = wornElsewhere(piece.id)
	if elsewhere then
		table.insert(lines, "Another of your heroes wears this piece")
	end
	if piece.retunes > 0 then
		table.insert(lines, string.format("Retuned %d / %d", piece.retunes, G.retune.max))
	end
	if GearMath.isMythic(Config, piece) then
		-- DRAFT text (2026-11-23): what a Mythic adds over a Legendary
		table.insert(
			lines,
			"MYTHIC: worn, it gives you a red aura everyone sees. World bosses only, level 40+."
		)
	end
	cardBody.Text = table.concat(lines, "\n")
	local worn = isWorn(piece.id)
	if worn then
		cardButton("TAKE OFF", Kit.color.paper, function()
			Net.send("GearEquip", 0, piece.slot)
		end)
	elseif not elsewhere then
		if canWear then
			cardButton("EQUIP", Color3.fromRGB(120, 230, 140), function()
				Net.send("GearEquip", piece.id, piece.slot)
			end)
		else
			cardButton(string.format("NEEDS LV %d", piece.ilvl - G.equipSlack), Kit.color.paper, function()
				notice(REASONS.level)
			end)
		end
	end
	local cost = GearMath.upgradeCost(Config, piece)
	if cost and piece.gadget == 0 then
		cardButton(string.format("UPGRADE %d DUST", cost), Kit.color.gold, function()
			Net.send("GearUpgrade", piece.id)
		end)
	end
	if piece.retunes < G.retune.max then
		for i, b in piece.bonus do
			cardButton(
				string.format(
					"RETUNE %s %d CR",
					string.upper(G.stats[b[1]]),
					GearMath.retuneCost(Config, piece)
				),
				Color3.fromRGB(170, 200, 255),
				function()
					Net.send("GearRetune", piece.id, i)
				end
			)
		end
	end
	if not worn and not elsewhere then
		-- (polish pass 7) a Rare or better piece, or one with work, a set or a perk in it, takes a second tap
		cardButton(
			if confirmSalvage == piece.id
				then "TAP AGAIN TO SALVAGE"
				else string.format("SALVAGE +%d DUST", GearMath.salvageValue(Config, piece)),
			Color3.fromRGB(255, 150, 120),
			function()
				if confirmSalvage ~= piece.id and askFirst(piece) then
					confirmSalvage = piece.id
					notice("Salvage " .. GearScreen.pieceName(piece) .. "? Tap again to confirm")
					refreshCard()
					return
				end
				confirmSalvage = nil
				Net.send("GearSalvage", { piece.id })
				picked = nil
			end
		)
	end
end

local function refreshStash()
	for i, b in slotButtons do
		local slot = G.slotOrder[i]
		local worn = find(State.profile.equipment[i])
		b.Text = string.upper(G.slots[slot].name)
			.. "\n"
			.. (if worn then GearScreen.pieceName(worn) else "empty")
		b.BackgroundColor3 = if worn then tierColor(worn) else Kit.color.paper
		-- the worn piece's icon, or the bare slot symbol when nothing is worn there
		leftIcon(
			b,
			if worn then GearScreen.pieceIcon(worn) else Kit.icon("slot", slot, { ImageTransparency = 0.35 }),
			if Kit.compact() then 30 else 38
		)
		local stroke = b:FindFirstChildOfClass("UIStroke")
		if stroke then
			-- the picked slot's ink outline turns gold (the comic look keeps every slot outlined)
			stroke.Color = if slotFilter == i then Kit.color.gold else Kit.color.ink
			stroke.Thickness = if slotFilter == i then 4 else Config.Ui.ink.stroke
		end
	end
	clear(stashList)
	local list = {}
	for _, p in State.profile.stash do
		if slotFilter == 0 or p.slot == slotFilter then
			table.insert(list, p)
		end
	end
	-- best first: tier, then budget
	table.sort(list, function(a, b)
		if a.tier ~= b.tier then
			return a.tier > b.tier
		end
		return GearMath.budget(Config, a) > GearMath.budget(Config, b)
	end)
	for i, p in list do
		local b = Kit.button({
			Text = string.format(
				"%s%s\nilvl %d%s",
				GearScreen.pieceName(p),
				if p.up > 0 then " +" .. p.up else "",
				p.ilvl,
				if isWorn(p.id)
					then "  WORN"
					elseif wornElsewhere(p.id) then "  ALT"
					elseif isBetter(p) then "  BETTER"
					else ""
			),
			BackgroundColor3 = tierColor(p),
			LayoutOrder = i,
			maxText = 14,
			-- (Lane C mobile pass) a long name wraps onto a third line instead of shrinking (Rare Grappling Hook drew at
			-- 7 px in a phone's card)
			TextWrapped = true,
		}, function()
			picked = p.id
			confirmSalvage = nil
			refreshCard()
		end)
		leftIcon(b, GearScreen.pieceIcon(p), if Kit.compact() then 30 else 44) -- a phone's cards keep room for text
		b.Parent = stashList
	end
	if #list == 0 then
		local empty = Kit.label({
			Text = "Nothing here yet. Gear drops from incidents, contracts, events, missions and world bosses.",
			Size = UDim2.new(1, 0, 0, 60),
			TextColor3 = Kit.color.muted,
			Font = Kit.bodyFont,
			TextWrapped = true,
			maxText = 14,
		})
		empty.Parent = stashList
	end
	refreshCard()
end

---------------------------------------------------------------------------
-- STYLES and LOOT INFO
---------------------------------------------------------------------------

local styleTabs: { TextButton } = {}

-- a style's picture on the style tiles sheet (Config.StyleTiles, art/ui/style_tiles.py), nil when it has none
function GearScreen.stylePic(slotIdx: number, row: any): any?
	local sheet = Config.Ui.styleTiles
	local tiles = Config.StyleTiles
	local slot = G.slotOrder[slotIdx]
	if not (sheet and sheet > 0 and tiles and slot and row) then
		return nil
	end
	local i = tiles.keys[GearMath.lookKey(slot, row)]
	if not i then
		return nil
	end
	return {
		image = "rbxassetid://" .. sheet,
		x = (i % tiles.per) * tiles.cell,
		y = (i // tiles.per) * tiles.cell,
		w = tiles.cell,
		h = tiles.cell,
	}
end

local function refreshStyles()
	for i, b in styleTabs do
		b.BackgroundColor3 = if i == styleSlot then Kit.color.gold else Kit.color.paper
	end
	clear(stylesList)
	local owned = {}
	for _, id in State.profile.styles do
		owned[id] = true
	end
	local shown = State.profile.shown[styleSlot] or 0
	local own = Kit.button({
		pending = true,
		Text = "SHOW MY GEAR'S OWN LOOK",
		BackgroundColor3 = if shown == 0 then Color3.fromRGB(120, 230, 140) else Kit.color.paper,
		LayoutOrder = 0,
		maxText = 14,
	}, function()
		Net.send("StyleApply", styleSlot, 0)
	end)
	own.Parent = stylesList
	local order = 1
	for _, id in GearMath.allStyles(Config) do
		local slotIdx = GearMath.styleParts(id)
		if slotIdx == styleSlot then
			local row = GearMath.styleRow(Config, id)
			local have = owned[id] == true
			local b = Kit.button({
				pending = true,
				Text = (if row then row.name else "?") .. (if have then "" else "  (locked)"),
				BackgroundColor3 = if shown == id
					then Color3.fromRGB(120, 230, 140)
					elseif have then Kit.color.paper
					else Color3.fromRGB(90, 94, 108),
				AutoButtonColor = have,
				LayoutOrder = order,
				maxText = 14,
			}, function()
				if have then
					Net.send("StyleApply", styleSlot, id)
				else
					notice("Loot a piece with this style to unlock it")
				end
			end)
			order += 1
			b.Parent = stylesList
			-- the style's picture at the button's left (after parenting, so the grid's cell height sizes it)
			local pic = GearScreen.stylePic(slotIdx, row)
			if pic then
				Thumb.side(b, pic, b.Text, 14)
				local img = b:FindFirstChild("Thumb")
				if img and not have then
					(img :: ImageLabel).ImageTransparency = 0.45
				end
			end
		end
	end
end

local function refreshLoot()
	clear(lootList)
	for i, row in LootTable.infoRows(Config) do
		local l = Kit.label({
			Text = row[1] .. ": " .. row[2],
			Size = UDim2.new(1, -8, 0, if row[1] == "Pity" then 76 else 40), -- the pity row also holds Mythic's odds
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Kit.color.paper,
			Font = Kit.bodyFont,
			TextWrapped = true,
			LayoutOrder = i,
			maxText = 14,
		})
		l.Parent = lootList
	end
	local p = State.profile.pity or { epic = 0, legendary = 0 }
	local mine = Kit.label({
		Text = string.format(
			"Your pity: %d of %d bosses without an Epic, %d of %d MVP rolls without a Legendary",
			p.epic,
			Config.Loot.pity.epic,
			p.legendary,
			Config.Loot.pity.legendary
		),
		Size = UDim2.new(1, -8, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Kit.color.gold,
		Font = Kit.bodyFont,
		TextWrapped = true,
		LayoutOrder = 100,
		maxText = 14,
	})
	mine.Parent = lootList
	-- Mythic's own pity (2026-11-23), in the tier's red (DRAFT text)
	local M = Config.Loot.mythic
	local mc = G.tiers.Mythic.color
	local myth = Kit.label({
		Text = string.format(
			"Mythic (level %d+): %d of %d defeated bosses without a Mythic",
			M.level,
			p.mythic or 0,
			M.pity
		),
		Size = UDim2.new(1, -8, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = rgb(mc),
		Font = Kit.bodyFont,
		TextWrapped = true,
		LayoutOrder = 101,
		maxText = 14,
	})
	myth.Parent = lootList
end

local function refresh()
	if not panel.Visible then
		return
	end
	local c = State.profile.currency or { credits = 0, banked = 0, dust = 0 }
	wallet.Text = string.format(
		"GEAR SCORE %d   CREDITS %s (+%s BANKED)   DUST %s   STASH %d/%d",
		State.hero.gearScore or 0,
		Kit.comma(c.credits),
		Kit.comma(c.banked),
		Kit.comma(c.dust),
		#State.profile.stash,
		G.stashCap
	)
	for name, page in pages do
		page.Visible = name == tab
		tabButtons[name].BackgroundColor3 = if name == tab then Kit.color.gold else Kit.color.paper
	end
	if tab == "STASH" then
		refreshStash()
	elseif tab == "STYLES" then
		refreshStyles()
	else
		refreshLoot()
	end
end

function GearScreen.open()
	Kit.opening("GearScreen", panel, GearScreen.close, true)
	panel.Visible = true
	refresh()
end

function GearScreen.close()
	panel.Visible = false
end

function GearScreen.toggle()
	if panel.Visible then
		GearScreen.close()
	else
		GearScreen.open()
	end
end

function GearScreen.isOpen(): boolean
	return panel.Visible
end

function GearScreen.init()
	gui = Kit.screen("Gear", 5)
	panel = Kit.frame({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.94, 0, 0.92, 0),
		BackgroundColor3 = Kit.color.night,
		BackgroundTransparency = 0.05,
		Visible = false,
	})
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(980, 720)
	limit.Parent = panel
	Kit.fit(panel, 600, 286, 980, 720) -- phone pass: fits the screen (a scale under 600 x 286)
	panel.Parent = gui
	header = Kit.label({
		Text = "GEAR",
		Size = UDim2.new(0.3, 0, 0, 34),
		Position = UDim2.fromOffset(14, 8),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Kit.color.gold,
		maxText = 30,
	})
	header.Parent = panel
	wallet = Kit.label({
		Text = "",
		Size = UDim2.new(1, -28, 0, 18), -- phone pass: under the 44 px tabs
		Position = UDim2.fromOffset(14, 50),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Kit.color.paper,
		Font = Kit.bodyFont,
		maxText = 14,
	})
	wallet.Parent = panel
	local close = Kit.button({
		Text = "X",
		Size = UDim2.fromOffset(Config.Ui.touchTarget, Config.Ui.touchTarget - 10),
		Position = UDim2.new(1, -Config.Ui.touchTarget - 8, 0, 6),
		BackgroundColor3 = Kit.color.paper,
	}, GearScreen.close)
	close.Parent = panel
	-- tabs
	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Size = UDim2.new(0.6, 0, 0, 44)
	tabs.Position = UDim2.new(0.3, 0, 0, 6)
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.Padding = UDim.new(0, 6)
	tl.Parent = tabs
	tabs.Parent = panel
	local TAB_ORDER = { "STASH", "STYLES", "LOOT INFO" }
	-- a pad's LB / RB steps through the tabs (console lane; Kit.padTabs)
	Kit.padTabs(panel, function(dir: number)
		local i = table.find(TAB_ORDER, tab) or 1
		tab = TAB_ORDER[(i - 1 + dir) % #TAB_ORDER + 1]
		refresh()
		local b = tabButtons[tab]
		if b then
			GuiService.SelectedObject = b
		end
	end)
	for _, name in TAB_ORDER do
		local b = Kit.button({ Text = name, Size = UDim2.new(0.31, 0, 1, 0), maxText = 16 }, function()
			tab = name
			refresh()
		end)
		b.Parent = tabs
		tabButtons[name] = b
		local page = Instance.new("Frame")
		page.Name = name
		page.BackgroundTransparency = 1
		page.Size = UDim2.new(1, -20, 1, -112)
		page.Position = UDim2.fromOffset(10, 70)
		page.Parent = panel
		pages[name] = page
	end
	-- STASH page: slots on the left, list in the middle, card on the right
	local stash = pages.STASH
	local slots = listFrame(stash, UDim2.fromScale(0, 0), UDim2.new(0.22, -6, 1, 0))
	local all = Kit.button(
		{ Text = "ALL SLOTS", Size = UDim2.new(1, -8, 0, 44), LayoutOrder = 0, maxText = 14 },
		function()
			slotFilter = 0
			refresh()
		end
	)
	all.Parent = slots
	for i, slot in G.slotOrder do
		local b = Kit.button({
			Text = G.slots[slot].name,
			Size = UDim2.new(1, -8, 0, 48),
			LayoutOrder = i,
			maxText = 13,
			TextWrapped = true, -- (Lane C) the worn piece's name wraps rather than shrinking on a phone
		}, function()
			slotFilter = i
			refresh()
		end)
		Kit.stroke(b, Kit.color.ink, Config.Ui.ink.stroke)
		b.Parent = slots
		slotButtons[i] = b
	end
	stashList =
		listFrame(stash, UDim2.new(0.22, 0, 0, 0), UDim2.new(0.42, -6, 1, -48), UDim2.new(0.5, -6, 0, 56))
	local junk = Kit.button({
		pending = true,
		Text = "SALVAGE UNWORN COMMONS",
		Size = UDim2.new(0.42, -6, 0, 40),
		Position = UDim2.new(0.22, 0, 1, -42),
		BackgroundColor3 = Color3.fromRGB(255, 150, 120),
		maxText = 14,
	}, function()
		local ids = {}
		for _, p in State.profile.stash do
			if
				p.tier == 1
				and not isWorn(p.id)
				and not wornElsewhere(p.id)
				and not GearMath.invested(Config, p)
				and #ids < G.salvage.maxPerRequest
			then
				table.insert(ids, p.id)
			end
		end
		if #ids == 0 then
			notice("No unworn Common pieces")
			return
		end
		Net.send("GearSalvage", ids)
	end)
	junk.Parent = stash
	card = Kit.frame({
		Size = UDim2.new(0.36, 0, 1, 0),
		Position = UDim2.fromScale(0.64, 0),
		BackgroundColor3 = Color3.fromRGB(30, 34, 50),
	})
	card.Parent = stash
	cardTitle = Kit.label({
		Text = "",
		Size = UDim2.new(1, -16, 0, 30),
		Position = UDim2.fromOffset(8, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		maxText = 22,
	})
	cardTitle.Parent = card
	cardBody = Kit.label({
		Text = "",
		Size = UDim2.new(1, -16, 0.55, -40),
		Position = UDim2.fromOffset(8, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Kit.color.paper,
		Font = Kit.bodyFont,
		TextWrapped = true,
		maxText = 15,
	})
	cardBody.Parent = card
	-- (polish pass 7) a scrolling grid: a phone's card fits about one row, so a Rare's RETUNE and SALVAGE buttons sat
	-- below the panel's edge
	local cbScroll = Instance.new("ScrollingFrame")
	cbScroll.BorderSizePixel = 0
	cbScroll.ScrollBarThickness = 6
	cbScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	cbScroll.CanvasSize = UDim2.new()
	cbScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	cbScroll.Name = "CardButtons"
	cbScroll:SetAttribute("ButtonGrid", true) -- (the phone test asks it to show one button row, not a list's 90 px)
	cardButtons = cbScroll
	cardButtons.BackgroundTransparency = 1
	cardButtons.Size = UDim2.new(1, -16, 0.45, -8)
	cardButtons.Position = UDim2.new(0, 8, 0.55, 0)
	local cg = Instance.new("UIGridLayout")
	cg.CellSize = UDim2.new(0.5, -4, 0, 40)
	cg.CellPadding = UDim2.fromOffset(6, 6)
	cg.Parent = cardButtons
	cardButtons.Parent = card
	-- STYLES page
	local styles = pages.STYLES
	local stabs = Instance.new("Frame")
	stabs.BackgroundTransparency = 1
	stabs.Size = UDim2.new(1, 0, 0, 40)
	local stl = Instance.new("UIListLayout")
	stl.FillDirection = Enum.FillDirection.Horizontal
	stl.Padding = UDim.new(0, 4)
	stl.Parent = stabs
	stabs.Parent = styles
	for i, slot in G.slotOrder do
		if G.slots[slot].main then
			local b = Kit.button(
				{ Text = G.slots[slot].name, Size = UDim2.new(1 / 7, -4, 1, 0), maxText = 14 },
				function()
					styleSlot = i
					refresh()
				end
			)
			b.Parent = stabs
			styleTabs[i] = b
		end
	end
	stylesList =
		listFrame(styles, UDim2.fromOffset(0, 48), UDim2.new(1, 0, 1, -48), UDim2.new(0.33, -6, 0, 48))
	-- LOOT INFO page
	lootList = listFrame(pages["LOOT INFO"], UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	noticeLabel = Kit.label({
		Text = "",
		Size = UDim2.new(1, -28, 0, 26),
		Position = UDim2.new(0, 14, 1, -36),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Kit.color.muted,
		Font = Kit.bodyFont,
		maxText = 15,
	})
	noticeLabel.Parent = panel

	InputController.Pressed:Connect(function(action)
		if action == "Gear" then
			GearScreen.toggle()
		end
	end)
	State.ProfileChanged:Connect(refresh)
	State.Changed:Connect(refresh)
	State.Toast:Connect(function(data)
		if data.id == "gear" then
			if data.ok then
				notice("Done", true)
			else
				notice(REASONS[data.reason or ""] or ("Not allowed: " .. tostring(data.reason)))
			end
		end
	end)
end

return GearScreen
