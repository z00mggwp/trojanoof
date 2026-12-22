--!strict
-- lune run oof game.rbxl model.rbxm src/
-- Ends with 1 when something dangerous was found, so it can guard a repository.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local walk = require("./walk")
local rules = require("./rules")

local danger, checks, count = 0, 0, 0

local function report(where: string, findings: { any })
	print(where)
	for _, f in findings do
		print(`  {if f.level == "danger" then "DANGER" else "check "}  line {f.line}: {f.why}`)
		if f.level == "danger" then
			danger += 1
		else
			checks += 1
		end
	end
end

local function open(path: string)
	if fs.isDir(path) then
		local names = fs.readDir(path)
		table.sort(names)
		for _, name in names do
			if string.sub(name, 1, 1) ~= "." and name ~= "node_modules" then
				open(`{path}/{name}`)
			end
		end
		return
	end
	local kind = string.lower(string.match(path, "%.(%w+)$") or "")
	if kind == "lua" or kind == "luau" then
		count += 1
		local found = rules.scan(fs.readFile(path))
		if #found > 0 then
			report(path, found)
		end
	elseif string.find(kind, "^rbx[lm]x?$") then
		local data = fs.readFile(path)
		local roots
		if string.find(kind, "^rbxl") then
			roots = { roblox.deserializePlace(data) }
		else
			roots = roblox.deserializeModel(data)
		end
		local results, n = walk.walk(roots :: any, function(object)
			return object.Source
		end)
		count += n
		for _, r in results do
			report(`{path}: {r.path}`, r.findings)
		end
	end
end

local paths = {}
for _, a in process.args do
	if a ~= "--" then
		table.insert(paths, a)
	end
end
if #paths == 0 then
	print("Give it a place, a model or a folder with scripts: lune run oof game.rbxl")
	process.exit(2)
end
for _, path in paths do
	if not fs.isFile(path) and not fs.isDir(path) then
		print(`There is no {path}`)
		process.exit(2)
	end
	local ok, problem = pcall(open, path)
	if not ok then
		print(`Could not read {path}: {problem}`)
		process.exit(2)
	end
end
print(`{count} scripts, {danger} dangerous things, {checks} to check`)
process.exit(if danger > 0 then 1 else 0)
