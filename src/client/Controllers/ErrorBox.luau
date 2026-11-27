-- ErrorBox (nate 2026-11-23: the Output panel isn't there for him; "make the game show its own on-screen error
-- text if something fails to load"). Studio only: every server error (ReplicatedStorage.ServerErrors, filled by the
-- server boot script's ScriptContext.Error from its first line) and every error on this device shows in a red box
-- at the top of the screen as it happens, the newest last, so a playtest screenshot carries the exact line.
-- Tap the box to hide it (a new error shows it again); COPY-FRIENDLY: plain code text, no wrapping tricks.
-- Never in a live server: players never see it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")

local ErrorBox = {}

local MAX = 2400 -- characters kept (the newest)
local text = ""
local box: TextButton? = nil
local seen: { [string]: number } = {}

local function show()
	if not box then
		local gui = Instance.new("ScreenGui")
		gui.Name = "ErrorBox"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 250
		gui.IgnoreGuiInset = true
		local b = Instance.new("TextButton")
		b.Name = "Box"
		b.AutoButtonColor = false
		b.AnchorPoint = Vector2.new(0.5, 0)
		b.Position = UDim2.new(0.5, 0, 0, 64)
		b.Size = UDim2.new(0.9, 0, 0, 220)
		b.BackgroundColor3 = Color3.fromRGB(90, 10, 16)
		b.BackgroundTransparency = 0.05
		b.TextColor3 = Color3.new(1, 1, 1)
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.TextYAlignment = Enum.TextYAlignment.Bottom
		b.TextWrapped = true
		b.TextTruncate = Enum.TextTruncate.None
		b.ClipsDescendants = true
		b.Font = Enum.Font.Code
		b.TextSize = 13
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 10)
		pad.PaddingTop = UDim.new(0, 8)
		pad.PaddingBottom = UDim.new(0, 8)
		pad.Parent = b
		b.Activated:Connect(function()
			b.Visible = false
		end)
		b.Parent = gui
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		box = b
	end
	local b = box :: TextButton
	b.Text = "ERROR (Studio only: screenshot this and send it; tap to hide)\n" .. text
	b.Visible = true
end

local function add(from: string, message: string, trace: string?)
	-- the same error over and over (a loop) is shown once with a count, not a wall of copies
	local key = from .. message
	seen[key] = (seen[key] or 0) + 1
	if seen[key] > 1 then
		if seen[key] == 2 or seen[key] % 25 == 0 then
			text = string.sub(text .. string.format("(%s again, x%d)\n", from, seen[key]), -MAX)
			show()
		end
		return
	end
	local where = trace and string.match(trace, "([^\n]+)") or ""
	text = string.sub(text .. string.format("[%s] %s\n  %s\n", from, message, where), -MAX)
	show()
end

function ErrorBox.init()
	if not RunService:IsStudio() then
		return
	end
	local log = ReplicatedStorage:WaitForChild("ServerErrors", 10) :: StringValue?
	if log then
		local last = ""
		local function read()
			local v = log.Value
			if v ~= last and v ~= "" then
				-- the server's log is the newest 3000 characters: show only what is new
				local new = if string.sub(v, 1, #last) == last then string.sub(v, #last + 1) else v
				last = v
				for line in string.gmatch(new, "[^\n]+") do
					if not string.find(line, "^Script ") and not string.find(line, "^Stack ") then
						add("server", line, nil)
					end
				end
			end
		end
		read()
		log.Changed:Connect(read)
	end
	ScriptContext.Error:Connect(function(message, trace)
		add("device", message, trace)
	end)
	-- (2026-11-27, nate's empty sky) no hero a while after joining says so, with the server's start step, so the
	-- screenshot carries the reason even when nothing threw an error
	task.delay(25, function()
		local player = Players.LocalPlayer
		if not player.Character then
			local step = ReplicatedStorage:GetAttribute("BootStep")
			add(
				"device",
				string.format(
					"No hero 25 s after joining. Server start step: %s%s",
					tostring(step or "none (the server script never ran)"),
					if step == "ready" then " (every step done: the hero itself failed to load)" else ""
				),
				nil
			)
		elseif player:GetAttribute("HeroLoaded") ~= true then
			-- a body with no hero on it (the profile never loaded) or one far from the city says where it is
			local root = player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local p = root and root.Position
			add(
				"device",
				string.format(
					"Hero not loaded 25 s after joining (no profile yet). Body at %s. Server start step: %s",
					if p then string.format("%.0f, %.0f, %.0f", p.X, p.Y, p.Z) else "nowhere (no root part)",
					tostring(ReplicatedStorage:GetAttribute("BootStep"))
				),
				nil
			)
		end
	end)
end

return ErrorBox
