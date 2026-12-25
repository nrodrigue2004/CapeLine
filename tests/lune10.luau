-- Runs a test or sim script written for Lune 0.8.9 on Lune 0.10 (2026-12-25: 0.8.9 loses wakeups in its async
-- requires and file reads and then spins forever; 0.10.4 does not). 0.10 changed what "./x" means inside an
-- init.luau, so this loads each file itself with the 0.8.9 rule: a path is relative to the requiring file's folder.
--   lune10 run tests/lune10.luau tests/run.luau build/Capeline.rbxl     (tests/run.sh does this when lune10 exists)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local BUILTIN = {
	["@lune/fs"] = fs,
	["@lune/luau"] = luau,
	["@lune/process"] = process,
	["@lune/roblox"] = require("@lune/roblox"),
	["@lune/serde"] = require("@lune/serde"),
	["@lune/task"] = require("@lune/task"),
	["@lune/datetime"] = require("@lune/datetime"),
	["@lune/regex"] = require("@lune/regex"),
	["@lune/stdio"] = require("@lune/stdio"),
}
local args = process.args
local target = args[1]
local rest = table.move(args, 2, #args, 1, {})
-- the script sees its own arguments, as if it were run itself
BUILTIN["@lune/process"] = setmetatable({ args = rest }, { __index = process })

local cache: { [string]: { any } } = {}

local function norm(path: string): string
	local out = {}
	for _, part in string.split(path, "/") do
		if part == ".." and #out > 0 and out[#out] ~= ".." then
			table.remove(out)
		elseif part ~= "." and part ~= "" then
			table.insert(out, part)
		end
	end
	return table.concat(out, "/")
end

local function find(path: string): string?
	for _, tail in { "", ".luau", ".lua", "/init.luau", "/init.lua" } do
		if fs.isFile(path .. tail) then
			return path .. tail
		end
	end
	return nil
end

-- Lune 0.10 keeps a mesh's or texture's id only as a Content value (MeshContent.Uri): the old string properties
-- error. Reads of them in the test files go through this.
local CONTENT = {
	MeshId = "MeshContent",
	TextureID = "TextureContent",
	ColorMap = "ColorMapContent",
	NormalMap = "NormalMapContent",
	MetalnessMap = "MetalnessMapContent",
	RoughnessMap = "RoughnessMapContent",
}
local function content(inst: any, prop: string): any
	local ok, v = pcall(function()
		return inst[prop]
	end)
	if ok then
		return v
	end
	return inst[CONTENT[prop]].Uri or ""
end
local function reads(src: string): string
	for prop in CONTENT do
		for _, obj in { "([%a_][%w_]*)", "(%b())" } do
			src = string.gsub(src, obj .. "%." .. prop .. "(%f[^%w_]%s*=?=?)", function(o, after)
				if string.match(after, "=$") and not string.match(after, "==$") then
					return nil -- a write
				end
				return string.format('__content(%s, "%s")%s', o, prop, after)
			end)
		end
	end
	return src
end

-- a chunk a test loads from the place's own scripts reads them the same way
BUILTIN["@lune/luau"] = {
	compile = luau.compile,
	load = function(src: any, opts: any)
		if type(src) == "string" and opts and opts.environment then
			opts.environment.__content = content
			src = reads(src)
		end
		return luau.load(src, opts)
	end,
}

local loadFile
local function requirer(file: string)
	local dir = string.match(file, "^(.*)/[^/]*$") or "."
	return function(name: any): any
		if type(name) ~= "string" then
			error("require takes a path here, got " .. typeof(name), 2)
		end
		if BUILTIN[name] then
			return BUILTIN[name]
		end
		local full = find(norm(dir .. "/" .. name))
		if not full then
			error(string.format("%s: no module at %s", file, name), 2)
		end
		return loadFile(full)
	end
end

function loadFile(file: string): any
	local hit = cache[file]
	if hit then
		if #hit == 0 then
			error("cyclic require of " .. file)
		end
		return hit[1]
	end
	cache[file] = {}
	-- `require` is a local on the file's own first line, so line numbers and fast builtins stay
	local text = fs.readFile(file)
	if string.sub(file, 1, 6) == "tests/" or string.sub(file, 1, 4) == "src/" then
		text = reads(text)
	end
	local src = "local require, __content = ... " .. text
	local fn = luau.load(luau.compile(src, { optimizationLevel = 2, debugLevel = 1 }), {
		debugName = file,
		codegenEnabled = process.env.CODEGEN ~= "0",
	})
	local out = fn(requirer(file), content)
	cache[file] = { if out == nil then false else out }
	return out
end

loadFile(norm(target))
