-- film.luau: the cold open as frame data for art/blender/coldopen.py (EL 824, 2026-11-22: nate picked a pre-rendered
-- video for the cold open). Straight from the game's own rules, like storyboard.luau: the test seed's world, the stage
-- near the first spawn, the film and its camera (Shared.IntroFilm), and every actor's pose by frame from the game's
-- own clips (Shared.HeroAnim as Fx.IntroFilm plays them: sprint = runFast at an 18-stud pace, walk = a stride, else
-- the clip). Each frame: the camera, the actors that show with their joint angles (degrees, as HeroAnimator writes
-- them), the events still playing (with their age), the sound words on screen and the title's age.
-- Run: lune run art/intro/film.luau [fps] [spawn]   (writes art/export/intro/film.json)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Config = require("../../src/config")
local WorldMap = require("../../src/shared/WorldMap")
local IntroFilm = require("../../src/shared/IntroFilm")
local HeroAnim = require("../../src/shared/HeroAnim")

local FPS = tonumber(process.args[1] or "24") or 24
local which = tonumber(process.args[2] or "1") or 1
local world = WorldMap.build(Config, 202647)
local sp = world.spawns[which]
local st = IntroFilm.stage(Config, world, sp.x, sp.z)
assert(st, "no stage near spawn " .. which)
local film = IntroFilm.film(Config, st)
local th = Config.Story.opening.film.titleHold
local hold = th.hold + th.out + 0.3
local titleAt = film.coldOpen
for _, e in film.events do
	if e.kind == "title" then
		titleAt = e.t
	end
end
-- the video is the cold open only: the in-engine film takes over at coldOpen (the world beats)
local seconds = math.max(film.coldOpen, titleAt + hold)

local function phase(id: string): number
	local h = 0
	for i = 1, #id do
		h = (h * 31 + string.byte(id, i)) % 1000
	end
	return h / 500
end

local function joints(clip: string?, t: number, ph: number): { [string]: { number } }
	if clip == "sprint" then
		return HeroAnim.sample("runFast", t * 18 / HeroAnim.runFastSpeed + ph)
	elseif clip == "walk" then
		local swing = math.deg(math.sin(t * 7.8 + ph) * (6 / 14) * 0.8)
		local out = {}
		for _, s in { { "Left", 1 }, { "Right", -1 } } do
			out[s[1] .. "Hip"] = { swing * s[2], 0, 0 }
			out[s[1] .. "Knee"] = { -math.max(0, swing * s[2]) * 0.9, 0, 0 }
			out[s[1] .. "Shoulder"] = { -swing * s[2] * 0.9, 0, 0 }
		end
		return out
	elseif clip then
		return HeroAnim.sample(clip, t + ph)
	end
	return {}
end

local near = {}
for _, b in world.buildings do
	local d = math.sqrt((b.x - st.tower.x) ^ 2 + (b.z - st.tower.z) ^ 2)
	if d < 900 then
		table.insert(near, { b.x, b.z, b.sx, b.sz, b.top, b.base, b.id == st.tower.id and 1 or 0 })
	end
end

local frames = {}
local n = math.floor(seconds * FPS)
for i = 0, n - 1 do
	local t = i / FPS
	local cam, look = IntroFilm.camera(film, t)
	local actors = {}
	for _, tr in film.tracks do
		local p, yaw, clip, show = IntroFilm.at(tr, t)
		if show then
			table.insert(actors, {
				id = tr.id,
				kind = tr.kind,
				p = p,
				yaw = yaw,
				clip = clip or "",
				-- the troopers hover on their jets (the game draws them still; the film gives them the heroes' hover)
				joints = joints(
					if clip then clip elseif tr.kind == "drone" then "hover" else nil,
					t,
					phase(tr.id)
				),
			})
		end
	end
	local fx = {}
	for _, e in film.events do
		if t >= e.t and t < e.t + 2.5 and e.kind ~= "music" then
			table.insert(
				fx,
				{ kind = e.kind, age = t - e.t, p = e.p, q = e.q, actor = e.actor, text = e.text }
			)
		end
	end
	local words = {}
	for _, w in film.words do
		if t >= w.t and t < w.t + 1.2 then
			table.insert(words, { text = w.text, age = t - w.t, p = w.p, actor = w.actor })
		end
	end
	local cap = nil
	for _, c in film.captions do
		if t >= c.t0 and t < c.t1 then
			cap = c.text
		end
	end
	table.insert(frames, {
		i = i,
		t = t,
		cam = cam,
		look = look,
		actors = actors,
		fx = fx,
		words = words,
		caption = cap,
		title = if t >= titleAt then t - titleAt else nil,
	})
end

local events = {}
for _, e in film.events do
	if e.t < seconds then
		table.insert(events, e)
	end
end

fs.writeDir("art/export/intro")
fs.writeFile(
	"art/export/intro/film.json",
	serde.encode("json", {
		fps = FPS,
		seconds = seconds,
		coldOpen = film.coldOpen,
		titleAt = titleAt,
		ground = Config.City.ground.y,
		tower = { st.tower.x, st.tower.z, st.tower.sx, st.tower.sz, st.tower.top, st.tower.base },
		r = st.r,
		f = st.f,
		street = st.street,
		buildings = near,
		events = events,
		frames = frames,
	})
)
print(string.format("film: %d frames at %d fps (%.1f s), %d buildings", #frames, FPS, seconds, #near))
