--!strict
-- Splits Luau source into tokens. Comments are dropped, strings are decoded, so
-- that the rules see what the script does and not how it is written.

export type Token = {
	kind: "name" | "number" | "string" | "op",
	value: string,
	line: number,
	-- a string that was written with numbers, as in "\114\101\113"
	coded: boolean?,
}

local PLAIN = { n = "\n", t = "\t", r = "\r", a = "\a", b = "\b", f = "\f", v = "\v" }

local function decode(raw: string): (string, boolean)
	if not string.find(raw, "\\", 1, true) then
		return raw, false
	end
	local out, coded, i = {}, 0, 1
	while i <= #raw do
		local c = string.sub(raw, i, i)
		if c ~= "\\" then
			local stop = (string.find(raw, "\\", i, true) or #raw + 1) - 1
			table.insert(out, string.sub(raw, i, stop))
			i = stop + 1
			continue
		end
		local digits = string.match(raw, "^%d%d?%d?", i + 1)
		local hex = string.match(raw, "^x(%x%x)", i + 1)
		local wide = string.match(raw, "^u{(%x+)}", i + 1)
		if digits then
			table.insert(out, string.char((tonumber(digits) :: number) % 256))
			coded += 1
			i += 1 + #digits
		elseif hex then
			table.insert(out, string.char(tonumber(hex, 16) :: number))
			coded += 1
			i += 4
		elseif wide then
			local ok, char = pcall(utf8.char, tonumber(wide, 16) or 0)
			table.insert(out, if ok then char else "?")
			coded += 1
			i += 4 + #wide
		else
			local z = string.match(raw, "^z%s*", i + 1)
			if z then
				i += 1 + #z
			else
				local n = string.sub(raw, i + 1, i + 1)
				table.insert(out, PLAIN[n] or n)
				i += 2
			end
		end
	end
	return table.concat(out), coded > 2
end

local function lex(source: string): { Token }
	local tokens: { Token } = {}
	local i, line, size = 1, 1, #source
	local function lines(from: number, to: number)
		local at = from
		while true do
			local n = string.find(source, "\n", at, true)
			if not n or n > to then
				break
			end
			line += 1
			at = n + 1
		end
	end
	local function add(kind, value, coded: boolean?)
		table.insert(tokens, { kind = kind, value = value, line = line, coded = coded } :: any)
	end
	-- the end of a [[long]] or [=[longer]=] bracket that begins at `at`
	local function long(at: number): (number?, number?, number?)
		local _, open, eq = string.find(source, "^%[(=*)%[", at)
		if not open then
			return nil
		end
		local from, to = string.find(source, "]" .. eq .. "]", open + 1, true)
		return open + 1, (from or size + 1) - 1, to or size
	end
	while i <= size do
		local _, space = string.find(source, "^%s+", i)
		if space then
			lines(i, space)
			i = space + 1
			continue
		end
		local c = string.sub(source, i, i)
		local two = string.sub(source, i, i + 1)
		if two == "--" then
			local _, _, stop = long(i + 2)
			local last = stop or (string.find(source, "\n", i, true) or size + 1) - 1
			lines(i, last)
			i = last + 1
		elseif string.find(c, "[%a_]") then
			local _, stop = string.find(source, "^[%w_]+", i)
			add("name", string.sub(source, i, stop))
			i = (stop :: number) + 1
		elseif string.find(c, "%d") or string.find(two, "^%.%d") then
			local _, stop = string.find(source, "^[%w_%.]+", i)
			add("number", (string.gsub(string.sub(source, i, stop), "_", "")))
			i = (stop :: number) + 1
		elseif c == '"' or c == "'" or c == "`" then
			local j = i + 1
			while j <= size do
				local ch = string.sub(source, j, j)
				if ch == "\\" then
					j += 2
				elseif ch == c or (ch == "\n" and c ~= "`") then
					break
				else
					j += 1
				end
			end
			local text, coded = decode(string.sub(source, i + 1, j - 1))
			add("string", text, coded)
			lines(i, math.min(j, size))
			i = j + 1
		elseif c == "[" and string.find(source, "^%[=*%[", i) then
			local from, to, stop = long(i)
			add("string", string.sub(source, from :: number, to))
			lines(i, stop :: number)
			i = (stop :: number) + 1
		elseif string.sub(source, i, i + 2) == "..." then
			add("op", "...")
			i += 3
		elseif two == ".." or two == "==" or two == "~=" or two == "<=" or two == ">=" or two == "::" or two == "->" then
			add("op", two)
			i += 2
		else
			add("op", c)
			i += 1
		end
	end
	return tokens
end

return { lex = lex }
