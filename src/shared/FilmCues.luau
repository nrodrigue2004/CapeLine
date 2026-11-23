--!strict
-- FilmCues: the prologue film's cues for one side (EL 831; Config.PrologueFilm, generated with the film by
-- art/intro/prologue_cues.py; Fx.PrologueVideo plays them). Pure, so Lune tests it.

local FilmCues = {}

-- The lines of one side, in the video's time (seg: only on that side's branch; hero/villain: that side's words)
function FilmCues.lines(film: any, side: string): { any }
	local branch = if side == "villain" then "BV" else "BH"
	local out = {}
	for _, l in film.lines do
		if l.seg == nil or l.seg == branch then
			local text = l.text or l[side] or l.hero
			if text then
				table.insert(out, { at = l.t, who = l.who, text = text })
			end
		end
	end
	return out
end

-- The taps of one side, in order
function FilmCues.taps(film: any, side: string): { any }
	local branch = if side == "villain" then "BV" else "BH"
	local out = {}
	for _, tap in film.taps do
		if tap.seg == "A" or tap.seg == "C" or tap.seg == branch then
			table.insert(out, tap)
		end
	end
	return out
end

-- Where the video goes next from time t on this side: the other side's branch is jumped over (nil: play on)
function FilmCues.seekFrom(film: any, side: string, t: number): number?
	local S = film.segs
	if side == "villain" then
		if t >= S.A[2] and t < S.BV[1] then
			return S.BV[1]
		end
	elseif t >= S.BH[2] and t < S.C[1] then
		return S.C[1]
	end
	return nil
end

return FilmCues
