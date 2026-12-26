-- LoadingScreen (ReplicatedFirst): the Capeline comic splash over loading. Removed once the game, the body and
-- the saved hero are loaded (the server's HeroLoaded attribute: a new player's creator opens about a second
-- later, so there is no wait on a bare HUD in between), or after 12 s. A fixed status line under the spark
-- says what is loading (onboarding check 2026-11-18). Once the game is in it preloads the art the first minutes
-- show (Config.Ui.preload: the hero's body, the robots, the street kit, the prologue, powers, capes and the icon
-- sheets; Everything Left 420) and waits for it at most a few seconds past the hero, inside the same 12 s cap.
-- The card itself is LoadingCard (gap polish 2026-11-19: the PURE COMIC look with the logo, a sunburst,
-- halftone dots and a TIP panel whose tip changes every 4 s); it requires nothing, so this stays light.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")

ReplicatedFirst:RemoveDefaultLoadingScreen()

local LoadingCard = require(script.Parent:WaitForChild("LoadingCard"))

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "Loading"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ResetOnSpawn = false

local card = LoadingCard.build(gui)
local status = card.status
local spark = card.spark
local tipAt = math.random(1, #LoadingCard.TIPS)
card.setTip(tipAt)

gui.Parent = player:WaitForChild("PlayerGui")
-- Everything Left 357: a hop to another server (a friend's, a boss fight's) shows this same comic card. Roblox shows
-- the copy handed to SetTeleportGui between the servers (it can't run code, so it stands still); arriving, the copy
-- Roblox carried over is dropped, since this card is already up.
pcall(function()
	local TeleportService = game:GetService("TeleportService")
	local arriving = TeleportService:GetArrivingTeleportGui()
	if arriving then
		arriving:Destroy()
	end
	local hop = Instance.new("ScreenGui")
	hop.Name = "TeleportCard"
	hop.IgnoreGuiInset = true
	hop.DisplayOrder = 100
	hop.ResetOnSpawn = false
	local hopCard = LoadingCard.build(hop)
	hopCard.status.Text = "TRAVELLING ACROSS BRIGHTHARBOR"
	hopCard.setTip(math.random(1, #LoadingCard.TIPS))
	TeleportService:SetTeleportGui(hop)
end)
-- sound at once: the day patrol in the Music group (list-combat 2026-11-20; LoadingCard.MUSIC)
local M = LoadingCard.MUSIC
local SoundService = game:GetService("SoundService")
local musicGroup = SoundService:FindFirstChild("Music") :: SoundGroup?
if not musicGroup then
	local g = Instance.new("SoundGroup")
	g.Name = "Music"
	g.Volume = M.group
	g.Parent = SoundService
	musicGroup = g
end
local music = Instance.new("Sound")
music.Name = "LoadingMusic"
music.SoundId = "rbxassetid://" .. string.format("%d", M.atlas)
music.PlaybackRegionsEnabled = true
music.PlaybackRegion = NumberRange.new(M.start, M.start + M.length)
music.Looped = true
music.Volume = M.volume
music.SoundGroup = musicGroup
music.Parent = SoundService
music:Play()
-- the skyline drifts by (near faster than far) and a hero streaks across the sky every few seconds
for i, layer in card.layers do
	TweenService:Create(
		layer,
		TweenInfo.new(if i == 1 then 60 else 34, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
		{ Position = UDim2.fromScale(-1, 1) }
	):Play()
end
TweenService:Create(
	card.streak,
	TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, -1, false, 2.4),
	{ Position = UDim2.fromScale(1.4, 0.58) }
):Play()
TweenService:Create(
	spark,
	TweenInfo.new(0.8, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
	{ Rotation = 405 }
):Play()
-- the logo pops in, then breathes
card.pop.Scale = 0.6
TweenService
	:Create(card.pop, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 })
	:Play()
task.delay(0.5, function()
	TweenService:Create(
		card.pop,
		TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Scale = 1.04 }
	):Play()
end)
-- a new tip every 4 s while the card is up
task.spawn(function()
	while gui.Parent do
		task.wait(4)
		tipAt += 1
		card.setTip(tipAt)
	end
end)

local start = os.clock()
if not game:IsLoaded() then
	game.Loaded:Wait()
end
-- (2026-11-27) while the server is still starting (ReplicatedStorage's BootStep is not "ready"), the card stays up and
-- names the step, up to 2 minutes, instead of leaving at 12 s onto an empty sky with no hero
local RS0 = game:GetService("ReplicatedStorage")
local function booting(): boolean
	local step = RS0:GetAttribute("BootStep")
	return step ~= "ready" and os.clock() - start < 120
end
while not player.Character and (os.clock() - start < 12 or booting()) do
	local step = RS0:GetAttribute("BootStep")
	if os.clock() - start > 6 and step and step ~= "ready" then
		status.Text = "STARTING THE CITY: " .. string.upper(tostring(step))
	end
	task.wait(0.1)
end
-- the art the first minutes show, preloaded while the hero loads (ContentProvider fetches each mesh, texture map
-- and image once; whatever is not done when the card goes keeps streaming as before)
local preloaded = false
local grace = 3 -- Config.Ui.preload.grace once the config is in
local worldWait, artWait = 90, 20 -- Config.Ui.preload.worldWait and artWait (2026-12-16)
task.spawn(function()
	pcall(function()
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local Config = require(ReplicatedStorage:WaitForChild("Config", 5) :: ModuleScript) :: any
		local P = Config.Ui.preload
		grace = P.grace or grace
		worldWait = P.worldWait or worldWait
		artWait = P.artWait or artWait
		local list: { any } = {}
		local art = ReplicatedStorage:FindFirstChild("Art")
		for _, name in P.sets do
			local set = art and art:FindFirstChild(name)
			if set then
				table.insert(list, set)
			end
		end
		if P.icons and Config.Icons then
			for _, sh in Config.Icons.sheets do
				if (sh.id or 0) > 0 then
					table.insert(list, "rbxassetid://" .. sh.id)
				end
			end
		end
		game:GetService("ContentProvider"):PreloadAsync(list)
	end)
	preloaded = true
end)
status.Text = "LOADING YOUR HERO"
while player:GetAttribute("HeroLoaded") ~= true and os.clock() - start < 12 do
	task.wait(0.1)
end
local heroAt = os.clock()
-- (2026-12-16, nate: "it cut to game and like nothing was loaded and was super slow") the card stays up while the
-- server finishes the world (Workspace.WorldBuilt, WorldReady) and the side quest givers (GiversReady), up to
-- Config.Ui.preload.worldWait s, then the city round your hero streams in and the art preloads (up to artWait s)
local Workspace = game:GetService("Workspace")
-- (2026-12-16, nate: "stuck on building the city 98%") a build that stops moving for `stall` s lets the card go
-- too: the game shows what it has (and the red box says what failed) instead of holding the card for the full wait
local lastF, movedAt = nil, os.clock()
while
	not (Workspace:GetAttribute("WorldReady") and RS0:GetAttribute("GiversReady"))
	and os.clock() - heroAt < worldWait
	and os.clock() - movedAt < 20
do
	local f = Workspace:GetAttribute("WorldBuilt")
	local key = tostring(f)
		.. tostring(Workspace:GetAttribute("WorldStep"))
		.. tostring(Workspace:GetAttribute("WorldReady"))
	if key ~= lastF then
		lastF, movedAt = key, os.clock()
	end
	if Workspace:GetAttribute("WorldReady") then
		status.Text = "PLACING THE CITY'S PEOPLE"
	elseif typeof(f) == "number" then
		local step = Workspace:GetAttribute("WorldStep") -- (2026-12-16) what the last part of the build is doing
		status.Text = string.format("BUILDING THE CITY %d%%", math.floor(math.clamp(f, 0, 1) * 100))
			.. (if typeof(step) == "string" then ": " .. step else "")
	else
		status.Text = "BUILDING THE CITY"
	end
	task.wait(0.2)
end
status.Text = "LOADING THE CITY"
local char = player.Character
local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
if root and Workspace.StreamingEnabled then
	pcall(function()
		player:RequestStreamAroundAsync(root.Position, 10)
	end)
end
while not preloaded and os.clock() - heroAt < math.max(grace, artWait) do
	task.wait(0.1)
end
-- Studio only: if the server hit an error, show it in a red box (tap to close) instead of an empty sky
local errors = game:GetService("RunService"):IsStudio()
	and game:GetService("ReplicatedStorage"):FindFirstChild("ServerErrors")
local function showErrors()
	if not errors or (errors :: StringValue).Value == "" then
		return
	end
	local eg = player.PlayerGui:FindFirstChild("ServerErrorsGui") or Instance.new("ScreenGui")
	eg.Name = "ServerErrorsGui"
	eg.ResetOnSpawn = false
	eg.DisplayOrder = 200
	local box = eg:FindFirstChild("Box") :: TextButton? or Instance.new("TextButton")
	box.Name = "Box"
	box.AutoButtonColor = false
	box.Position = UDim2.new(0, 16, 0, 60)
	box.Size = UDim2.new(1, -32, 0, 260)
	box.BackgroundColor3 = Color3.fromRGB(90, 10, 16)
	box.TextColor3 = Color3.new(1, 1, 1)
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Top
	box.TextWrapped = true
	box.Font = Enum.Font.Code
	box.TextSize = 14
	box.Text = "SERVER ERROR (Studio only, tap to close)\n" .. (errors :: StringValue).Value
	box.Activated:Connect(function()
		eg:Destroy()
	end)
	box.Parent = eg
	eg.Parent = player.PlayerGui
	-- a pad selects it so A closes it (console lane)
	if game:GetService("UserInputService").GamepadEnabled then
		game:GetService("GuiService").SelectedObject = box
	end
end
if errors then
	(errors :: StringValue).Changed:Connect(showErrors)
	showErrors()
end
TweenService:Create(card.root, TweenInfo.new(0.4), { GroupTransparency = 1 }):Play()
TweenService:Create(music, TweenInfo.new(1.5), { Volume = 0 }):Play() -- the game's own music takes over
task.wait(0.45)
gui:Destroy()
task.delay(1.2, function()
	music:Destroy()
end)
