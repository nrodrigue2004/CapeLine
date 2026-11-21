-- Weapon Fx audit (the effects-distinctness pass, 2026-11-21): lists what every weapon move draws (its shape's
-- recipe, the look's colour, piece, head, mark and trail, its signature and particles, the cast clip, the juice row)
-- and groups the moves that read the same. Run: lune run tests/weapon_fx_audit.luau [out.md]
local fs = require("@lune/fs")
local process = require("@lune/process")
local Config = require("../src/config")
local FxPlan = require("../src/shared/FxPlan")
local HeroAnim = require("../src/shared/HeroAnim")

local W, F = Config.Weapons, Config.Fx
local KEYS = { "M1", "Z", "X", "C", "V" }

local function kindsOf(fx: { [string]: number }?): string
	local out = {}
	for k in fx or {} do
		table.insert(out, k)
	end
	table.sort(out)
	return table.concat(out, "+")
end

local rows = {}
for id = 1, 40 do
	local w = W.list[id]
	local set = FxPlan.weaponSet(F, id, w[2])
	local look = FxPlan.weaponLook(set) or "?"
	local lr = F.weaponLooks.looks[look] or {}
	for _, key in KEYS do
		local row = Config.Abilities.list["W" .. id .. key]
		local sig = row.sig
		local s = sig and F.weaponSigs[sig]
		local clip = HeroAnim.castClip(row, w[2], 1)
		local recipe = row.shape
			.. (if row.sword then "/blade" else "")
			.. (if row.channel then "/channel" else "")
		table.insert(rows, {
			id = id,
			weapon = w[3],
			family = w[2],
			key = key,
			move = row.name,
			look = look,
			recipe = recipe,
			draw = if s then (s.draw or sig) else "-",
			sig = sig or "-",
			fx = if s then kindsOf(s.fx) else "-",
			hitFx = if s then kindsOf(s.hit) else "-",
			screen = if s then (s.screen or (if s.cine then "cine" else "-")) else "-",
			clip = string.gsub(clip, "@.*", ""),
			mark = lr.mark or "-",
			trail = if W.swingTrail.families[w[2]] then "swing" else "-",
		})
	end
end

local lines = {}
local function add(s: string)
	table.insert(lines, s)
end
add("| id | weapon | key | move | look | shape | sig (recipe) | particles | hit | screen | clip |")
add("|---|---|---|---|---|---|---|---|---|---|---|")
for _, r in rows do
	add(
		string.format(
			"| %d | %s | %s | %s | %s | %s | %s (%s) | %s | %s | %s | %s |",
			r.id,
			r.weapon,
			r.key,
			r.move,
			r.look,
			r.recipe,
			r.sig,
			r.draw,
			r.fx,
			r.hitFx,
			r.screen,
			r.clip
		)
	)
end

-- samey groups: what one move draws, with and without the clip, inside a weapon and inside a family
local function groups(keyOf: (any) -> string, scope: (any) -> string, label: string)
	local byKey: { [string]: { string } } = {}
	local order = {}
	for _, r in rows do
		local k = scope(r) .. " | " .. keyOf(r)
		if not byKey[k] then
			byKey[k] = {}
			table.insert(order, k)
		end
		table.insert(byKey[k], r.weapon .. " " .. r.key)
	end
	local n = 0
	add("")
	add("### " .. label)
	for _, k in order do
		local list = byKey[k]
		if #list > 1 then
			n += 1
			add("- `" .. k .. "`: " .. table.concat(list, ", "))
		end
	end
	if n == 0 then
		add("- none")
	end
	return n
end
local function look(r)
	return r.look .. " " .. r.recipe .. " " .. r.draw .. " " .. r.fx
end
local a = groups(look, function(r)
	return r.weapon
end, "Inside one weapon: same look + shape + sig recipe + particles")
local b = groups(look, function(r)
	return r.family
end, "Inside one category: same look + shape + sig recipe + particles")
local c = groups(function(r)
	return r.draw .. " " .. r.fx .. " " .. r.clip
end, function(_r)
	return "all"
end, "Across every weapon: same sig recipe + particles + cast clip")
add("")
add(string.format("Samey groups: %d inside a weapon, %d inside a category, %d across all.", a, b, c))

local out = process.args[1]
if out then
	fs.writeFile(out, table.concat(lines, "\n") .. "\n")
else
	print(table.concat(lines, "\n"))
end
