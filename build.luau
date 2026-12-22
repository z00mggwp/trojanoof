-- Puts the files of src together: lune run build
-- dist/TrojanOof.lua is the plugin, dist/oof.luau the command line.
local fs = require("@lune/fs")

local function bundle(main: string, modules: { string }): string
	local out = {
		"-- Trojan Oof: finds backdoors and viruses in Roblox models.",
		"-- https://github.com/z00mggwp/trojanoof, MIT license. Put together from the files in src, nothing is minified.",
		"local parts, loaded = {}, {}",
		"local function part(name)",
		"\tif loaded[name] == nil then loaded[name] = parts[name]() end",
		"\treturn loaded[name]",
		"end",
		"",
	}
	local function read(path: string): string
		local text = string.gsub(fs.readFile(path), "\r\n", "\n")
		text = string.gsub(text, "^%-%-!strict\n", "")
		return (string.gsub(text, 'require%("%./(%w+)"%)', 'part("%1")'))
	end
	for _, name in modules do
		-- Types of another file are not known here
		local text = read(`src/{name}.luau`)
		text = string.gsub(text, "export type", "type")
		text = string.gsub(text, "%f[%w](%w+)%.([RF]%l+)%f[%W]", function(file, kind)
			return if table.find(modules, file) and (kind == "Result" or kind == "Finding") then "any" else nil
		end)
		text = string.gsub(text, "lexer%.Token", "any")
		table.insert(out, `parts["{name}"] = function()\n{text}end\n`)
	end
	table.insert(out, read(main))
	return table.concat(out, "\n")
end

if not fs.isDir("dist") then
	fs.writeDir("dist")
end
fs.writeFile("dist/TrojanOof.lua", bundle("src/plugin.luau", { "lexer", "rules", "walk", "panel" }))
fs.writeFile("dist/oof.luau", bundle("src/cli.luau", { "lexer", "rules", "walk" }))
print("wrote dist/TrojanOof.lua and dist/oof.luau")
