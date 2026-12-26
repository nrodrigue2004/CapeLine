--!strict
-- CrowdMood: what the people on the street make of a hero (nate's overhaul doc 3D, 2026-12-25: "People react: crowds
-- film, cheer or run depending on what you've done"). Pure; numbers in Config.Brawl.crowd. The server keeps a short memory
-- of each hero's deeds (it fades over a minute), leans it by their Fame or Infamy rank, and tells the citizens near a fight
-- (Shared.CitizenSim.crowd) to film it, cheer it or run from them. Nobody is ever hurt.

local CrowdMood = {}

CrowdMood.FILM, CrowdMood.CHEER, CrowdMood.RUN = 1, 2, 3

export type Mood = { score: number, at: number }

function CrowdMood.new(now: number): Mood
	return { score = 0, at = now }
end

local function faded(C: any, m: Mood, now: number): number
	local k = math.clamp(1 - (now - m.at) / C.fade, 0, 1)
	return m.score * k
end

-- A deed (Config.Brawl.crowd.deeds)
function CrowdMood.note(C: any, m: Mood, deed: string, now: number, times: number?)
	local v = (C.deeds[deed] or 0) * (times or 1)
	m.score = math.clamp(faded(C, m, now) + v, -C.clamp, C.clamp)
	m.at = now
end

-- fame, infamy: rank numbers (0 none)
function CrowdMood.score(C: any, m: Mood?, now: number, fame: number?, infamy: number?): number
	return (if m then faded(C, m, now) else 0) + (fame or 0) * C.fameCheer - (infamy or 0) * C.infamyFear
end

-- What people near this hero do: FILM, CHEER or RUN
function CrowdMood.act(C: any, score: number): number
	if score <= C.fear then
		return CrowdMood.RUN
	elseif score >= C.cheer then
		return CrowdMood.CHEER
	end
	return CrowdMood.FILM
end

return CrowdMood
