--!strict
-- Connects the window with Studio.

local walk = require("./walk")
local panel = require("./panel")

local Selection = game:GetService("Selection")
local ServerStorage = game:GetService("ServerStorage")
local History = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")

local PLACES = {
	"Workspace", "ReplicatedFirst", "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterGui", "StarterPack",
	"StarterPlayer", "Lighting", "SoundService", "Teams", "MaterialService", "TextChatService",
}
local QUARANTINE = "TrojanOof quarantine"

local toolbar = plugin:CreateToolbar("Trojan Oof")
local open = toolbar:CreateButton("TrojanOofOpen", "Finds backdoors and viruses in models from the Toolbox", "rbxasset://textures/ui/InspectMenu/ico_inspect.png", "Trojan Oof")
open.ClickableWhenViewportHidden = true
local window = plugin:CreateDockWidgetPluginGuiAsync("TrojanOof", DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 380, 560, 280, 240))
window.Title = "Trojan Oof"

local watching = plugin:GetSetting("watching") ~= false
local view: any
local last: { results: { any }, count: number, what: string }?
local busy = false

local function read(object: any): string
	return object.Source
end

local function inQuarantine(object: any): boolean
	local folder = ServerStorage:FindFirstChild(QUARANTINE)
	return folder ~= nil and object:IsDescendantOf(folder)
end

local function scan(roots: { any }, what: string)
	if busy then
		return
	end
	busy = true
	view.clear()
	view.say("Looking...", `Looking at the scripts in {what}.`)
	task.wait()
	local ok, results, count = pcall(walk.walk, roots, read, function(n)
		view.say("Looking...", `{n} scripts so far.`)
		task.wait()
	end)
	busy = false
	if not ok then
		view.say("That did not work", tostring(results))
		return
	end
	local kept = {}
	for _, r in results do
		if not inQuarantine(r.script) then
			table.insert(kept, r)
		end
	end
	last = { results = kept, count = count, what = what }
	view.show(kept, count, what)
end

local actions = {
	game = function()
		local roots = {}
		for _, name in PLACES do
			local ok, service = pcall(function() return game:GetService(name) end)
			if ok then
				table.insert(roots, service)
			end
		end
		scan(roots, "your game")
	end,
	selection = function()
		local roots = Selection:Get()
		if #roots == 0 then
			view.clear()
			view.say("Nothing is selected", "Click a model in the Explorer first, then scan the selection.")
			return
		end
		scan(roots, if #roots == 1 then roots[1].Name else `{#roots} objects`)
	end,
	watch = function(on)
		watching = on
		plugin:SetSetting("watching", on)
	end,
	open = function(result, line)
		Selection:Set({ result.script })
		plugin:OpenScript(result.script, line)
	end,
	quarantine = function(result)
		local record = History:TryBeginRecording("TrojanOof quarantine", "Quarantine a script")
		local ok, problem = pcall(function()
			local folder = ServerStorage:FindFirstChild(QUARANTINE)
			if not folder then
				folder = Instance.new("Folder")
				folder.Name = QUARANTINE
				folder.Parent = ServerStorage
			end
			result.script:SetAttribute("CameFrom", result.path)
			if result.script:IsA("BaseScript") then
				result.script.Disabled = true
			end
			result.script.Parent = folder
		end)
		if record then
			History:FinishRecording(record, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
		end
		if not ok then
			view.say("Could not move it", tostring(problem))
			return
		end
		if last then
			local kept = {}
			for _, r in last.results do
				if r ~= result then
					table.insert(kept, r)
				end
			end
			last.results = kept
			view.show(kept, last.count, last.what)
		end
	end,
}

local function draw()
	if view then
		view.root:Destroy()
	end
	view = panel.build(window, settings().Studio.Theme.Name ~= "Light", watching, function(object, click)
		object.Activated:Connect(click)
	end, actions)
	if last then
		view.show(last.results, last.count, last.what)
	end
end
draw()
settings().Studio.ThemeChanged:Connect(draw)

open.Click:Connect(function()
	window.Enabled = not window.Enabled
end)
window:GetPropertyChangedSignal("Enabled"):Connect(function()
	open:SetActive(window.Enabled)
end)

-- A model that was just inserted arrives in many small pieces: wait until it is complete
local fresh: { any } = {}
local waiting = false
game:GetService("Workspace").DescendantAdded:Connect(function(object)
	if not watching or not RunService:IsEdit() or not walk.isScript(object) then
		return
	end
	table.insert(fresh, object)
	if waiting then
		return
	end
	waiting = true
	task.delay(0.5, function()
		local roots = fresh
		fresh, waiting = {}, false
		local results, count = walk.walk(roots, read)
		-- Quiet when there is nothing dangerous, so that it does not get in the way
		if #results > 0 and results[1].level == "danger" and not busy then
			last = { results = results, count = count, what = "what you just inserted" }
			window.Enabled = true
			view.show(results, count, "what you just inserted")
		end
	end)
end)
