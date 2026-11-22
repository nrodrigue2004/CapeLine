--!strict
-- MorphRules: the Morph path's sums as plain maths (Shapeshifter, 2026-11-21; Config.Morph), so the server
-- (CombatService) and the device (CombatClient) agree and Lune tests both.
-- * apply: a Morph move's numbers for this hero now. Its basic in a form is that creature's attack (the form's
--   `basic` fields over the Tendril Lash row, the rank bonus kept), Many Arms adds a punch an arm to any combo, the
--   form's capstones add theirs (the Skyhawk's dive stuns, the Prowler's combo gains a pounce), and Wild Wings cast
--   underwater turns into the Coilfin (swim, no flight).
-- * swimMult: the share the server's swim cap grows for a hero in the water with a swim buff.
-- * drawSet: which players' shells a device draws (its own always, then the nearest by preset).
-- * shiftOf: the form, scale and seconds a Morph row's shift lasts.
-- * artReady / artCount (2026-11-22, nate: "the animals dont look good"): a form's Blender meshes (Config.MorphArt,
--   art/blender/morph.py) are drawn only when every one of them is imported, all or nothing, else the part shell.

local MorphRules = {}

local function copy(v: any): any
	return if type(v) == "table" then table.clone(v) else v
end

-- the move each form came from (its capstones count while the form lasts), or nil
function MorphRules.moveOf(M: any, form: string?): string?
	local f = form and M.forms[form]
	return f and f.move
end

function MorphRules.isForm(M: any, form: any): boolean
	return type(form) == "string" and M.forms[form] ~= nil
end

-- eff: a fresh effective row (changed in place, returned). form: the hero's form now (nil outside one). arms: the
-- extra arms now (Many Arms' buff value, 0 without). formEff: the effective row of the move that started the form
-- (its capstones). underwater: the hero is in the water.
function MorphRules.apply(
	M: any,
	eff: any,
	form: string?,
	arms: number?,
	formEff: any?,
	underwater: boolean?
): any
	if eff.set ~= "Morph" then
		return eff
	end
	if eff.slot == "basic" then
		-- the rank bonus: what this row's coefficient is over its own first hit
		local k = (eff.coeff or 0) / ((eff.hits and eff.hits[1]) or eff.coeff or 1)
		local f = form and M.forms[form]
		if f and f.basic then
			for key, v in f.basic do
				if key ~= "power" then
					eff[key] = if v == false then nil else copy(v)
				end
			end
			eff.coeff = k * ((eff.hits and eff.hits[1]) or f.basic.power or 1)
			eff.morphForm = form
			if form == "prowler" and formEff and formEff.flurry then
				-- Claw Flurry: the claw combo ends with a pouncing swipe
				local hits = table.clone(eff.hits)
				table.insert(hits, M.flurry * formEff.flurry)
				eff.hits = hits
			elseif form == "hawk" and formEff and formEff.diveStun then
				-- Talon Dive: the dive bomb stuns where it lands
				eff.status2, eff.status2Dur = "stun", formEff.diveStun
			end
		end
		local n = math.floor((arms or 0) + 0.5)
		if n > 0 and eff.hits then
			-- Many Arms: one more punch an extra arm on the end of the combo
			local hits = table.clone(eff.hits)
			for _ = 1, n do
				table.insert(hits, M.arms.punch)
			end
			eff.hits = hits
			eff.morphArms = n
		end
	end
	if eff.waterForm and underwater then
		-- Wild Wings in the water: the Coilfin swims instead of flying
		eff.form = eff.waterForm
		eff.zeroG = nil
		eff.staminaFree = nil
		eff.extra = { { "swim", eff.swim or 0.5 } }
	end
	return eff
end

-- the swim cap's multiplier on the server (MoveGuard): only in the water, only for a swim buff
function MorphRules.swimMult(swim: number?, underwater: boolean): number
	if not underwater then
		return 1
	end
	return 1 + math.max(0, swim or 0)
end

-- (form, scale, seconds) a row shifts into, or nil
function MorphRules.shiftOf(eff: any): (string?, number, number)
	if not eff.form then
		return nil, 1, 0
	end
	return eff.form, eff.scale or 1, eff.formDur or eff.duration or 0
end

-- list: { { key, d2 (squared distance to the camera), mine } }; the keys a device draws a shell for: its own always,
-- then the nearest up to M.draw[preset]
function MorphRules.drawSet(M: any, preset: string, list: { { any } }): { [any]: boolean }
	local cap = M.draw[preset] or M.draw.medium
	local out: { [any]: boolean } = {}
	local others = {}
	for _, row in list do
		if row[3] then
			out[row[1]] = true
		else
			table.insert(others, row)
		end
	end
	table.sort(others, function(a, b)
		return a[2] < b[2]
	end)
	for i = 1, math.min(cap, #others) do
		out[others[i][1]] = true
	end
	return out
end

-- the parts a shell has (the form's, or the extra arms': two a pair of arm pieces)
function MorphRules.partsOf(M: any, form: string?, arms: number?): number
	local n = 0
	local f = form and M.forms[form]
	if f then
		n += #f.shell
	end
	local a = math.clamp(math.floor((arms or 0) + 0.5), 0, 3)
	n += math.min(#M.armShell, a * 4)
	return n
end

-- Is every mesh of this form ("arms" for the extra arms) imported? has(name) says whether Art.Morph holds one.
function MorphRules.artReady(art: any, form: string?, has: (string) -> boolean): boolean
	local rows = form and art and art.forms[form]
	if not rows or #rows == 0 then
		return false
	end
	for _, m in rows do
		if not has(m.name) then
			return false
		end
	end
	return true
end

-- the parts a form's (or the arms') mesh shell has: arms counts the extra arms drawn (2 a pair of the buff's value)
function MorphRules.artCount(art: any, form: string, arms: number?): number
	local rows = art.forms[form] or {}
	if form == "arms" then
		return math.min(#rows, math.clamp(math.floor((arms or 0) + 0.5), 0, 3) * 2)
	end
	return #rows
end

return MorphRules
