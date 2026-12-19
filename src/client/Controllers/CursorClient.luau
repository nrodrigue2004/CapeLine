--!strict
-- CursorClient: Capeline's own mouse cursor (gaps129, nate: "customize the cursor on capeline. dont use default").
-- The comic arrow (art/ui/cursor.py, Config.Ui.cursor) is the mouse icon wherever the mouse shows: the city,
-- menus, the map, the shop, dialogue. Over anything you can press (a button on any of our screens) it turns to
-- its hover look, and while the left button is down to its press look. The aim reticle at the screen's middle
-- is the Hud's own and stays. Roblox draws a custom mouse icon centred on the mouse, so the arrow's tip is the
-- image's centre. Mouse only: touch and gamepad never show it. Looks only.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FrameProf = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameProf"))

local CursorClient = {}

local C = Config.Ui.cursor
local pressed = false
local shown = ""
local acc = 0

local function image(id: number?): string
	return if type(id) == "number" and id > 0 then "rbxassetid://" .. string.format("%d", id) else ""
end

-- is the mouse over something it can press? (a button, or a box on one, on any of the player's screens)
local function overButton(): boolean
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return false
	end
	local m = UserInputService:GetMouseLocation()
	local inset = GuiService:GetGuiInset()
	local ok, list = pcall(function()
		return pg:GetGuiObjectsAtPosition(m.X - inset.X, m.Y - inset.Y)
	end)
	if not ok or type(list) ~= "table" then
		return false
	end
	for _, o in list do
		if o:IsA("GuiButton") and o.Active and o.Visible then
			return true
		end
	end
	return false
end

-- which look the mouse wears now ("" leaves Roblox's own until the images are uploaded)
function CursorClient.want(hover: boolean, down: boolean): string
	if image(C.normal) == "" then
		return ""
	end
	if down then
		return image(C.press) ~= "" and image(C.press) or image(C.normal)
	end
	if hover then
		return image(C.hover) ~= "" and image(C.hover) or image(C.normal)
	end
	return image(C.normal)
end

local function apply()
	local want = CursorClient.want(overButton(), pressed)
	if want ~= shown then
		shown = want
		UserInputService.MouseIcon = want
	end
end

function CursorClient.init()
	if not UserInputService.MouseEnabled and not UserInputService.KeyboardEnabled then
		return -- a phone or a console: no mouse to dress
	end
	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			pressed = true
			apply()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			pressed = false
			apply()
		end
	end)
	apply()
	RunService.Heartbeat:Connect(FrameProf.wrap("CursorClient", function(dt: number)
		acc += dt
		if acc < (C.every or 0.05) then
			return
		end
		acc = 0
		apply()
	end))
end

return CursorClient
