-- JobHud: the Journal's JOBS tab (Everything Left 492; JobClient, Config.Jobs). One card a job: its name and line,
-- its rank and the bar to the next, its perks (the reached ones lit), and TAKE JOB (or YOUR JOB). Under them, with
-- the HQ Operator job picked, the OPS DESK: the slots (an op running with its time left, READY with COLLECT, or
-- free), then the ops on offer with their time, pay and SEND, and when the desk changes. One column, full width,
-- big buttons, so it works on a phone. Countdowns tick while the tab shows. PLACEHOLDER look until the UI pass.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local JobRules = require(Shared:WaitForChild("JobRules"))

local Kit = require(script.Parent.Kit)
local JobClient = require(script.Parent.Parent.Controllers.JobClient)

local J = Config.Jobs
local T = J.text
local TT = Config.Ui.touchTarget

local JobHud = {}
JobHud.Changed = JobClient.Changed

-- label -> server end time (the countdowns)
local timers: { [TextLabel]: { e: number, fmt: string } } = {}

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function clock(s: number): string
	s = math.max(0, math.floor(s))
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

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

local function card(body: Instance, order: number, h: number): Frame
	local f = Kit.frame({
		Size = UDim2.new(1, -8, 0, h),
		LayoutOrder = order,
		BackgroundColor3 = Kit.color.paper,
	})
	f.Parent = body
	return f
end

local function bar(parent: Instance, y: number, frac: number, color: Color3)
	local back = Kit.frame({
		Position = UDim2.fromOffset(10, y),
		Size = UDim2.new(1, -20, 0, 10),
		BackgroundColor3 = Kit.color.muted,
	})
	back.Parent = parent
	local fill = Kit.frame({ Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1), BackgroundColor3 = color })
	fill.Parent = back
end

local function jobCard(body: Instance, order: number, id: string, st: any)
	local def = J.jobs[id]
	local xp = st.xp[id] or 0
	local rank = JobRules.rank(Config, xp)
	local mine = st.pick == id
	local color = rgb(def.color)
	local perks = {}
	for r, p in def.perks do
		table.insert(perks, { r = r, text = p.text })
	end
	table.sort(perks, function(a, b)
		return a.r < b.r
	end)
	local h = 6 + 28 + 38 + 22 + 16 + #perks * 20 + 8 + TT + 10
	local f = card(body, order, h)
	if mine then
		Kit.stroke(f, color, 3)
	end
	local y = 6
	label(f, def.name .. "  ·  " .. string.format(T.rank, rank), y, 26, color, Kit.font, 22)
	y += 28
	label(f, def.line, y, 36, Kit.color.muted, Kit.bodyFont, 14)
	y += 38
	local need = J.ranks[rank + 1]
	label(
		f,
		if need then string.format(T.toNext, xp, need, rank + 1) else T.maxed,
		y,
		18,
		Kit.color.ink,
		Kit.bodyFont,
		13
	)
	y += 22
	local lo = J.ranks[rank]
	bar(f, y, if need then (xp - lo) / (need - lo) else 1, color)
	y += 16
	for _, p in perks do
		local got = rank >= p.r
		label(
			f,
			string.format("%s  R%d  %s", if got then "✓" else "·", p.r, p.text),
			y,
			18,
			if got then Kit.color.ink else Kit.color.muted,
			Kit.bodyFont,
			13
		)
		y += 20
	end
	y += 8
	local b = Kit.button({
		Text = if mine then T.current else T.pick,
		Position = UDim2.fromOffset(10, y),
		Size = UDim2.new(1, -20, 0, TT),
		BackgroundColor3 = if mine then color else Kit.color.gold,
		AutoButtonColor = not mine,
	}, function()
		if not mine then
			JobClient.pick(id)
		end
	end)
	b.Parent = f
end

local function opsDesk(body: Instance, order: number, st: any)
	local O = J.ops
	local now = JobClient.now()
	if st.pick ~= "Operator" then
		local f = card(body, order, 44)
		label(f, T.pickFirst, 10, 24, Kit.color.muted, Kit.bodyFont, 14)
		return
	end
	local anyReady = false
	local rows = 0
	for i = 1, 3 do
		rows += 1
		local s = st.ops[i]
		if s and now >= s.e then
			anyReady = true
		end
	end
	local f = card(body, order, 6 + 28 + rows * 24 + (if anyReady then TT + 8 else 0) + 26)
	local y = 6
	label(f, T.opsTitle, y, 26, Kit.color.ink, Kit.font, 22)
	y += 28
	for i = 1, 3 do
		local s = st.ops[i]
		local text, color = T.empty, Kit.color.muted
		if i > (st.slots or 1) then
			local at = 99
			for r, p in J.jobs.Operator.perks do
				if p.slots and p.slots >= i and r < at then
					at = r
				end
			end
			text = string.format(T.locked, at)
		elseif s then
			local def = O.list[s.o]
			local name = def and def.name or "?"
			if now >= s.e then
				text, color = name .. ": " .. T.ready, Kit.color.health
			else
				text, color = name .. ": " .. string.format(T.running, clock(s.e - now)), Kit.color.ink
			end
		end
		local l = label(f, string.format("%d.  %s", i, text), y, 20, color, Kit.bodyFont, 14)
		if s and now < s.e then
			timers[l] = { e = s.e, fmt = string.format("%d.  %s: ", i, O.list[s.o].name) .. T.running }
		end
		y += 24
	end
	if anyReady then
		local b = Kit.button({
			Text = T.collect,
			Position = UDim2.fromOffset(10, y),
			Size = UDim2.new(1, -20, 0, TT),
			BackgroundColor3 = Kit.color.health,
		}, JobClient.collect)
		b.Parent = f
		y += TT + 8
	end
	local l = label(
		f,
		string.format(T.newOps, clock((st.next or now) - now)),
		y,
		20,
		Kit.color.muted,
		Kit.bodyFont,
		13
	)
	timers[l] = { e = st.next or now, fmt = T.newOps }
	-- the offers, one card each
	local running: { [number]: boolean } = {}
	for i = 1, 3 do
		local s = st.ops[i]
		if s then
			running[s.o] = true
		end
	end
	for k, op in st.offers or {} do
		local def = O.list[op]
		if def then
			local c = card(body, order + k, 6 + 24 + 20 + 20 + TT + 10)
			local cy = 6
			label(c, string.upper(def.name), cy, 22, Kit.color.ink, Kit.font, 20)
			cy += 24
			label(c, def.line, cy, 18, Kit.color.muted, Kit.bodyFont, 13)
			cy += 20
			local f2 = JobClient.perk("Operator", "faster") or 1
			label(
				c,
				string.format(
					"%s  ·  +%d Credits  ·  +%d Dust",
					clock(def.minutes * 60 * f2),
					def.credits,
					def.dust
				),
				cy,
				18,
				Kit.color.ink,
				Kit.bodyFont,
				13
			)
			cy += 20
			local busy = running[op] == true
			local b = Kit.button({
				Text = if busy then T.running:format("…") else T.send,
				Position = UDim2.fromOffset(10, cy),
				Size = UDim2.new(1, -20, 0, TT),
				AutoButtonColor = not busy,
				BackgroundColor3 = if busy then Kit.color.muted else Kit.color.gold,
			}, function()
				if not busy then
					JobClient.dispatch(op)
				end
			end)
			b.Parent = c
		end
	end
end

-- The JOBS tab's cards
function JobHud.drawInto(body: Instance)
	table.clear(timers)
	local st = JobClient.state
	if not st then
		Kit.stateNote(body, "loading", "Loading your jobs...")
		return
	end
	for i, id in J.order do
		jobCard(body, i, id, st)
	end
	opsDesk(body, 10, st)
end

function JobHud.request()
	JobClient.request()
end

function JobHud.init()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		local now = JobClient.now()
		for l, t in timers do
			if not l.Parent then
				timers[l] = nil
			else
				l.Text = string.format(t.fmt, clock(t.e - now))
				if t.e <= now and not (t :: any).asked then
					(t :: any).asked = true
					JobClient.request() -- an op is done or the desk changed: the server's word redraws the tab
				end
			end
		end
	end)
end

return JobHud
