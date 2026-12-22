--!strict
-- What makes a script suspicious. Every rule says in plain words what the code does.

local lexer = require("./lexer")

export type Finding = {
	rule: string,
	-- "danger": hands your game to someone else, or hides what it does. "check": can be fine, look at it.
	level: "danger" | "check",
	line: number,
	why: string,
}

-- Words that have no reason to be hidden
local SECRET = {
	"require", "loadstring", "getfenv", "setfenv", "HttpService", "GetAsync", "PostAsync", "RequestAsync",
	"MarketplaceService", "TeleportService", "InsertService", "PromptPurchase", "LoadAsset",
}
local OBFUSCATORS = {
	["luraph"] = "Luraph", ["ironbrew"] = "IronBrew", ["moonsec"] = "MoonSec", ["wearedevs.net/obfuscator"] = "WeAreDevs",
}
local HTTP = { GetAsync = true, RequestAsync = true, HttpGet = true, HttpGetAsync = true }
local BUY = {
	PromptPurchase = true, PromptGamePassPurchase = true, PromptProductPurchase = true, PromptBundlePurchase = true,
	PromptSubscriptionPurchase = true, PromptPremiumPurchase = true,
}
local TELEPORT = { Teleport = true, TeleportAsync = true, TeleportToPlaceInstance = true, TeleportPartyAsync = true }

local function secretIn(text: string): string?
	for _, word in SECRET do
		if string.find(text, word, 1, true) then
			return word
		end
	end
	return nil
end

local function scan(source: string): { Finding }
	local found: { Finding } = {}
	local seen: { [string]: boolean } = {}
	local function add(rule: string, level: "danger" | "check", line: number, why: string)
		local key = rule .. ":" .. line
		if not seen[key] then
			seen[key] = true
			table.insert(found, { rule = rule, level = level, line = line, why = why })
		end
	end

	local tokens = lexer.lex(source)
	local function value(i: number): string
		local t = tokens[i]
		return if t and t.kind ~= "string" then t.value else ""
	end
	local function number(i: number): string?
		local t = tokens[i]
		if not t or t.kind ~= "number" then
			return nil
		end
		local n = tonumber(t.value)
		return if n and n >= 1000 then string.format("%.0f", n) else nil
	end

	-- First look: which words are there, and which names stand for a number
	local has: { [string]: boolean } = {}
	local numbers: { [string]: string } = {}
	for i, t in tokens do
		if t.kind == "name" then
			has[t.value] = true
			local n = number(i + 2)
			if n and value(i + 1) == "=" then
				numbers[t.value] = n
			end
		end
	end
	local http = false
	for word in HTTP do
		http = http or has[word] == true
	end

	-- A piece of text that is put together: "re".."quire", string.char(114, 101), ("eriuqer"):reverse()
	local function text(i: number): (string?, number, boolean)
		local out, tricks, at = {}, false, i
		while true do
			local t = tokens[at]
			if not t then
				break
			elseif t.kind == "string" then
				local s = t.value
				tricks = tricks or t.coded == true
				at += 1
				local back = if value(at) == ")" then at + 1 else at
				if value(back) == ":" and value(back + 1) == "reverse" then
					s, tricks, at = string.reverse(s), true, back + 4
				end
				table.insert(out, s)
			elseif t.value == "(" and tokens[at + 1] and tokens[at + 1].kind == "string" then
				at += 1
				continue
			elseif t.value == "string" and value(at + 1) == "." and value(at + 2) == "char" and value(at + 3) == "(" then
				at += 4
				while tokens[at] and tokens[at].kind == "number" do
					table.insert(out, string.char((tonumber(tokens[at].value) or 0) // 1 % 256))
					at += if value(at + 1) == "," then 2 else 1
				end
				tricks = true
				at += 1
			elseif t.value == "string" and value(at + 1) == "." and value(at + 2) == "reverse" and value(at + 3) == "(" and tokens[at + 4] and tokens[at + 4].kind == "string" then
				table.insert(out, string.reverse(tokens[at + 4].value))
				tricks = true
				at += 6
			else
				break
			end
			if value(at) ~= ".." then
				break
			end
			at += 1
		end
		if #out == 0 then
			return nil, i + 1, false
		end
		return table.concat(out), math.max(at, i + 1), tricks or #out > 1
	end

	local skip = 0
	for i, t in tokens do
		local v, line = t.value, t.line
		if i >= skip and (t.kind == "string" or v == "string") then
			local s, after, tricks = text(i)
			if s then
				skip = after
				local word = secretIn(s)
				if word and tricks then
					add("hidden-word", "danger", line, `Hides the word "{word}" so that you do not find it. Honest scripts have no reason to.`)
				elseif not word then
					local back = secretIn(string.reverse(s))
					if back then
						add("hidden-word", "danger", line, `Has the word "{back}" written backwards so that you do not find it.`)
					end
				end
				local low = string.lower(s)
				if string.find(low, "discord%a*%.com/api/webhooks") or string.find(low, "webhook.site", 1, true) then
					add("webhook", "check", line, "Sends messages about your game to somebody's Discord channel. Fine if the channel is yours.")
				end
			end
		end
		if t.kind ~= "name" then
			continue
		end
		local before, next = value(i - 1), value(i + 1)
		if v == "require" and before ~= "." and before ~= ":" then
			local id = number(i + 2) or (value(i + 3) == ")" and numbers[value(i + 2)] or nil)
			if next == "(" and id then
				add("remote-module", "danger", line, `Runs code that is not in your game: asset {id}. Its owner can change that code at any time. Some admin systems work like this, so look at who owns it: https://create.roblox.com/store/asset/{id}`)
			elseif next == "(" and value(i + 2) == "tonumber" then
				add("remote-module", "danger", line, "Runs code that is not in your game, and hides the number of the asset.")
			elseif next ~= "(" and next ~= "{" and before == "=" and (tokens[i + 1] == nil or tokens[i + 1].kind ~= "string") then
				add("renamed", "check", line, "Gives require another name, which makes it harder to see what is loaded.")
			end
		elseif v == "loadstring" and before ~= "." then
			if has.OnServerEvent then
				add("remote-control", "danger", line, "Runs text as code in a script that listens to players. A player can run anything on your server.")
			elseif http then
				add("download", "danger", line, "Downloads text from the internet and runs it as code. Whoever owns the address owns your game.")
			else
				add("loadstring", "check", line, "Runs text as code. Find out where the text comes from.")
			end
		elseif (v == "getfenv" or v == "setfenv") and before ~= "." then
			local close = if next == "(" and value(i + 2) == ")" then i + 3 else i + 4
			if v == "getfenv" and value(close) == "[" then
				add("hidden-call", "danger", line, "Calls a function in a roundabout way (getfenv()[...]) so that you do not see which one.")
			else
				add("environment", "check", line, `Uses {v}, an old function that hidden code likes to use. Old but honest scripts use it too.`)
			end
		elseif v == "LoadAsset" and next == "(" and (number(i + 2) or numbers[value(i + 2)]) then
			add("load-asset", "check", line, `Puts asset {number(i + 2) or numbers[value(i + 2)]} into your game while it runs.`)
		elseif TELEPORT[v] and next == "(" and (number(i + 2) or numbers[value(i + 2)]) then
			add("teleport", "check", line, `Sends your players to another place: {number(i + 2) or numbers[value(i + 2)]}. Is it yours?`)
		elseif BUY[v] and next == "(" then
			for j = i + 2, i + 10 do
				local id = number(j) or numbers[value(j)]
				if id then
					add("purchase", "check", line, `Asks your players to buy item {id}. If it is not yours, somebody else gets the Robux.`)
					break
				end
			end
		elseif v == "script" and next == ":" and string.lower(value(i + 2)) == "clone" and (has.GetDescendants or has.GetChildren or has.DescendantAdded or has.children) then
			add("spreads", "danger", line, "Copies itself into other objects, as a virus does.")
		end
	end

	-- The rest is about how the text looks
	local at, count = 1, 0
	while at <= #source do
		local stop = string.find(source, "\n", at, true) or #source + 1
		count += 1
		if stop - at > 120 then
			local text = string.sub(source, at, stop - 1)
			local _, last = string.find(text, string.rep("[ \t]", 100) .. "[ \t]*")
			local rest = if last then string.sub(text, last + 1) else ""
			if string.find(rest, "%S") and not string.find(rest, "^%-%-") then
				add("far-right", "danger", count, "Has code far to the right behind a lot of spaces, where you do not see it.")
			elseif #text > 3000 then
				add("unreadable", "check", count, `Has a line of {#text} letters. That is data, or code that somebody made unreadable.`)
			end
		end
		at = stop + 1
	end
	local low = string.lower(source)
	for mark, name in OBFUSCATORS do
		local where = string.find(low, mark, 1, true)
		if where then
			local _, n = string.gsub(string.sub(source, 1, where), "\n", "")
			add("obfuscated", "danger", n + 1, `Was made unreadable with {name}. Nobody can tell what it does.`)
		end
	end

	-- A script that already does something bad and also asks if it runs in Studio
	local bad = false
	for _, f in found do
		bad = bad or f.level == "danger"
	end
	if bad and has.IsStudio then
		for i, t in tokens do
			if t.value == "IsStudio" then
				add("hides-in-studio", "danger", t.line, "Behaves differently in Studio, so you do not notice it while you test.")
				break
			end
		end
	end
	table.sort(found, function(a, b)
		if a.level ~= b.level then
			return a.level == "danger"
		end
		return a.line < b.line
	end)
	return found
end

return { scan = scan }
