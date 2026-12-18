-- FavoritePrompt: Roblox's own "favorite this experience" prompt, once per account, after the hero's first
-- world boss win (design doc: keep-playing hooks; gap check G7). A plain ask: no reward, no reminder and
-- nothing locked behind it (Roblox's rules forbid rewarding a favorite).
-- * The server sends FavoriteAsk after a first boss win on an account that has never seen it (FavoriteService
--   keeps the flag in the save). This device waits for a quiet moment (the result card gone, no scene, not
--   Downed, no hit taken for a few seconds, and none of the cards Ui.PopupGate holds up: the same boss win
--   pops the starter offer), says FavoriteShown so the flag is saved, then opens the prompt.
-- * The call is AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true): a place
--   is an asset, so its place id favorites the experience. Wrapped in pcall (Studio and some devices refuse).
-- * No quiet moment within Config.Analytics.favorite.giveUp seconds: nothing is shown and the flag stays
--   unset, so the next boss win asks again.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local CinemaClient = require(script.Parent.CinemaClient)

local FavoritePrompt = {}

local F = Config.Analytics.favorite
local player = Players.LocalPlayer
local askedAt: number? = nil -- os.clock of the server's ask, while waiting for a quiet moment
FavoritePrompt.shown = false -- this session opened the prompt (the Dev panel and tests read it)
FavoritePrompt.notifyShown = false -- (gaps124) the notifications opt-in was asked this session
FavoritePrompt.inviteShown = false -- (gaps124) the friend invite was asked this session

-- Is now a calm moment for a system prompt?
function FavoritePrompt.quiet(now: number): boolean
	local at = askedAt
	if not at or now - at < F.wait then
		return false -- the boss result card is still up
	end
	if CinemaClient.playing() or player:GetAttribute("Downed") == true then
		return false
	end
	-- Roblox's prompt never lands on top of a card the game popped (the starter offer, the daily card, the
	-- episode's panels; review 2026-11-18). Required here, not at the top: Ui.PopupGate reads the main menu,
	-- which reads the shop
	local PopupGate = require(script.Parent.Parent.Ui.PopupGate) :: any
	if not PopupGate.free() then
		return false
	end
	return now - (CinemaClient.lastHit or 0) >= F.calm
end

local function show()
	askedAt = nil
	FavoritePrompt.shown = true
	Net.send("FavoriteShown") -- saved before the prompt opens, so it is never asked twice
	local ok, err = pcall(function()
		local service = game:GetService("AvatarEditorService")
		service:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
	end)
	if not ok then
		warn("[FavoritePrompt] " .. tostring(err))
	end
	task.spawn(FavoritePrompt.followUp)
end

-- (gaps124, nate 2026-12-18 via the coordinator: "Ok yeah great idea") After the favorite prompt closes, the same
-- calm moment asks two more Roblox prompts, one at a time, each only where Roblox says it may show: the experience
-- notifications opt-in (ExperienceNotificationService), then the friend invite (SocialService). Plain asks: no reward,
-- no reminder, nothing locked behind them. Config.Analytics.favorite.follow: the gap between prompts and how long
-- each may stay open before the next is given up.
function FavoritePrompt.followUp()
	local follow = F.follow
	local function closed(signal: RBXScriptSignal?)
		local done = false
		local conn = if signal
			then signal:Connect(function()
				done = true
			end)
			else nil
		local t0 = os.clock()
		while not done and os.clock() - t0 < follow.open do
			task.wait(0.25)
		end
		if conn then
			conn:Disconnect()
		end
	end
	-- the favorite prompt first
	local okA, avatar = pcall(game.GetService, game, "AvatarEditorService")
	closed(if okA then (avatar :: any).PromptSetFavoriteCompleted else nil)
	task.wait(follow.gap)
	-- the notifications opt-in
	local okN, notes = pcall(game.GetService, game, "ExperienceNotificationService")
	if okN and notes then
		local okC, can = pcall(function()
			return (notes :: any):CanPromptOptInAsync()
		end)
		if okC and can then
			FavoritePrompt.notifyShown = true
			pcall(function()
				(notes :: any):PromptOptIn()
			end)
			closed((notes :: any).OptInPromptClosed)
			task.wait(follow.gap)
		end
	end
	-- the friend invite
	if CinemaClient.playing() or player:GetAttribute("Downed") == true then
		return
	end
	local social = game:GetService("SocialService")
	local okI, canInvite = pcall(function()
		return social:CanSendGameInviteAsync(player)
	end)
	if okI and canInvite then
		FavoritePrompt.inviteShown = true
		pcall(function()
			social:PromptGameInvite(player)
		end)
	end
end

function FavoritePrompt.init()
	Net.listen("FavoriteAsk", function()
		if not FavoritePrompt.shown and not askedAt then
			askedAt = os.clock()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local at = askedAt
			if at then
				local now = os.clock()
				if FavoritePrompt.quiet(now) then
					show()
				elseif now - at > F.giveUp then
					askedAt = nil -- the next boss win asks again
				end
			end
		end
	end)
end

return FavoritePrompt
