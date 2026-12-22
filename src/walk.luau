--!strict
-- Goes through a game or a model and looks at every script, and at where it sits.

local rules = require("./rules")

export type Result = {
	script: any,
	name: string,
	path: string,
	level: "danger" | "check",
	findings: { rules.Finding },
}

-- Nobody puts a script into these by hand
local ODD = {
	Weld = true, WeldConstraint = true, Motor6D = true, ManualWeld = true, Snap = true, Decal = true, Texture = true,
	SpecialMesh = true, BlockMesh = true, CylinderMesh = true, Attachment = true, ParticleEmitter = true, Fire = true,
	Smoke = true, Sparkles = true, PointLight = true, SpotLight = true, SurfaceLight = true, BodyVelocity = true,
}
local OLD_VIRUSES = {
	["vaccine"] = true, ["infected"] = true, ["4d being"] = true, ["no samurai plzzz"] = true, ["n00b 4tt4ck!!!"] = true,
	["oh snap you got infected xd xd xd"] = true, ["wormed"] = true,
}

local function isScript(object: any): boolean
	local class = object.ClassName
	return class == "Script" or class == "LocalScript" or class == "ModuleScript"
end

local function look(object: any, source: string): Result?
	local findings = rules.scan(source)
	local parent = object.Parent
	local name = object.Name
	if OLD_VIRUSES[string.lower(name)] then
		table.insert(findings, { rule = "virus-name", level = "check", line = 1, why = `Is called "{name}", like an old Roblox virus.` } :: any)
	end
	if not string.find(name, "%S") then
		table.insert(findings, { rule = "no-name", level = "check", line = 1, why = "Has an empty name, so it is easy to overlook in the Explorer." } :: any)
	end
	if parent and ODD[parent.ClassName] then
		table.insert(findings, { rule = "odd-place", level = "check", line = 1, why = `Sits inside a {parent.ClassName}, where nobody looks for scripts.` } :: any)
	end
	if #findings == 0 then
		return nil
	end
	return {
		script = object,
		name = if string.find(name, "%S") then name else "(no name)",
		path = object:GetFullName(),
		level = if findings[1].level == "danger" then "danger" else "check",
		findings = findings,
	}
end

-- `read` gives the source of a script. `pause` is called now and then so that Studio does not freeze.
local function walk(roots: { any }, read: (any) -> string, pause: ((number) -> ())?): ({ Result }, number)
	local results: { Result } = {}
	local seen, count = {}, 0
	local function visit(object: any)
		if not isScript(object) or seen[object] then
			return
		end
		seen[object] = true
		count += 1
		local ok, source = pcall(read, object)
		local result = look(object, if ok and type(source) == "string" then source else "")
		if result then
			table.insert(results, result)
		end
		if pause and count % 40 == 0 then
			pause(count)
		end
	end
	for _, root in roots do
		visit(root)
		for _, object in root:GetDescendants() do
			visit(object)
		end
	end
	table.sort(results, function(a, b)
		if a.level ~= b.level then
			return a.level == "danger"
		end
		return a.path < b.path
	end)
	return results, count
end

return { walk = walk, look = look, isScript = isScript }
