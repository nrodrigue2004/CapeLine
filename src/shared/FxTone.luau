--!strict
-- FxTone: the effects' film grade (nate 2026-12-24: the game feels kiddish; the approved tone is "a serious superhero
-- movie that still has some fun in it": less glow, more dust, sparks, smoke and cracks that stay). Pure numbers, so
-- Lune tests it. The numbers are Config.Fx.tone.
-- * grade: every effect colour loses its candy: pulled toward its own grey, a little darker. Greys and white stay
--   (a white-hot core is still white-hot), and a hue is never changed, so every power path keeps its own colour.
-- * soot: smoke, dust and rubble take the colour of the street, with only a breath of the power's colour in them.
--   (What every hit kicks up on top of its element is Config.Fx.lib.grit, added by Shared.FxPlan.plan.)
-- * embers: how many embers a reward throws over the screen on this preset (Fx.JuiceFx).

local FxTone = {}

export type Tone = any

-- r, g, b from 0 to 1 in, graded r, g, b out
function FxTone.grade(T: Tone, r: number, g: number, b: number): (number, number, number)
	local hi, lo = math.max(r, g, b), math.min(r, g, b)
	if hi - lo < T.greyBelow then
		return r, g, b
	end
	local l = 0.299 * r + 0.587 * g + 0.114 * b
	local s, v = T.sat, T.value
	return math.clamp((l + (r - l) * s) * v, 0, 1),
		math.clamp((l + (g - l) * s) * v, 0, 1),
		math.clamp((l + (b - l) * s) * v, 0, 1)
end

-- the colour a sooty kind draws in: Config.Fx.tone.soot's colour with `keep` of the effect's own in it; nil: the kind
-- keeps the effect's colour (graded)
function FxTone.soot(T: Tone, kind: string, r: number, g: number, b: number): (number?, number?, number?)
	local c = T.soot[kind]
	if not c then
		return nil, nil, nil
	end
	local k = T.keep
	return c[1] / 255 * (1 - k) + r * k, c[2] / 255 * (1 - k) + g * k, c[3] / 255 * (1 - k) + b * k
end

-- embers over the screen for a reward of `n`, on a preset (none with reduced flashing)
function FxTone.embers(T: Tone, n: number, preset: string, reduce: boolean): number
	if reduce then
		return 0
	end
	local share = T.embers.share[preset] or T.embers.share.medium
	return math.min(T.embers.max, math.floor(n * share + 0.5))
end

return FxTone
