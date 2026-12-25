--!strict
-- SignDrop: the city's roof billboards as things that fall (2026-12-25, nate's overhaul doc 3D; Config.Brawl.drop; the
-- server's SignService). Pure: which boards there are (from the world's boxes), whether a blast breaks one's posts, and
-- where it comes down (out over the edge it faces, on the ground under it).

local SignDrop = {}

export type Sign = {
	id: number,
	x: number, -- the board's middle
	y: number,
	z: number,
	w: number,
	h: number,
	nx: number, -- the way it faces and falls
	nz: number,
	base: number, -- the roof it stands on
	down: boolean?,
	bid: number?,
}

-- Every billboard in the world's boxes: a thin upright board with a printed ad, or the kit's RoofBillboard
function SignDrop.find(boxes: { any }, max: number): { Sign }
	local out: { Sign } = {}
	for _, b in boxes do
		if #out >= max then
			break
		end
		local art = b.art
		if b.ad or (type(art) == "table" and art.name == "RoofBillboard") then
			local nz = -1
			if type(art) == "table" and art.ry then
				-- the kit's board faces its art's front (-z turned by ry)
				nz = if math.cos(math.rad(art.ry)) >= 0 then -1 else 1
			end
			table.insert(out, {
				id = #out + 1,
				x = b.cx,
				y = b.cy,
				z = b.cz,
				w = math.max(b.sx, b.sz),
				h = b.sy,
				nx = 0,
				nz = nz,
				base = if type(art) == "table" and art.y then art.y else b.cy - b.sy / 2 - 5.5,
			})
		end
	end
	return out
end

-- The nearest standing board a blast at (x, y, z) brings down, or nil
function SignDrop.hit(
	D: any,
	signs: { Sign },
	x: number,
	y: number,
	z: number,
	radius: number,
	dmg: number
): Sign?
	if dmg < D.minDamage then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, s in signs do
		if not s.down then
			-- to the board or its posts: the nearest point of a slab w wide from the roof to its top
			local dx = math.max(0, math.abs(x - s.x) - s.w / 2)
			local dy = math.max(0, s.base - y, y - (s.y + s.h / 2))
			local d = math.sqrt(dx * dx + dy * dy + (z - s.z) ^ 2)
			if d <= math.min(D.reach, radius + 3) and d < bestD then
				best, bestD = s, d
			end
		end
	end
	return best
end

-- Where it lands: out over the edge, on the first floor lower than its roof (a street, a lower roof), or flat on its own
-- roof when there is none within its reach
function SignDrop.landing(s: Sign, heightAt: (number, number) -> number): (number, number, number)
	for step = 2, 14 do
		local px, pz = s.x + s.nx * step * 2, s.z + s.nz * step * 2
		local h = heightAt(px, pz)
		if h < s.base - 6 then
			-- a little further out than the edge, so it does not scrape down the wall
			local ox, oz = px + s.nx * 5, pz + s.nz * 5
			local oh = heightAt(ox, oz)
			if oh < s.base - 6 then
				return ox, oz, oh
			end
			return px, pz, h
		end
	end
	return s.x + s.nx * 6, s.z + s.nz * 6, heightAt(s.x + s.nx * 6, s.z + s.nz * 6)
end

return SignDrop
