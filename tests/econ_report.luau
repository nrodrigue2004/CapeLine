-- gaps126 (the coordinator's launch list: "is the economy balanced?"): the pay of each activity and the price of each
-- sink at levels 5, 15, 30 and 45, with the minutes of normal play each takes. Prints a table; the Economy test
-- checks its rules. lune run tests/econ_report.luau
local Config = require("../src/config")
local Progress = require("../src/shared/Progress")
local ContractPlan = require("../src/shared/ContractPlan")
local SideQuestPlan = require("../src/shared/SideQuestPlan")
local EconomySim = require("../src/shared/EconomySim")
local WeaponRules = require("../src/shared/WeaponRules")

local Report = {}

-- minutes of normal play each activity takes (the sim's play model: 6 incidents, 4 rescues, 1.5 contracts and 0.6
-- bosses in 30 minutes; a story mission about 8 minutes, a side quest step about 3, a rival duel about 3)
Report.minutes = { incident = 5, rescue = 2, contract = 20, boss = 6, mission = 8, sideStep = 3, rival = 3 }

function Report.rows(level: number): { { any } }
	local rows = {}
	local function add(name: string, c: number, r: number, mins: number)
		table.insert(rows, { name, c, r, mins, c / mins, r / mins })
	end
	local c, r = Progress.earn(Config, "incident", level)
	add("incident", c, r, Report.minutes.incident)
	local rc, rr = Progress.earn(Config, "rescue", level)
	add("rescue", rc, rr, Report.minutes.rescue)
	local cc, cr = ContractPlan.pay(Config, "DroneSweep", level, math.huge, false)
	add("contract", cc, cr, Report.minutes.contract)
	local bc, br = Progress.earn(Config, "bossContributor", level)
	add("world boss (contributor)", bc, br, Report.minutes.boss)
	local mc, mr = Progress.earn(Config, "mission", level)
	add("story mission", mc, mr, Report.minutes.mission)
	-- a side quest chain: its steps and its end share (a typical 4-step chain with a finale)
	local sc, sr = SideQuestPlan.stepPay(Config, level, false)
	local fc, fr = SideQuestPlan.stepPay(Config, level, true)
	local shares = {}
	for _, ch in Config.SideQuests.chains do
		if not ch.dev and ch.reward and ch.reward.share then
			table.insert(shares, ch.reward.share)
		end
	end
	table.sort(shares)
	local share = shares[math.max(1, math.floor(#shares / 2))] or 0
	local ec, er = ContractPlan.pay(Config, Config.SideQuests.pay.contract, level, math.huge, false)
	local qc = sc * 3 + fc + math.floor(ec * share + 0.5)
	local qr = sr * 3 + fr + math.floor(er * share + 0.5)
	add("side quest chain (4 steps)", qc, qr, Report.minutes.sideStep * 4)
	-- a rival duel won in the open city: payMult incidents (Config.Rivals)
	local R = Config.Rivals
	add("rival duel won", c * R.payMult, r * R.payMult, Report.minutes.rival)
	return rows
end

function Report.prices(): { { any } }
	local A = Config.Abilities
	local out = {}
	table.insert(out, { "a skill rank 1 to 5", A.rankCredits[1], A.rankCredits[#A.rankCredits] })
	table.insert(out, { "a full build (5 skills and the super)", EconomySim.buildCost(Config), nil })
	table.insert(
		out,
		{ "HQ levels 2 to 6", Config.Economy.hqLevels[1], Config.Economy.hqLevels[#Config.Economy.hqLevels] }
	)
	local G = Config.Shop.gizmo.tierPrice
	table.insert(out, { "a Gizmo gear style", G.Common, G.Rare })
	local lo, hi = math.huge, 0
	for _, w in WeaponRules.list(Config) do
		if w.price and w.price > 0 then
			lo, hi = math.min(lo, w.price), math.max(hi, w.price)
		end
	end
	table.insert(out, { "a weapon at the Weapon Rack", lo, hi })
	return out
end

if not (...) then
	local sim = EconomySim.run(Config, 300, 40, 7, { full = true })
	print("Credits a typical hero earns in 30 minutes (EconomySim, full model):")
	for _, lv in { 5, 15, 30, 45 } do
		print(string.format("  level %d: %s", lv, tostring(math.floor((sim.creditsPer30At[lv] or 0) + 0.5))))
	end
	print(
		"Hours to level: 10 "
			.. string.format("%.1f", sim.hoursTo[10] or -1)
			.. ", 20 "
			.. string.format("%.1f", sim.hoursTo[20] or -1)
			.. ", 30 "
			.. string.format("%.1f", sim.hoursTo[30] or -1)
			.. ", 50 "
			.. string.format("%.1f", sim.hoursTo[50] or -1)
			.. "; a full build in "
			.. string.format("%.1f", sim.buildHours)
			.. " h"
	)
	for _, lv in { 5, 15, 30, 45 } do
		print(string.format("level %d: activity | Credits | Renown | min | Credits/min | Renown/min", lv))
		for _, r in Report.rows(lv) do
			print(string.format("  %-28s %6d %6d %4d %7.1f %7.1f", r[1], r[2], r[3], r[4], r[5], r[6]))
		end
	end
	for _, p in Report.prices() do
		print(string.format("  %-40s %s to %s", p[1], tostring(p[2]), tostring(p[3] or "")))
	end
end

return Report
