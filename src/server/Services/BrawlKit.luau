-- BrawlKit: what the interactive fighting services share (2026-12-25, nate's overhaul doc 3D; Config.Brawl): telling
-- the players near (same phase), holding a hero in a scene of their own (a finisher, a power clash, a friend's throw)
-- and letting them go whatever happens, and the checks every one of them makes first.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local EnemyService = require(script.Parent.EnemyService)
local HeroService = require(script.Parent.HeroService)
local MoveGuard = require(script.Parent.MoveGuard)
local SiteKit = require(script.Parent.SiteKit)

local BrawlKit = {}

BrawlKit.RANGE = 230 -- studs a scene is told to

-- Everyone near `pos` whose heroes share this hero's world (its phase or story)
function BrawlKit.near(pos: Vector3, key: number?, data: { [string]: any }, name: string?)
	for _, p in Players:GetPlayers() do
		local h = HeroService.get(p)
		local at = h and HeroService.position(h)
		if at and EnemyService.soloKey(h) == key and (at - pos).Magnitude <= BrawlKit.RANGE then
			Net.fire(name or "BrawlFx", p, data)
		end
	end
end

function BrawlKit.tell(hero: any, data: { [string]: any })
	if hero.player then
		Net.fire("BrawlState", hero.player, data)
	end
end

function BrawlKit.uid(hero: any): number
	return if hero.player then hero.player.UserId else 0
end

-- May this hero start something now? Not beaten, stunned, travelling, in the creator, hands full or already in one
function BrawlKit.free(hero: any, handsFull: boolean?): boolean
	return hero ~= nil
		and hero.alive == true
		and not hero.downed
		and not hero.traveling
		and hero.scene ~= "creator"
		and hero.brawl == nil
		and not HeroService.disabled(hero)
		and (handsFull == true or (hero.carry == nil and not SiteKit.carrying(hero)))
end

-- Hold the hero in a scene for `time` s: no casts, nothing hurts them (HeroService.damage reads brawlSafe), and room to
-- be moved. A scene always ends: BrawlKit.sweep lets go of one whose service forgot it
function BrawlKit.begin(hero: any, what: string, time: number, room: number?, safe: boolean?)
	local now = os.clock()
	hero.brawl = what
	hero.brawlUntil = now + time + 0.6
	if safe ~= false then
		hero.brawlSafe = now + time
	end
	hero.loudAt = now
	hero.lastCast = now
	MoveGuard.grant(hero, room or 20)
	if hero.player then
		hero.player:SetAttribute("Brawl", what)
	end
end

function BrawlKit.finish(hero: any, after: number?)
	hero.brawl = nil
	hero.brawlUntil = nil
	hero.brawlSafe = if after and after > 0 then os.clock() + after else nil
	if hero.player then
		hero.player:SetAttribute("Brawl", nil)
	end
end

function BrawlKit.sweep(now: number)
	for _, hero in HeroService.all() do
		if hero.brawl and now > (hero.brawlUntil or 0) then
			BrawlKit.finish(hero)
		end
	end
end

-- A live robot this hero may touch, within `reach` studs (its body to the hero's), else nil
function BrawlKit.robot(hero: any, id: number, reach: number): (any, Vector3?, Vector3?)
	local e = EnemyService.get(id)
	local pos = HeroService.position(hero)
	if not e or not e.alive or not pos or e.untouchable or not EnemyService.reaches(id, hero) then
		return nil, pos, nil
	end
	local at = Vector3.new(e.x, e.y, e.z)
	if (at - pos).Magnitude > reach + (e.cfg.radius or 2.5) then
		return nil, pos, at
	end
	return e, pos, at
end

function BrawlKit.flat(v: Vector3, other: Vector3?): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude > 1e-3 then
		return f.Unit
	end
	local o = other and Vector3.new(other.X, 0, other.Z)
	return if o and o.Magnitude > 1e-3 then o.Unit else Vector3.new(0, 0, -1)
end

BrawlKit.C = Config.Brawl

return BrawlKit
