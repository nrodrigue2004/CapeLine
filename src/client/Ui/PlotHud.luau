-- PlotHud: the weekly villain plot's card (Everything Left 487; PlotClient, Config.Plots.text). Drawn on top of the
-- Journal's REP tab (drawInto): the plot's name, mastermind and headline, your side's goal and line (the Vigil and
-- the Syndicate each get their own), the city-wide tug bar (the Vigil's blue from the left, the Syndicate's red from
-- the right, each to its own next stage, the stage numbers on the ends), your points this week, the effort mark,
-- CLAIM (or what is still needed) and when the next plot starts. One column, full width, so it reads on a phone.
-- PLACEHOLDER look until the UI pass: Kit frames.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Kit = require(script.Parent.Kit)
local PlotClient = require(script.Parent.Parent.Controllers.PlotClient)

local PlotHud = {}
PlotHud.Changed = PlotClient.Changed -- the Journal redraws when the bar comes in

local P = Config.Plots
local PT = P.text
local T = Config.Ui.touchTarget

local function label(
	parent: Instance,
	text: string,
	y: number,
	h: number,
	color: Color3?,
	font: Enum.Font?,
	max: number?
)
	local l = Kit.label({
		Text = text,
		Position = UDim2.fromOffset(10, y),
		Size = UDim2.new(1, -20, 0, h),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = color or Kit.color.ink,
		Font = font or Kit.font,
		TextWrapped = true,
		maxText = max or 18,
	})
	l.Parent = parent
	return l
end

local function stageText(stage: number): string
	return if stage >= #P.stages then PT.maxed else string.format(PT.stage, stage + 1)
end

-- The REP tab's top card (LayoutOrder below the rep rows' 1, 2, 3)
function PlotHud.drawInto(body: Instance)
	local st = PlotClient.state
	local plot = PlotClient.plot()
	local box = Kit.frame({
		Name = "Plot",
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = -10,
		BackgroundColor3 = Kit.color.paper,
	})
	box.Parent = body
	if not st or not plot then
		local l = label(box, "Loading this week's plot...", 8, 30, Kit.color.muted, Kit.bodyFont, 14)
		l.Size = UDim2.new(1, -20, 0, 36)
		return
	end
	local villain = st.side == "s"
	local mineSide = if villain then plot.syndicate else plot.vigil
	local y = 6
	label(box, PT.title .. ": " .. string.upper(plot.name), y, 26, Kit.color.ink, Kit.font, 20)
	y += 28
	label(box, string.format(PT.mastermind, plot.villain), y, 18, Kit.color.muted, Kit.bodyFont, 14)
	y += 20
	label(
		box,
		string.upper(mineSide.goal) .. ": " .. mineSide.line,
		y,
		40,
		if villain then Kit.color.syndicate else Kit.color.vigil,
		Kit.bodyFont,
		14
	)
	y += 44
	-- the tug bar: Vigil from the left, Syndicate from the right, each half filled to its next stage
	local track = Kit.frame({
		Name = "Bar",
		Position = UDim2.fromOffset(10, y + 18),
		Size = UDim2.new(1, -20, 0, 16),
		BackgroundColor3 = Kit.color.ink,
		round = false,
	})
	track.Parent = box
	local vFill = Kit.frame({
		Name = "Vigil",
		Size = UDim2.fromScale(0.5 * math.clamp(st.vFrac or 0, 0, 1), 1),
		BackgroundColor3 = Kit.color.vigil,
		round = false,
	})
	vFill.Parent = track
	local sFill = Kit.frame({
		Name = "Syndicate",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.5 * math.clamp(st.sFrac or 0, 0, 1), 1),
		BackgroundColor3 = Kit.color.syndicate,
		round = false,
	})
	sFill.Parent = track
	local mid = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(0, 3, 1, 0),
		BackgroundColor3 = Kit.color.paper,
		round = false,
	})
	mid.Parent = track
	local left =
		label(box, PT.vigil .. "  " .. stageText(st.vStage or 0), y, 16, Kit.color.vigil, Kit.font, 14)
	left.Size = UDim2.new(0.5, -10, 0, 16)
	local right = label(
		box,
		stageText(st.sStage or 0) .. "  " .. PT.syndicate,
		y,
		16,
		Kit.color.syndicate,
		Kit.font,
		14
	)
	right.Position = UDim2.new(0.5, 0, 0, y)
	right.Size = UDim2.new(0.5, -10, 0, 16)
	right.TextXAlignment = Enum.TextXAlignment.Right
	y += 40
	local mine = if villain then st.mine.s or 0 else st.mine.v or 0
	label(box, string.format(PT.mine, mine), y, 18, Kit.color.ink, Kit.bodyFont, 14)
	y += 20
	if mine < P.effortPts then
		label(box, string.format(PT.effort, P.effortPts), y, 18, Kit.color.muted, Kit.bodyFont, 13)
		y += 20
	end
	if st.localOnly then
		label(box, PT.localOnly, y, 18, Kit.color.muted, Kit.bodyFont, 13)
		y += 20
	end
	local owed = st.owed or {}
	local can = (owed.credits or 0) > 0 or (owed.renown or 0) > 0 or (owed.xp or 0) > 0
	local b = Kit.button({
		Name = "Claim",
		Text = if can
			then string.format("%s  +%s CREDITS", PT.claim, Kit.comma(owed.credits or 0))
			else PT.nothing,
		Position = UDim2.fromOffset(10, y + 4),
		Size = UDim2.new(1, -20, 0, T - 8),
		BackgroundColor3 = if can then Kit.color.gold else Kit.color.muted,
		pending = can,
		maxText = 18,
	}, function()
		if can then
			PlotClient.claim()
		end
	end)
	b.Parent = box
	y += T
	local endsIn = (st.endsAt or 0) - (os.time() + PlotClient.clockOffset)
	label(
		box,
		string.format(PT.ends, Kit.time(math.max(0, endsIn))),
		y,
		18,
		Kit.color.muted,
		Kit.bodyFont,
		13
	)
	y += 24
	local pad = Kit.frame({
		Name = "Pad",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, y),
	})
	pad.Parent = box
end

-- The tracker row's lines while it shows (nil: not now)
function PlotHud.row(): (string?, string?, number?, string?)
	local st = PlotClient.state
	local plot = PlotClient.plot()
	if not st or not plot or os.clock() > PlotClient.showUntil then
		return nil
	end
	local villain = st.side == "s"
	return string.format(PT.row, string.upper(plot.name)),
		string.format(PT.rowSub, stageText(st.vStage or 0), stageText(st.sStage or 0)),
		if villain then st.sFrac else st.vFrac,
		st.side
end

function PlotHud.request()
	PlotClient.request()
end

return PlotHud
