--!strict
-- PickVoices: the city remembers your picks (Lane B, 2026-11-24). Which line a calm citizen near you says about a
-- story choice you already made (Config.Remembers.picks): only picks in your own saved story.choices, newest
-- first, each line once before any repeats. Pure: no Instances, so Lune tests it.

local PickVoices = {}

export type Line = { num: number, option: number, text: string }

-- Every line this hero has earned: one per choice already picked (story.choices[i] is the option of
-- Config.Story.choices[i], 0 not yet), newest choice (the latest in the list) first
function PickVoices.lines(Config: any, side: string, choices: { number }?): { Line }
	local out: { Line } = {}
	local P = Config.Remembers.picks
	if not P or type(choices) ~= "table" then
		return out
	end
	local key = if side == "villain" then "villain" else "hero"
	local list = Config.Story.choices
	for i = #list, 1, -1 do
		local c = list[i]
		local opt = choices[i]
		local row = P.lines[c.num]
		local text = row and row[key] and type(opt) == "number" and row[key][opt]
		if type(text) == "string" then
			table.insert(out, { num = c.num, option = opt :: number, text = text })
		end
	end
	return out
end

-- The next line to say: the newest earned line not yet said this session (`said` holds choice numbers), or,
-- once every one is said, the newest again (and `said` starts over). `roll` (0 to 1) picks among the three
-- newest unsaid so the same pick doesn't always lead. nil when nothing is earned yet.
function PickVoices.pick(
	Config: any,
	side: string,
	choices: { number }?,
	said: { [number]: boolean },
	roll: number
): Line?
	local lines = PickVoices.lines(Config, side, choices)
	if #lines == 0 then
		return nil
	end
	local fresh = {}
	for _, l in lines do
		if not said[l.num] then
			table.insert(fresh, l)
		end
	end
	if #fresh == 0 then
		table.clear(said)
		fresh = lines
	end
	local n = math.min(3, #fresh)
	local line = fresh[math.clamp(math.floor(roll * n) + 1, 1, n)]
	said[line.num] = true
	return line
end

-- Is it time for a line? (seconds since the session began and since the last line)
function PickVoices.due(Config: any, sinceStart: number, sinceLast: number): boolean
	local P = Config.Remembers.picks
	return P ~= nil and sinceStart >= P.first and sinceLast >= P.every
end

return PickVoices
