-- EconomyService: Credits, Renown, Lumen Dust and levels (spec: Economy > Currencies, Earn formulas, Sinks;
-- Levels). Every reward is computed and applied here on the server, then the client gets a summary
-- (spec: "The server sends a reward summary after it has already applied it").
-- * reward(player, action, zoneLevel, opts): the earn formula with the bonus stack (friends, Legacy,
--   faction, first contracts, 2x pass), capped at x4.
-- * addRenown: level ups (each grants a Skill Point through the level) and a save soon.
-- * spend(hero, credits): on hand first, then banked.
-- Friends in the server are counted once per join (IsFriendsWith yields) and kept up to date on leave.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Progress = require(Shared:WaitForChild("Progress"))
local Awakening = require(Shared:WaitForChild("Awakening"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local StoryPlan = require(Shared:WaitForChild("StoryPlan"))

local DataService = require(script.Parent.DataService)
local HeroService = require(script.Parent.HeroService)

local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local EconomyService = {}

-- (missions lane 2026-11-23) the level milestones' titles, account-wide like every title: earned at the level (the
-- level-up banner names them) and given on join to a hero already past it
local function grantLevelTitles(profile: any, level: number): boolean
	local bits = Config.Story.unlocks.titles
	local got = false
	for _, name in Progress.levelTitles(Config, level) do
		local n = bits[name]
		if n and profile.titles and not ProfileSchema.Bits.get(profile.titles, n) then
			ProfileSchema.Bits.set(profile.titles, n)
			got = true
		end
	end
	return got
end
EconomyService.grantLevelTitles = grantLevelTitles
-- (player, action) an earn action paid: incident, rescue, contract, mission, boss tiers (FameService, M8)
EconomyService.Earned = Signal.new()
-- (EL 484, Update 1's friend cosmetic, 2026-11-22: nate's call went to "play with a friend", never tied to sending
-- invites) fired once a session when a player first shares a server with a Roblox friend, after the account's
-- mmo.counts.friendSessions has gone up; CreatorService sweeps for the "friends:N" pieces
EconomyService.FriendSession = Signal.new()
local friendCounted: { [Player]: boolean } = {}

local function countFriendSession(player: Player)
	if friendCounted[player] then
		return
	end
	local profile = DataService.get(player)
	local mmo = profile and profile.mmo
	if not mmo or type(mmo.counts) ~= "table" then
		return
	end
	friendCounted[player] = true
	mmo.counts.friendSessions = (mmo.counts.friendSessions or 0) + 1
	DataService.changed(player)
	EconomyService.FriendSession:Fire(player)
end

local friendsOf: { [Player]: { [Player]: boolean } } = {}

local function friendCount(player: Player): number
	local n = 0
	for other in friendsOf[player] or {} do
		if other.Parent == Players then
			n += 1
		end
	end
	return n
end

-- This player's friends on this server now (the friend boost's list; the boss invite reads it too)
function EconomyService.friendsHere(player: Player): { Player }
	local out = {}
	for other in friendsOf[player] or {} do
		if other.Parent == Players then
			table.insert(out, other)
		end
	end
	return out
end

local function syncCredits(player: Player, profile: any)
	local hero = HeroService.get(player)
	if hero then
		hero.credits = profile.currency.credits + profile.currency.banked
	end
end

-- The hero's own side's reputation rank (Vigil Trust for heroes, Syndicate Fear for villains)
local function factionRank(char: any): number
	local track = if char.side == "villain" then "syndicate" else "vigil"
	return StoryPlan.repRank(Config, char.rep[StoryPlan.repIndex(Config, track)] or 0)
end

-- The bonus stack for this player right now
function EconomyService.bonus(player: Player, opts: { [string]: any }?): Progress.Bonus
	local profile = DataService.get(player)
	local char = profile and ProfileSchema.active(profile)
	local o = opts or {}
	return {
		friends = friendCount(player),
		legacy = if char then char.legacy else 0,
		faction = if char then factionRank(char) else 0, -- own side's reputation rank, +2% each (M9)
		firstContract = o.firstContract,
		doublePass = profile ~= nil and profile.purchases.passes.double == true,
		-- the Crater's +50% is for the risk: only while PvP is really on there (polish pass 2: the 5 s warning and a
		-- hero under level 10, never forced, earned it too)
		renownMult = if player:GetAttribute("InCrater") and player:GetAttribute("Pvp")
			then Config.Pvp.crater.renownMult
			else nil,
	}
end

-- Add Renown to the active character; returns levels gained. `exact`: a set amount that tops the hero up to a
-- level (the prologue's reward), so the rookie boost leaves it alone. `payLevel` (polish pass 25): the level the
-- reward was paid at (Progress.rookie leaves out the boost far above the hero)
function EconomyService.addRenown(player: Player, amount: number, exact: boolean?, payLevel: number?): number
	local hero = HeroService.get(player)
	local profile = DataService.get(player)
	if not hero or not profile or not hero.loaded or amount <= 0 then
		return 0
	end
	if not exact then
		amount *= Progress.rookie(Config, hero.level, payLevel) -- the rookie boost: the first levels come fast
	end
	local level, xp, gained = Progress.addRenown(Config, hero.level, hero.xp, amount)
	HeroService.setProgress(hero, level, xp)
	if gained > 0 then
		Net.fire("Toast", player, { id = "levelUp", level = level, from = level - gained }) -- from: a multi-level jump lists every skipped unlock
		if grantLevelTitles(profile, level) then
			DataService.changed(player)
		end
		DataService.saveSoon(player)
	end
	return gained
end

function EconomyService.addCredits(player: Player, amount: number)
	local profile = DataService.get(player)
	if profile and amount > 0 then
		profile.currency.credits += math.floor(amount)
		syncCredits(player, profile)
		DataService.changed(player, true)
	end
end

function EconomyService.addDust(player: Player, amount: number)
	local profile = DataService.get(player)
	if profile and amount > 0 then
		profile.currency.dust += math.floor(amount)
		DataService.changed(player, true)
	end
end

-- Pay Credits (skill ranks, retune, HQ, styles). Bots pay nothing.
function EconomyService.spend(hero: any, cost: number): boolean
	if cost <= 0 then
		return true
	end
	if not hero.player then
		return true
	end
	local profile = DataService.get(hero.player)
	if not profile or not Progress.spend(profile.currency, cost) then
		return false
	end
	syncCredits(hero.player, profile)
	DataService.changed(hero.player, true)
	DataService.saveSoon(hero.player)
	return true
end

-- Take on-hand (unbanked) Credits: a PvP defeat (M8). Returns what was taken. Banked Credits never move.
function EconomyService.takeOnHand(profile: any, player: Player?, amount: number): number
	local take = math.clamp(math.floor(amount), 0, profile.currency.credits)
	if take > 0 then
		profile.currency.credits -= take
		if player then
			syncCredits(player, profile)
			DataService.changed(player, true)
		end
	end
	return take
end

-- Give Credits back into the bank (a respec refunds what ranks cost)
function EconomyService.refund(hero: any, amount: number)
	if not hero.player or amount <= 0 then
		return
	end
	local profile = DataService.get(hero.player)
	if profile then
		profile.currency.banked += math.floor(amount)
		syncCredits(hero.player, profile)
		DataService.changed(hero.player, true)
	end
end

-- (polish pass 18) a team-up combo's 10 s window: the street work (Abilities.combos.reward.actions) finished in it pays
-- x combos.reward.mult (Awakening.comboPay). Every street-work payer calls this: reward() below, an incident's clear, a
-- contract's turn-in.
function EconomyService.comboPay(
	player: Player,
	action: string,
	credits: number,
	renown: number
): (number, number)
	local hero = HeroService.get(player)
	local pay = Awakening.comboPay(Config, action, hero and hero.comboBonusUntil, os.clock())
	if pay == 1 then
		return credits, renown
	end
	return math.floor(credits * pay + 0.5), math.floor(renown * pay + 0.5)
end

-- An earned reward (incident, rescue, contract, mission, boss tier). Returns credits, renown.
function EconomyService.reward(
	player: Player,
	action: string,
	zoneLevel: number,
	opts: { [string]: any }?
): (number, number)
	local credits, renown = Progress.earn(Config, action, zoneLevel, EconomyService.bonus(player, opts))
	credits, renown = EconomyService.comboPay(player, action, credits, renown)
	EconomyService.addCredits(player, credits)
	-- (polish pass 42) paid at its zone level (pass 25's rule: no rookie boost far above the hero; a rescue at a high
	-- squadmate's incident, a sunken commuter)
	EconomyService.addRenown(player, renown, false, zoneLevel)
	Net.fire("Toast", player, { id = "reward", credits = credits, renown = renown, action = action })
	EconomyService.Earned:Fire(player, action)
	return credits, renown
end

-- The friend boost on screen (M11): the FriendBoost attribute is the Renown bonus in percent
local function showBoost(player: Player)
	local b = Config.Economy.bonus
	local pct = math.floor(math.min(friendCount(player) * b.friendEach, b.friendMax) * 100 + 0.5)
	player:SetAttribute("FriendBoost", if pct > 0 then pct else nil)
end

local function checkFriends(player: Player)
	friendsOf[player] = friendsOf[player] or {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local ok, isFriend = pcall(player.IsFriendsWith, player, other.UserId)
			if ok and isFriend and player.Parent and other.Parent then
				friendsOf[player][other] = true
				friendsOf[other] = friendsOf[other] or {}
				friendsOf[other][player] = true
				countFriendSession(player)
				countFriendSession(other)
				showBoost(other)
				Net.fire("Toast", other, {
					id = "friendHere",
					name = player.DisplayName,
					pct = other:GetAttribute("FriendBoost") or 0,
				})
			end
		end
	end
	showBoost(player)
	local mine = player:GetAttribute("FriendBoost")
	if mine then
		Net.fire("Toast", player, { id = "friendHere", pct = mine })
	end
end

function EconomyService.friends(player: Player): number
	return friendCount(player)
end

function EconomyService.init()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(checkFriends, player)
	end)
	for _, p in Players:GetPlayers() do
		task.spawn(checkFriends, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		friendCounted[player] = nil
		friendsOf[player] = nil
		for other, set in friendsOf do
			if set[player] then
				set[player] = nil
				showBoost(other)
			end
		end
	end)
	DataService.Loaded:Connect(syncCredits)
	DataService.Loaded:Connect(function(player, profile)
		local top = 0
		for _, c in profile.characters or {} do
			top = math.max(top, c.level or 0)
		end
		if grantLevelTitles(profile, top) then
			DataService.changed(player)
		end
	end)
end

return EconomyService
