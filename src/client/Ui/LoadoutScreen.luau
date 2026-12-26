-- LoadoutScreen: the POWERS screen (spec: Loadout rules; Skill points, ranks and respec; Screens and UI >
-- Skill tree). Pick a power set tab, learn and rank abilities with Skill Points, pick a mod at rank 3,
-- and build a loadout: the set's basic, up to 4 skills (slots open at levels 1, 1, 5 and 10) and a super
-- (level 20), with the 52-point budget shown live. The second loadout opens at level 15. SAVE sends
-- Hero.Loadout; the server checks everything again and answers with a notice.
-- The MOBILITY tab (side-content, 2026-11-19; nate: "I dont see any mobility upgrades"): your mobility pick's 5
-- training ranks (Config.Move ranks, Shared.MoveRanks) as cards, each with what it changes, the level it opens at
-- and its Credits; TRAIN sends MoveTrain and the server checks it all again.
-- Opens with the POWERS button, L on a keyboard, or D-pad down.
-- PLACEHOLDER look until the UI pass (M10).

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local AbilityRules = require(Shared:WaitForChild("AbilityRules"))
local MoveMath = require(Shared:WaitForChild("MoveMath"))
local MoveRanks = require(Shared:WaitForChild("MoveRanks"))
local MoveActs = require(Shared:WaitForChild("MoveActs"))
local EyeBeams = require(Shared:WaitForChild("EyeBeams"))

local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.State)
local InputController = require(script.Parent.Parent.Controllers.InputController)
local Juice = require(script.Parent.Parent.Fx.Juice)

local LoadoutScreen = {}

local A = Config.Abilities
local gui: ScreenGui
local panel: Frame
local grid: ScrollingFrame
local header: TextLabel
local budget: TextLabel
local noticeLabel: TextLabel
local slotButtons: { TextButton } = {}
local superButton: TextButton
local tabButtons: { [string]: TextButton } = {}
local loadoutTabs: { TextButton } = {}
local respecButton: TextButton
local beamButton: TextButton -- eye beams (2026-11-21): BEAMS: HANDS / BEAMS: EYES, one tap flips it

local viewSet = "Volt"
local tabsFrame: Frame? = nil
local buildTabs: () -> ()
local sizeTabs: () -> ()
local draft = { set = "Volt", skills = {} :: { string }, super = nil :: string? }
local draftIndex = 1
local selectedSlot = 1 -- 1..4 skills, 5 super
local MOBILITY = "@mobility" -- viewSet for the MOBILITY tab
local WEAPON = "@weapon" -- viewSet for the WEAPON tab (weapon ranks, nate 2026-11-21 "Mix")
local CROSS = "@cross" -- viewSet for the CLASSES tab: other archetypes' skills (nate 2026-11-21 03:07Z)

local REASONS = {
	["over budget"] = "Over the 52-point budget",
	["not learned"] = "Learn it first",
	["set locked"] = "Other paths of your archetype open at level 15",
	["pass path"] = "This path opens free on the Hero Pass (Season Two)", -- Gale, 2026-11-23
	["borrow limit"] = "You can learn up to 5 skills from other paths",
	["main path only"] = "Basics and supers come from your main path",
	["not the main path"] = "Your loadout uses your main path",
	["super locked"] = "Supers open at level 20",
	["too many skills"] = "No free slot yet",
	combat = "Not while fighting (wait 5 s)",
	points = "Not enough Skill Points",
	credits = "Not enough Credits",
	cooldown = "Respec is cooling down",
	["max rank"] = "Already max rank",
	mastery = "Use this weapon more: Mastery opens this skill",
	["cross limit"] = "You can learn up to 2 skills from other classes",
	weapon = "Carry this weapon to rank it up",
	["second loadout locked"] = "Loadout 2 opens at level 15",
	rank = "Reach rank 3 first",
	level = "Reach the level shown first",
	max = "Fully trained",
	pick = "Pick a mobility in the creator first",
	-- (2026-11-26: a newly opened slot or super fills anywhere, AbilityRules.fillsOnly; only a swap, a reorder or a
	-- respec needs a safehouse)
	safehouse = "Swap or reorder skills and respec at your HQ or a safehouse",
}

local function rgb(t: { number }?): Color3
	t = t or { 235, 170, 60 } -- the weapon skills' gold (they have no path colour)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function notice(text: string, good: boolean?)
	noticeLabel.Text = text
	noticeLabel.TextColor3 = if good then Color3.fromRGB(127, 195, 139) else Color3.fromRGB(207, 143, 125)
	Kit.pulse(noticeLabel, 0.08)
end

-- One line about what an ability does, from its numbers
local function describe(eff: any): string
	local parts = {}
	local shape = eff.shape
	if shape == "bolt" then
		table.insert(
			parts,
			if eff.channel then string.format("Beam %.0f s", eff.channel * (eff.tick or 0.25)) else "Shot"
		)
	elseif shape == "chain" then
		table.insert(parts, string.format("Jumps to %d", eff.targets or 3))
	elseif shape == "dash" then
		table.insert(parts, string.format("Dash %d", math.floor(eff.range)))
	elseif shape == "cone" then
		table.insert(parts, "Cone")
	elseif shape == "arc" then
		table.insert(
			parts,
			if eff.hits
				then string.format("%d-hit combo", #eff.hits)
				elseif eff.channel then string.format("%d cuts", eff.channel)
				else "Melee"
		)
	elseif shape == "nova" then
		table.insert(parts, string.format("Burst r%d", math.floor(eff.radius)))
	elseif shape == "field" then
		table.insert(parts, string.format("Field r%d, %.0f s", math.floor(eff.radius), eff.duration))
	elseif shape == "line" then
		table.insert(parts, string.format("Line %d", math.floor(eff.range)))
	elseif shape == "leap" then
		table.insert(parts, string.format("Leap %d, r%d", math.floor(eff.range), math.floor(eff.radius)))
	elseif shape == "throw" then
		table.insert(parts, if eff.core then "Rip a core and hurl it" else "Lift and throw") -- Core Rip (Soul)
	elseif shape == "place" and eff.portal then
		table.insert(parts, string.format("Two portals %.0f s", eff.duration)) -- Portal Gate (Space)
	elseif shape == "buff" then
		local v = eff.value or 0
		local what = ({
			attackSpeed = "attack speed",
			shield = "health shield",
			mitigation = "less damage",
			power = "power",
			speed = "run speed",
			parry = "parry",
			mirror = "of each hit copied by your double", -- Spectral Double (Soul)
			harvest = "max health back per robot downed", -- Soul Harvest (Soul)
		})[eff.buff] or eff.buff
		if eff.buff == "parry" then
			table.insert(parts, string.format("Parry %.1f s", eff.duration))
		else
			table.insert(
				parts,
				string.format("+%d%% %s %.0f s", math.floor(v * 100 + 0.5), what, eff.duration)
			)
		end
		if eff.allies then
			table.insert(parts, "allies")
		end
		if eff.formDur then
			table.insert(parts, string.format("tiny %.0f s", eff.formDur)) -- Shrink Dodge's long form
		end
		if eff.floatFoes then
			table.insert(parts, string.format("robots float %.1f s", eff.floatFoes)) -- Weightless
		end
	elseif shape == "wall" then
		table.insert(parts, string.format("%d wall pieces", eff.pieces or 3))
	elseif shape == "ramp" then
		table.insert(parts, string.format("Ice ramp %.0f s", eff.duration))
	end
	if eff.coeff and eff.coeff > 0 then
		-- (nate 2026-11-24) another archetype's skill hits at Abilities.crossDamage: its card shows the real number
		local cm = AbilityRules.crossMult(Config, eff, State.hero.startSet)
		table.insert(
			parts,
			if cm < 1
				then string.format("%.2fx (borrowed: %d%%)", eff.coeff * cm, math.floor(cm * 100 + 0.5))
				else string.format("%.2fx", eff.coeff)
		)
	end
	if eff.burn then
		table.insert(parts, string.format("burns %d s, spreads", eff.burn)) -- Soul Fire (Soul)
	end
	if eff.husk then
		table.insert(parts, "body left as a decoy") -- Out of Body (Soul)
	end
	-- the Rogue rework (2026-11-21): Marksman, Engineer, Trickster
	if eff.weakSpot then
		table.insert(parts, string.format("weak spot %.0f s: your hits crit", eff.weakSpot)) -- Weak Spot
	end
	if eff.trench then
		table.insert(parts, "tears a trench") -- Railbreaker
	end
	if eff.construct then
		table.insert(parts, "construct") -- Sentry Construct, Drone Buddy, Mirror Clones, Card Trap
	end
	if eff.selfShield and eff.allyShield then
		table.insert(parts, string.format("dome shield %d%%", math.floor(eff.selfShield * 100 + 0.5))) -- Shield Dome
	end
	if eff.decoy and eff.decoyAt == "origin" then
		table.insert(parts, "decoy left behind") -- Switcheroo
	end
	if eff.cloakLink then
		table.insert(parts, string.format("cloak %.0f s", eff.selfDur or 2)) -- Vanishing Act
	end
	if eff.status then
		table.insert(
			parts,
			eff.status .. (if eff.statusDur then string.format(" %.1f s", eff.statusDur) else "")
		)
	end
	if eff.slot ~= "basic" then
		table.insert(parts, string.format("%.0f s cd", eff.cd))
	end
	return table.concat(parts, ", ")
end

local function pips(rank: number, max: number): string
	local s = ""
	for i = 1, max do
		s ..= if i <= rank then "●" else "○"
	end
	return s
end

local refresh: () -> ()

local function equip(id: string)
	local row = A.list[id]
	local h = State.hero
	if row.slot == "super" then
		if not AbilityRules.superUnlocked(Config, h.level) then
			notice(REASONS["super locked"])
			return
		end
		draft.super = id
		selectedSlot = 5
	elseif row.slot == "skill" then
		local slots = AbilityRules.skillSlots(Config, h.level)
		local existing = table.find(draft.skills, id)
		if existing then
			table.remove(draft.skills, existing)
		end
		local at = math.min(selectedSlot, slots)
		if at > #draft.skills + 1 then
			at = #draft.skills + 1
		end
		if at > slots then
			notice(REASONS["too many skills"])
			return
		end
		draft.skills[at] = id
		selectedSlot = math.min(slots, at + 1)
	end
	refresh()
end

-- (Lane B, after polish pass 46) does the next rank change any number of this skill? Rank 2's +10% is the damage
-- numbers' only (AbilityRules.RANKED), so 41 buff, shield, heal, wall and travel skills gain nothing from it: their
-- RANK UP asks a second tap first, naming the rank that opens the mods
local function changes(a: any, b: any): boolean
	for k, v in a do
		local w = b[k]
		if k == "rank" then
			continue -- the rank itself
		elseif type(v) == "number" and w ~= v then
			return true
		elseif type(v) == "table" and type(w) == "table" then
			for i, x in v do
				if type(x) == "number" and w[i] ~= x then
					return true
				elseif type(x) == "table" and type(w[i]) == "table" then
					for j, y in x do
						if type(y) == "number" and w[i][j] ~= y then
							return true
						end
					end
				end
			end
		end
	end
	for k, w in b do
		if type(w) == "number" and a[k] == nil then
			return true
		end
	end
	return false
end
local armedRank: { [string]: number } = {}

local function card(id: string, order: number): Frame
	local h = State.hero
	local row = A.list[id]
	local isWeapon = AbilityRules.isWeapon(row)
	local wOpen = isWeapon and AbilityRules.weaponOpen(Config, row, h.weaponMastery)
	local rank = if isWeapon
		then (if wOpen then AbilityRules.weaponRank(h.ranks, id) else 0)
		else h.ranks[id] or 0
	local eff = AbilityRules.effective(Config, id, math.max(rank, 1), h.mods[id])
	local unlocked = if isWeapon
		then wOpen
		else AbilityRules.setUnlocked(Config, h.level, row.set, h.startSet, h.paths)
	local f = Kit.frame({
		Name = id,
		LayoutOrder = order,
		BackgroundColor3 = if unlocked then Kit.color.paper else Color3.fromRGB(150, 150, 160),
	})
	Kit.stroke(f, rgb(A.setColor[row.set]), 3)
	-- gap-icons (2026-11-19): the power's comic icon at the top left; the name and cost move over for it
	local icon = Kit.icon("ability", id, {
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.fromOffset(6, 4),
		ImageTransparency = if unlocked then 0 else 0.45,
	})
	local textX = if icon then 50 else 6
	if icon then
		icon.Parent = f
	end
	local title = Kit.label({
		Text = string.upper(row.name),
		Size = UDim2.new(1, -textX - 6, 0, 22),
		Position = UDim2.fromOffset(textX, 4),
		TextXAlignment = Enum.TextXAlignment.Left,
		maxText = 20,
	})
	title.Parent = f
	local tag = if isWeapon
		then string.format("%s KEY", row.weaponKey or "")
		elseif row.slot == "basic" then "BASIC"
		elseif row.slot == "super" then "SUPER"
		elseif row.travel then string.format("TRAVEL  %d PTS", row.pts)
		else string.format("%d PTS", row.pts)
	local sub = Kit.label({
		Text = tag .. "   " .. (if row.slot == "basic" then "" else pips(rank, AbilityRules.maxRank(row))),
		Size = UDim2.new(1, -textX - 6, 0, 16),
		Position = UDim2.fromOffset(textX, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Kit.bodyFont,
		TextColor3 = Kit.color.muted,
		maxText = 13,
	})
	sub.Parent = f
	local desc = Kit.label({
		Text = describe(eff),
		Size = UDim2.new(1, -12, 0, 30),
		Position = UDim2.fromOffset(6, 44),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Font = Kit.bodyFont,
		maxText = 12,
	})
	desc.Parent = f
	if isWeapon and not unlocked then
		local lock = Kit.label({
			-- (Lane B, after polish pass 28) the weapon's progress too: "MASTERY 12/25 OPENS IT"
			Text = string.format(
				"MASTERY %d/%d OPENS IT",
				AbilityRules.masteryLevel(Config, h.weaponMastery),
				Config.Weapons.mastery.skills[row.weaponKey] or 0
			),
			Size = UDim2.new(1, -12, 0, 22),
			Position = UDim2.new(0, 6, 1, -28),
			maxText = 16,
		})
		lock.Parent = f
		return f
	end
	if not isWeapon and (not unlocked or (row.set ~= h.startSet and row.slot ~= "skill")) then
		local lock = Kit.label({
			Text = if unlocked
				then "MAIN PATH ONLY"
				else string.format(
					"LOCKED: LEVEL %d",
					if AbilityRules.isCross(Config, row.set, h.startSet)
						then A.crossLevel or 0
						else A.borrowLevel
				),
			Size = UDim2.new(1, -12, 0, 22),
			Position = UDim2.new(0, 6, 1, -28),
			maxText = 16,
		})
		lock.Parent = f
		return f
	end
	if row.slot ~= "basic" then
		local ok, reason, pts, cr = AbilityRules.canRank(Config, h, id, Config.Dev.freeRankCredits)
		local cost = if cr > 0
			then string.format("%d PT %s CR", pts, Kit.comma(cr))
			else string.format("%d PT", pts)
		local label = if rank == 0 then "LEARN " .. cost else "RANK UP " .. cost
		if reason == "max rank" then
			label = "MAX"
		end
		local rb = Kit.button({
			pending = true,
			Text = label,
			Size = UDim2.new(0.5, -9, 0, 40), -- phone pass: a 40 px tap target, two lines
			Position = UDim2.new(0, 6, 1, -44),
			TextWrapped = true,
			BackgroundColor3 = if ok then Kit.color.gold else Color3.fromRGB(190, 190, 195),
			maxText = 14,
		}, function()
			if ok then
				local modAt = if row.slot == "super" then 2 else 3
				local same = rank >= 1
					and rank + 1 < modAt
					and not changes(eff, AbilityRules.effective(Config, id, rank + 1, h.mods[id]))
				if same and os.clock() - (armedRank[id] or -math.huge) > 4 then
					armedRank[id] = os.clock()
					notice(
						string.format(
							"Rank %d changes no number on %s: rank %d opens its mods. Tap again to rank up.",
							rank + 1,
							row.name,
							modAt
						)
					)
					Kit.settle() -- nothing was sent: the button is itself again for the second tap
					return
				end
				armedRank[id] = nil
				Net.send("SkillsRank", row.num)
			else
				notice(REASONS[reason or ""] or "Can't rank that yet")
			end
		end)
		rb.Parent = f
		local eb = if isWeapon
			then Kit.label({
				Text = "ON " .. (row.weaponKey or ""),
				Size = UDim2.new(0.5, -9, 0, 40),
				Position = UDim2.new(0.5, 3, 1, -44),
				maxText = 14,
			})
			else Kit.button({
				Text = if rank > 0 then "EQUIP" else "-",
				Size = UDim2.new(0.5, -9, 0, 40),
				Position = UDim2.new(0.5, 3, 1, -44),
				BackgroundColor3 = if rank > 0
					then rgb(A.setColor[row.set])
					else Color3.fromRGB(190, 190, 195),
				maxText = 14,
			}, function()
				if rank > 0 then
					equip(id)
				else
					notice(REASONS["not learned"])
				end
			end)
		eb.Parent = f
		-- mods at rank 3 (rank 2 for supers)
		local modRank = if row.slot == "super" then 2 else 3
		if row.mods and rank >= modRank then
			for k, mod in row.mods do
				local picked = h.mods[id] == k
				local mb = Kit.button({
					pending = true,
					Text = mod.name,
					Size = UDim2.new(0.5, -9, 0, 24),
					Position = UDim2.new((k - 1) * 0.5, if k == 1 then 6 else 3, 1, -66),
					BackgroundColor3 = if picked
						then Color3.fromRGB(127, 195, 139)
						else Color3.fromRGB(225, 225, 230),
					maxText = 12,
				}, function()
					Net.send("SkillsMod", row.num, k)
				end)
				mb.Parent = f
			end
		end
	end
	return f
end

-- side-content: a mobility training card: rank n of the hero's pick (or the pick's summary card, n = 0)
local function rankCard(pick: string, n: number, order: number): Frame
	local h = State.hero
	local M = Config.Move
	local m = M.mobility[pick]
	local have = MoveRanks.rankOf(M, h.mobRanks, pick)
	local f = Kit.frame({
		Name = "Rank" .. n,
		LayoutOrder = order,
		BackgroundColor3 = if n == 0 or n <= have then Kit.color.paper else Color3.fromRGB(205, 205, 212),
	})
	Kit.stroke(f, if n > 0 and n <= have then Kit.color.gold else Color3.fromRGB(114, 151, 203), 3)
	local function line(t: string, y: number, h2: number, muted: boolean?, font: Enum.Font?)
		local l = Kit.label({
			Text = t,
			Size = UDim2.new(1, -12, 0, h2),
			Position = UDim2.fromOffset(6, y),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
			TextColor3 = if muted then Kit.color.muted else Kit.color.ink,
			Font = font or Kit.bodyFont,
			maxText = 13,
		})
		l.Parent = f
		return l
	end
	if n == 0 then
		line(string.upper(m.name), 4, 22, false, Kit.font)
		line(
			string.format(
				"TRAINED %s  %d / %d",
				pips(have, MoveRanks.max(M, pick)),
				have,
				MoveRanks.max(M, pick)
			),
			28,
			18,
			true
		)
		line(
			"Each rank makes " .. m.name .. " faster or stronger for good. Earned with level and Credits.",
			50,
			56
		)
		-- the pick's level perk in place of the swap note (2026-11-23, nate: "i didnt realize my level also makes
		-- my mobility better"): greyed until the level, UNLOCKED after
		local at, text = MoveMath.levelPerk(M, pick)
		if at and text then
			local got = (h.level or 1) >= at
			line(
				string.format("LEVEL %d: %s%s", at, text, if got then " (UNLOCKED)" else ""),
				108,
				36,
				not got,
				Kit.font
			)
		else
			line("Swap picks free in the creator; every pick keeps its own ranks.", 108, 36, true)
		end
		return f
	end
	local row = m.ranks[n]
	local lv, cost = MoveRanks.needs(M, n)
	line(string.format("RANK %d  %s", n, string.upper(row.name)), 4, 22, false, Kit.font)
	line(row.text, 28, 38)
	line(string.format("LEVEL %d   %s CREDITS", lv, Kit.comma(cost)), 70, 18, true)
	local ok, reason = MoveRanks.canTrain(M, h.mobRanks, pick, h.level, h.credits or 0)
	local label = if n <= have
		then "TRAINED"
		elseif n > have + 1 then string.format("AFTER RANK %d", n - 1)
		elseif reason == "level" then string.format("LEVEL %d", lv)
		elseif reason == "credits" then "NEED CREDITS"
		else "TRAIN"
	local b = Kit.button({
		pending = n == have + 1 and ok,
		Text = label,
		Size = UDim2.new(1, -12, 0, 40),
		Position = UDim2.new(0, 6, 1, -44),
		BackgroundColor3 = if n == have + 1 and ok
			then Kit.color.gold
			elseif n <= have then Color3.fromRGB(127, 195, 139)
			else Color3.fromRGB(190, 190, 195),
		maxText = 14,
	}, function()
		if n == have + 1 and ok then
			Net.send("MoveTrain")
		elseif n == have + 1 then
			notice(REASONS[reason or ""] or "Can't train that yet")
		end
	end)
	b.Parent = f
	return f
end

-- The mobility upgrade rework (nate 2026-11-20): a choice rank's two moves, one card each (its icon, name and what it
-- does). Trained: PICK sends MoveChoose (the first pick anywhere; a swap at a safehouse or HQ, the server checks);
-- the picked one is gold. Not trained yet: the card says which rank opens it.
local function moveCard(pick: string, rank: number, k: number, order: number): Frame
	local h = State.hero
	local M = Config.Move
	local id = (MoveRanks.options(M, pick, rank) or {})[k]
	local mv = id and M.moves[id]
	local picked = MoveRanks.picked(M, h.mobMoves, pick, rank)
	local trained = MoveRanks.rankOf(M, h.mobRanks, pick) >= rank
	local f = Kit.frame({
		Name = "Move" .. rank .. "_" .. k,
		LayoutOrder = order,
		BackgroundColor3 = if picked == k then Color3.fromRGB(223, 212, 171) else Kit.color.paper,
	})
	Kit.stroke(f, if picked == k then Kit.color.gold else Color3.fromRGB(114, 151, 203), 3)
	if not mv then
		return f
	end
	local icon = Kit.icon("mobmove", id, {
		Name = "MoveIcon",
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.fromOffset(6, 6),
	})
	if icon then
		icon.Parent = f
	end
	local left = if icon then 52 else 6
	local name = Kit.label({
		Name = "MoveName",
		Text = string.format("RANK %d  %s", rank, string.upper(mv.name)),
		Size = UDim2.new(1, -left - 6, 0, 40),
		Position = UDim2.fromOffset(left, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Font = Kit.font,
		maxText = 13,
	})
	name.Parent = f
	local text = Kit.label({
		Name = "MoveText",
		Text = mv.text,
		Size = UDim2.new(1, -12, 0, 30),
		Position = UDim2.fromOffset(6, 46),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Font = Kit.bodyFont,
		maxText = 11,
	})
	text.Parent = f
	-- how to set it off, in words for this device's buttons (PC keys, the pad's buttons or the touch buttons)
	local how = Kit.label({
		Name = "MoveHow",
		Text = MoveActs.howTo(
			M,
			id,
			InputController.device,
			InputController.moveKeys(InputController.device)
		),
		Size = UDim2.new(1, -12, 0, 28),
		Position = UDim2.fromOffset(6, 76),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		TextColor3 = Color3.fromRGB(49, 79, 128),
		Font = Kit.font,
		maxText = 10,
	})
	how.Parent = f
	local label = if not trained
		then string.format("RANK %d FIRST", rank)
		elseif picked == k then "PICKED"
		elseif picked == 0 then "PICK"
		else "SWAP"
	local b = Kit.button({
		pending = trained and picked ~= k,
		Text = label,
		Size = UDim2.new(1, -12, 0, 40),
		Position = UDim2.new(0, 6, 1, -44),
		BackgroundColor3 = if picked == k
			then Color3.fromRGB(127, 195, 139)
			elseif trained then Kit.color.gold
			else Color3.fromRGB(190, 190, 195),
		maxText = 14,
	}, function()
		if trained and picked ~= k then
			Net.send("MoveChoose", rank, k)
		elseif not trained then
			notice(string.format("Train rank %d to pick a move", rank))
		end
	end)
	b.Parent = f
	return f
end

-- gap-icons: a loadout slot shows its power's icon at the left, the name beside it (no icon: the name alone)
local function slotIcon(b: TextButton, id: string?)
	local pad = b:FindFirstChildOfClass("UIPadding") -- Kit.button's own (8 px a side)
	local icon = b:FindFirstChild("SlotIcon") :: ImageLabel?
	local on = id ~= nil and Kit.iconCell("ability", id) ~= nil
	if on and not icon then
		local made = Kit.icon("ability", id, {
			Name = "SlotIcon",
			AnchorPoint = Vector2.new(0, 0.5),
			Size = UDim2.fromOffset(40, 40),
			ZIndex = b.ZIndex,
		}) :: ImageLabel
		made.Parent = b
		icon = made
	end
	if icon and on and id then
		Kit.setIcon(icon, "ability", id)
	end
	-- a phone's slots are too narrow for icon and name: the icon alone, centred (the cards above name it)
	local alone = on and Kit.compact()
	if alone then
		b.Text = ""
	end
	local left = if on and not alone then 52 else 8
	if pad and pad.PaddingLeft.Offset ~= left then
		pad.PaddingLeft = UDim.new(0, left)
		if b:FindFirstChild("InkLine") then
			Kit.ink(b) -- re-place the ink shadow (it undoes the padding)
		end
	end
	if icon then
		icon.Visible = on
		icon.AnchorPoint = if alone then Vector2.new(0.5, 0.5) else Vector2.new(0, 0.5)
		icon.Position = if alone
			then UDim2.fromScale(0.5, 0.5)
			else UDim2.new(0, 5 - (if pad then left else 0), 0.5, 0) -- 5 px in from the button's edge
	end
end

local function slotText(id: string?, lockedAt: number?): string
	if lockedAt then
		return string.format("LV %d", lockedAt)
	end
	if not id then
		return "+"
	end
	return string.upper(A.list[id].name)
end

-- one tab per path of the hero's archetype (rebuilt when the archetype changes)
local tabsClass: string? = nil
-- The path tabs' layout. They share one row evenly; on a phone, when one row would make a tab narrower than a thumb
-- (the Elemental's 7 since Sound, 2026-11-21, beside the loadout column), the tabs take two rows instead and the
-- cards move down by one row. With 9 (Energy, 2026-11-21) two rows of five still clear the tap minimum on the
-- smallest phone; should two rows ever fall under it, a third row is added (never a tab under minTap).
local TAB_GAP = 6
local TAB_H = 40
local tabsList: UIListLayout? = nil
sizeTabs = function()
	local frame = tabsFrame
	if not frame or not tabsClass then
		return
	end
	local paths = AbilityRules.paths(Config, tabsClass)
	local n = #paths
	local compact = Kit.compact()
	local fair = frame.AbsoluteSize.X / math.max(5, n) - TAB_GAP
	local twoRows = compact and n > 5 and fair < Config.Ui.phone.minTap + 8
	local rows = if twoRows then 2 else 1
	if twoRows and frame.AbsoluteSize.X / math.ceil(n / 2) - TAB_GAP < Config.Ui.phone.minTap then
		rows = 3
	end
	local perRow = if twoRows then math.ceil(n / rows) else math.max(5, n)
	local extra = (rows - 1) * (TAB_H + 4)
	if tabsList then
		tabsList.Parent = if twoRows then nil else frame
	end
	for i, set in paths do
		local b = tabButtons[set]
		if b then
			local row, col = (i - 1) // perRow, (i - 1) % perRow
			b.Size = UDim2.new(1 / perRow, -TAB_GAP, 0, TAB_H)
			b.Position = if twoRows then UDim2.new(col / perRow, 0, 0, row * (TAB_H + 4)) else UDim2.new()
		end
	end
	frame.Size = UDim2.new(frame.Size.X.Scale, frame.Size.X.Offset, 0, TAB_H + extra)
	if compact and grid then
		grid.Position = UDim2.fromOffset(10, 94 + extra)
		grid.Size = UDim2.new(1, -330, 1, -100 - extra)
	end
end
buildTabs = function()
	local classId = State.hero.classId
	if not tabsFrame or tabsClass == classId then
		return
	end
	tabsClass = classId
	for _, b in tabButtons do
		b:Destroy()
	end
	table.clear(tabButtons)
	local paths = AbilityRules.paths(Config, classId)
	for i, set in paths do
		local b = Kit.button({
			Text = string.upper(A.setName[set] or set),
			LayoutOrder = i,
			Size = UDim2.new(1 / math.max(5, #paths), -6, 1, 0), -- sizeTabs lays the row out (two rows on a narrow phone)
			TextWrapped = true, -- phone pass: two lines on a narrow tab
			maxText = 18,
		}, function()
			viewSet = set
			refresh()
		end)
		b.Parent = tabsFrame
		tabButtons[set] = b
	end
	sizeTabs()
	-- side-content: the MOBILITY tab sits in the header row, left of X (the path tabs keep their whole row on a phone)
	local T = Config.Ui.touchTarget
	local mb = Kit.button({
		Name = "MobilityTab",
		Text = "MOBILITY",
		Size = UDim2.fromOffset(112, T - 14),
		Position = UDim2.new(1, -T - 8 - 118, 0, 6),
		maxText = 22,
	}, function()
		viewSet = MOBILITY
		refresh()
	end)
	mb.Parent = panel
	tabButtons[MOBILITY] = mb
	-- weapon ranks (nate 2026-11-21, "Mix"): the WEAPON tab, left of MOBILITY: the carried weapon's Z X C V
	local wb = Kit.button({
		Name = "WeaponTab",
		Text = "WEAPON",
		Size = UDim2.fromOffset(112, T - 14),
		Position = UDim2.new(1, -T - 8 - 236, 0, 6),
		maxText = 22,
	}, function()
		viewSet = WEAPON
		refresh()
	end)
	wb.Parent = panel
	tabButtons[WEAPON] = wb
	-- the CLASSES tab, left of WEAPON: skills from every other archetype's paths (up to crossMax, from crossLevel)
	local cb = Kit.button({
		Name = "ClassesTab",
		Text = "CLASSES",
		Size = UDim2.fromOffset(112, T - 14),
		Position = UDim2.new(1, -T - 8 - 354, 0, 6),
		maxText = 22,
	}, function()
		viewSet = CROSS
		refresh()
	end)
	cb.Parent = panel
	tabButtons[CROSS] = cb
	-- a pad's LB / RB steps through the path tabs, then MOBILITY, WEAPON and CLASSES (console lane; Kit.padTabs)
	local order: { string } = table.clone(paths)
	for _, extra in { MOBILITY, WEAPON, CROSS } do
		table.insert(order, extra)
	end
	Kit.padTabs(panel, function(dir: number)
		local i = table.find(order, viewSet) or 1
		viewSet = order[(i - 1 + dir) % #order + 1]
		refresh()
		local b = tabButtons[viewSet]
		if b then
			GuiService.SelectedObject = b
		end
	end)
end

-- the carried weapon's ranked skills (Z X C V) in key order
local function weaponSkills(h: any): { string }
	local out = {}
	for _, key in Config.Weapons.keys do
		local id = "W" .. tostring(h.weapon or 0) .. key
		if A.list[id] then
			table.insert(out, id)
		end
	end
	return out
end

-- The BEAMS FROM pick's words: which way it is set, and which of your learned powers it changes
local function beamWords(): (string, string)
	local eyes = State.hero.beamFrom == EyeBeams.EYES
	local names = {}
	for id in State.hero.ranks or {} do
		local row = A.list[id]
		if EyeBeams.eligible(Config, row) then
			table.insert(names, row.name)
		end
	end
	table.sort(names)
	local which = if #names > 0 then table.concat(names, ", ") else "beam powers (none learned yet)"
	return if eyes then "BEAMS: EYES" else "BEAMS: HANDS", which
end

refresh = function()
	if not panel or not panel.Visible then
		return
	end
	local h = State.hero
	if beamButton then
		beamButton.Text = (beamWords())
		beamButton.BackgroundColor3 = if h.beamFrom == EyeBeams.EYES
			then Color3.fromRGB(201, 119, 100)
			else Kit.color.paper
	end
	header.Text = if Kit.compact()
		then string.format("LV %d  PTS %d", h.level, h.points or 0)
		else string.format("POWERS   LV %d   SKILL POINTS %d", h.level, h.points or 0)
	buildTabs()
	local borrowed = AbilityRules.borrowed(Config, h.ranks, h.startSet)
	for set, b in tabButtons do
		if set == MOBILITY then
			local pick = h.mobility or "flight"
			local r = MoveRanks.rankOf(Config.Move, h.mobRanks, pick)
			b.Text = string.format("MOBILITY %d/%d", r, MoveRanks.max(Config.Move, pick))
			b.BackgroundColor3 = if viewSet == MOBILITY then Kit.color.gold else Color3.fromRGB(210, 210, 215)
			continue
		end
		if set == CROSS then
			local A2 = Config.Abilities
			b.Text = if h.level >= (A2.crossLevel or 0)
				then string.format(
					"CLASSES %d/%d",
					AbilityRules.crossBorrowed(Config, h.ranks, h.startSet),
					A2.crossMax or 0
				)
				else string.format("CLASSES LV%d", A2.crossLevel or 0)
			b.BackgroundColor3 = if viewSet == CROSS then Kit.color.gold else Color3.fromRGB(210, 210, 215)
			continue
		end
		if set == WEAPON then
			local total = 0
			for _, wid in weaponSkills(h) do
				if AbilityRules.weaponOpen(Config, A.list[wid], h.weaponMastery) then
					total += AbilityRules.weaponRank(h.ranks, wid)
				end
			end
			b.Text = string.format("WEAPON %d/%d", total, 5 * #weaponSkills(h))
			b.BackgroundColor3 = if viewSet == WEAPON then Kit.color.gold else Color3.fromRGB(210, 210, 215)
			continue
		end
		local open = AbilityRules.setUnlocked(Config, h.level, set, h.startSet, h.paths)
		-- a Hero Pass path not claimed yet (Gale, 2026-11-23) says where it comes from instead of a level
		local passLocked = set ~= h.startSet and not AbilityRules.pathOwned(Config, set, h.paths)
		local name = string.upper(A.setName[set] or set)
		-- six or seven path tabs (the Elemental since Nature, the Mystic since Dark, seven since Sound and Reality, 2026-11-21) are too narrow on a phone for the counts: there each
		-- shows its name alone, a locked one greyed darker (the path's card still says what it needs)
		local narrow = Kit.compact() and tabsClass ~= nil and #AbilityRules.paths(Config, tabsClass) > 5
		b.Text = if narrow
			then name
			elseif set == h.startSet then name .. " (MAIN)"
			elseif open then string.format("%s  %d/%d", name, borrowed, A.borrowMax)
			elseif passLocked then name .. " PASS"
			else string.format("%s LV%d", name, A.borrowLevel)
		b.BackgroundColor3 = if set == viewSet
			then rgb(A.setColor[set])
			elseif narrow and not open and set ~= h.startSet then Color3.fromRGB(150, 150, 158)
			else Color3.fromRGB(210, 210, 215)
	end
	for i, b in loadoutTabs do
		local locked = i == 2 and h.level < A.secondLoadoutLevel
		b.Text = if locked then string.format("LOADOUT 2 (LV %d)", A.secondLoadoutLevel) else "LOADOUT " .. i
		b.BackgroundColor3 = if i == draftIndex then Kit.color.gold else Color3.fromRGB(210, 210, 215)
	end
	local used = AbilityRules.loadoutPoints(Config, draft.skills)
	budget.Text = string.format(
		"BUDGET %d / %d   MAIN PATH %s",
		used,
		A.loadoutCap,
		string.upper(A.setName[draft.set] or draft.set)
	)
	budget.TextColor3 = if used > A.loadoutCap then Color3.fromRGB(202, 119, 107) else Kit.color.paper
	local slots = AbilityRules.skillSlots(Config, h.level)
	for i, b in slotButtons do
		local lockedAt = if i > slots then A.slotLevels[i] else nil
		b.Text = slotText(draft.skills[i], lockedAt)
		slotIcon(b, if lockedAt then nil else draft.skills[i])
		b.BackgroundColor3 = if i == selectedSlot then Kit.color.gold else Kit.color.paper
	end
	superButton.Text =
		slotText(draft.super, if AbilityRules.superUnlocked(Config, h.level) then nil else A.superLevel)
	slotIcon(superButton, if AbilityRules.superUnlocked(Config, h.level) then draft.super else nil)
	superButton.BackgroundColor3 = if selectedSlot == 5 then Kit.color.gold else Kit.color.paper
	local left = math.max(0, h.respecIn or 0)
	respecButton.Text = if left > 0 then string.format("RESPEC %s", Kit.time(left)) else "RESPEC"
	for _, c in grid:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local n = 0
	if viewSet == MOBILITY then
		local pick = h.mobility or "flight"
		local order = 0
		for r = 0, MoveRanks.max(Config.Move, pick) do
			order += 1
			rankCard(pick, r, order).Parent = grid
			-- a choice rank's two moves follow its card
			if MoveRanks.options(Config.Move, pick, r) then
				for k = 1, 2 do
					order += 1
					moveCard(pick, r, k, order).Parent = grid
				end
			end
		end
		return
	end
	if viewSet == CROSS then
		local k = 0
		for _, id in A.order do
			local row = A.list[id]
			if row.slot == "skill" and AbilityRules.isCross(Config, row.set, h.startSet) then
				k += 1
				card(id, k).Parent = grid
			end
		end
		return
	end
	if viewSet == WEAPON then
		for i, id in weaponSkills(h) do
			card(id, i).Parent = grid
		end
		return
	end
	for _, id in A.order do
		if A.list[id].set == viewSet then
			n += 1
			card(id, n).Parent = grid
		end
	end
end

local function loadDraft(index: number)
	local h = State.hero
	local l = (h.loadouts and h.loadouts[index]) or h.loadout
	draftIndex = index
	draft = { set = l.set or h.setId, skills = table.clone(l.skills or {}), super = l.super }
	viewSet = draft.set
	selectedSlot = math.min(#draft.skills + 1, math.max(1, AbilityRules.skillSlots(Config, h.level)))
end

local function save()
	local function num(id: string?): number
		return if id then A.list[id].num else 0
	end
	local setNum = table.find(A.sets, draft.set) or 1
	local s = draft.skills
	Net.send("HeroLoadout", draftIndex, setNum, num(s[1]), num(s[2]), num(s[3]), num(s[4]), num(draft.super))
end

function LoadoutScreen.open()
	loadDraft(State.hero.loadoutIndex or 1)
	Kit.opening("LoadoutScreen", panel, LoadoutScreen.close, true)
	panel.Visible = true
	refresh()
end

function LoadoutScreen.close()
	panel.Visible = false
end

function LoadoutScreen.toggle()
	if panel.Visible then
		LoadoutScreen.close()
	else
		LoadoutScreen.open()
	end
end

function LoadoutScreen.init()
	gui = Kit.screen("Loadout", 5)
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
	panel.Parent = gui
	header = Kit.label({
		Text = "POWERS",
		Size = UDim2.new(1, -450, 0, 34), -- room for the CLASSES, WEAPON and MOBILITY tabs beside X
		Position = UDim2.fromOffset(14, 8),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Kit.color.gold,
		maxText = 30,
	})
	header.Parent = panel
	local close = Kit.button({
		Text = "X",
		Size = UDim2.fromOffset(Config.Ui.touchTarget, Config.Ui.touchTarget - 10),
		Position = UDim2.new(1, -Config.Ui.touchTarget - 8, 0, 6),
		BackgroundColor3 = Kit.color.paper,
	}, LoadoutScreen.close)
	close.Parent = panel
	-- set tabs
	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Size = UDim2.new(1, -20, 0, 40)
	tabs.Position = UDim2.fromOffset(10, 48)
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.Padding = UDim.new(0, TAB_GAP)
	tl.SortOrder = Enum.SortOrder.LayoutOrder
	tl.Parent = tabs
	tabsList = tl
	tabs.Parent = panel
	tabsFrame = tabs
	-- the cards
	grid = Instance.new("ScrollingFrame")
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Size = UDim2.new(1, -20, 1, -250)
	grid.Position = UDim2.fromOffset(10, 94)
	grid.ScrollBarThickness = 6
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(220, 150)
	gl.CellPadding = UDim2.fromOffset(8, 8)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	grid.Parent = panel
	-- the loadout row
	local bottom = Instance.new("Frame")
	bottom.BackgroundTransparency = 1
	bottom.Size = UDim2.new(1, -20, 0, 150)
	bottom.Position = UDim2.new(0, 10, 1, -152)
	bottom.Parent = panel
	budget = Kit.label({
		Text = "",
		Size = UDim2.new(1, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Kit.color.paper,
		maxText = 20,
	})
	budget.Parent = bottom
	for i = 1, 2 do
		local b = Kit.button({
			Text = "LOADOUT " .. i,
			Size = UDim2.fromOffset(170, 28),
			Position = UDim2.new(1, -350 + (i - 1) * 176, 0, 0),
			maxText = 14,
		}, function()
			if i == 2 and State.hero.level < A.secondLoadoutLevel then
				notice(REASONS["second loadout locked"])
				return
			end
			loadDraft(i)
			refresh()
		end)
		b.Parent = bottom
		loadoutTabs[i] = b
	end
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 56)
	row.Position = UDim2.fromOffset(0, 30)
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.Padding = UDim.new(0, 6)
	rl.Parent = row
	row.Parent = bottom
	for i = 1, 4 do
		local b = Kit.button({
			Text = "+",
			Size = UDim2.new(0.18, -6, 1, 0),
			BackgroundColor3 = Kit.color.paper,
			TextWrapped = true,
			maxText = 14,
		}, function()
			if selectedSlot == i and draft.skills[i] then
				table.remove(draft.skills, i) -- a second tap clears the slot
			end
			selectedSlot = i
			refresh()
		end)
		b.Parent = row
		slotButtons[i] = b
	end
	superButton = Kit.button({
		Text = "+",
		Size = UDim2.new(0.22, -6, 1, 0),
		BackgroundColor3 = Kit.color.paper,
		TextWrapped = true,
		maxText = 14,
	}, function()
		if selectedSlot == 5 and draft.super then
			draft.super = nil
		end
		selectedSlot = 5
		refresh()
	end)
	superButton.Parent = row
	noticeLabel = Kit.label({
		Text = "Tap a slot, then EQUIP a power. Skills come from any unlocked set.",
		Size = UDim2.new(0.6, 0, 0, 24),
		Position = UDim2.fromOffset(0, 92),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Kit.color.muted,
		Font = Kit.bodyFont,
		maxText = 14,
	})
	noticeLabel.Parent = bottom
	local primary = Kit.button({
		Text = "SET PRIMARY",
		Size = UDim2.fromOffset(150, 40),
		Position = UDim2.new(1, -470, 1, -42),
		BackgroundColor3 = Kit.color.paper,
		maxText = 16,
	}, function()
		if
			not AbilityRules.setUnlocked(
				Config,
				State.hero.level,
				viewSet,
				State.hero.startSet,
				State.hero.paths
			)
		then
			notice(
				REASONS[if AbilityRules.pathOwned(Config, viewSet, State.hero.paths)
					then "set locked"
					else "pass path"]
			)
			return
		end
		draft.set = viewSet -- the primary set gives the basic attack and the look
		refresh()
	end)
	primary.Visible = false -- the main path is set in the creator (one free change before level 10)
	primary.Parent = bottom
	-- eye beams (2026-11-21, Shared.EyeBeams): where the beam powers fire from, a look only (same damage, range and
	-- cost); one tap flips it, the server saves it and answers with HeroState
	beamButton = Kit.button({
		Text = "BEAMS: HANDS",
		Size = UDim2.fromOffset(150, 48),
		Position = UDim2.new(1, -470, 1, -50),
		BackgroundColor3 = Kit.color.paper,
		maxText = 16,
	}, function()
		local nextV = if State.hero.beamFrom == EyeBeams.EYES then EyeBeams.HANDS else EyeBeams.EYES
		Net.send("HeroBeamFrom", nextV)
		local _, which = beamWords()
		notice(
			(if nextV == EyeBeams.EYES then "Eye beams: " else "Hand beams: ") .. which .. " (looks only)",
			true
		)
	end)
	beamButton.Parent = bottom
	respecButton = Kit.button({
		pending = true,
		Text = "RESPEC",
		Size = UDim2.fromOffset(150, 40),
		Position = UDim2.new(1, -312, 1, -42),
		BackgroundColor3 = Color3.fromRGB(207, 143, 125),
		maxText = 16,
	}, function()
		Net.send("SkillsRespec")
	end)
	respecButton.Parent = bottom
	local saveB = Kit.button({
		Text = "SAVE",
		Size = UDim2.fromOffset(150, 40),
		Position = UDim2.new(1, -154, 1, -42),
		BackgroundColor3 = Color3.fromRGB(127, 195, 139),
		maxText = 18,
	}, save)
	saveB.Parent = bottom

	-- phone pass: the panel fits the screen (Kit.fit); on a phone the loadout row becomes a column on the
	-- right so the cards keep the height to scroll, and every button stays a thumb's size
	budget.TextWrapped = true
	noticeLabel.TextWrapped = true
	Kit.fit(panel, 600, 286, 980, 720)
	local function place()
		local compact = Kit.compact()
		for i, b in loadoutTabs do
			b.Size = if compact then UDim2.new(0.5, -3, 0, 40) else UDim2.fromOffset(170, 40)
			b.Position = if compact
				then UDim2.new((i - 1) * 0.5, (i - 1) * 3, 0, 38)
				else UDim2.new(1, -350 + (i - 1) * 176, 0, 0)
		end
		for _, b in slotButtons do
			b.Size = if compact then UDim2.new(0.2, -5, 1, 0) else UDim2.new(0.18, -6, 1, 0)
		end
		superButton.Size = if compact then UDim2.new(0.2, -5, 1, 0) else UDim2.new(0.22, -6, 1, 0)
		if compact then
			tabs.Size = UDim2.new(1, -330, 0, 40)
			grid.Size = UDim2.new(1, -330, 1, -100)
			bottom.Position = UDim2.new(1, -310, 0, 56) -- (phone pass 2026-11-23) clear of the top row's buttons
			bottom.Size = UDim2.new(0, 300, 1, -62)
			budget.Size = UDim2.new(1, 0, 0, 34)
			row.Position = UDim2.fromOffset(0, 82)
			row.Size = UDim2.new(1, 0, 0, 48)
			noticeLabel.Position = UDim2.fromOffset(0, 134)
			noticeLabel.Size = UDim2.new(1, 0, 0, 40)
			-- RESPEC, BEAMS and SAVE share the bottom row, a third each (thumb-sized, clear of the notice)
			respecButton.Size = UDim2.new(1 / 3, -4, 0, 44)
			respecButton.Position = UDim2.new(0, 0, 1, -44)
			beamButton.Size = UDim2.new(1 / 3, -4, 0, 44)
			beamButton.Position = UDim2.new(1 / 3, 2, 1, -44)
			saveB.Size = UDim2.new(1 / 3, -4, 0, 44)
			saveB.Position = UDim2.new(2 / 3, 4, 1, -44)
		else
			tabs.Size = UDim2.new(1, -20, 0, 40)
			grid.Size = UDim2.new(1, -20, 1, -250)
			grid.Position = UDim2.fromOffset(10, 94)
			bottom.Position = UDim2.new(0, 10, 1, -152)
			bottom.Size = UDim2.new(1, -20, 0, 150)
			budget.Size = UDim2.new(1, -360, 0, 36)
			row.Position = UDim2.fromOffset(0, 40)
			row.Size = UDim2.new(1, 0, 0, 50)
			noticeLabel.Position = UDim2.fromOffset(0, 96)
			noticeLabel.Size = UDim2.new(1, -480, 0, 50) -- clear of BEAMS, RESPEC and SAVE
			respecButton.Size = UDim2.fromOffset(150, 44)
			respecButton.Position = UDim2.new(1, -312, 1, -46)
			beamButton.Size = UDim2.fromOffset(150, 48)
			beamButton.Position = UDim2.new(1, -470, 1, -50)
			saveB.Size = UDim2.fromOffset(150, 44)
			saveB.Position = UDim2.new(1, -154, 1, -46)
		end
		sizeTabs()
	end
	place()
	Kit.LayoutChanged:Connect(function()
		place()
		refresh() -- the slots' icon-only phone look follows the screen size
	end)

	InputController.Pressed:Connect(function(action)
		if action == "Loadout" then
			LoadoutScreen.toggle()
		end
	end)
	State.Changed:Connect(refresh)
	-- side-content: a training answer (the TRAINED stamp plays from Juice; the screen redraws on HeroState)
	Net.listen("MoveTrained", function(d: any)
		if type(d) ~= "table" then
			return
		end
		if d.ok then
			local m = Config.Move.mobility[d.pick or ""]
			local row = m and m.ranks and m.ranks[d.rank]
			notice(string.format("Trained rank %d: %s", d.rank or 0, if row then row.name else ""), true)
			Juice.fire("moveTrain", nil, { name = if row then row.name else nil, mine = true })
		else
			notice(REASONS[d.reason or ""] or "Can't train that yet")
		end
	end)
	-- the mobility rework: a move picked or swapped (the card turns gold on HeroState)
	Net.listen("MoveChosen", function(d: any)
		if type(d) ~= "table" then
			return
		end
		if d.ok then
			notice("Move picked", true)
		else
			local why = ({
				rank = "Train that rank first",
				safehouse = "Swap moves at a safehouse or your HQ",
				same = "Already picked",
				combat = REASONS.combat, -- (after polish pass 40) a swap waits out a fight
			})[d.reason or ""]
			notice(why or "Can't pick that yet")
		end
	end)
	State.Notice:Connect(function(ok, reason)
		if ok then
			notice("Done", true)
		else
			notice(REASONS[reason or ""] or ("Not allowed: " .. tostring(reason)))
		end
	end)
end

return LoadoutScreen
