--!strict
-- The window in Studio. It only draws; what the buttons do comes in through `actions`.

local walk = require("./walk")

export type Actions = {
	game: () -> (),
	selection: () -> (),
	watch: (boolean) -> (),
	open: (walk.Result, number) -> (),
	quarantine: (walk.Result) -> (),
}

local DARK = {
	back = Color3.fromRGB(34, 33, 38), raised = Color3.fromRGB(50, 48, 56), line = Color3.fromRGB(62, 60, 69),
	text = Color3.fromRGB(242, 239, 233), dim = Color3.fromRGB(176, 171, 181), accent = Color3.fromRGB(245, 185, 66),
	onAccent = Color3.fromRGB(38, 28, 6), danger = Color3.fromRGB(255, 128, 110), good = Color3.fromRGB(134, 214, 150),
}
local LIGHT = {
	back = Color3.fromRGB(252, 250, 246), raised = Color3.fromRGB(237, 233, 225), line = Color3.fromRGB(222, 216, 206),
	text = Color3.fromRGB(38, 34, 42), dim = Color3.fromRGB(99, 92, 104), accent = Color3.fromRGB(245, 185, 66),
	onAccent = Color3.fromRGB(38, 28, 6), danger = Color3.fromRGB(184, 45, 28), good = Color3.fromRGB(30, 115, 60),
}

local function new(class: string, props: { [string]: any }, children: { any }?): any
	local object: any = Instance.new(class :: any)
	for name, v in props do
		object[name] = v
	end
	for _, child in children or {} do
		child.Parent = object
	end
	return object
end

local function plural(n: number, one: string, many: string): string
	return if n == 1 then `1 {one}` else `{n} {many}`
end

-- `hook` connects a click; the tests pass their own
local function build(parent: any, dark: boolean, watching: boolean, hook: (any, () -> ()) -> (), actions: Actions)
	local c = if dark then DARK else LIGHT

	local function pad(x: number, top: number, bottom: number): any
		return new("UIPadding", { PaddingLeft = UDim.new(0, x), PaddingRight = UDim.new(0, x), PaddingTop = UDim.new(0, top), PaddingBottom = UDim.new(0, bottom) })
	end
	local function list(gap: number, across: boolean?): any
		return new("UIListLayout", {
			Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder,
			FillDirection = if across then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
			VerticalAlignment = if across then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
		})
	end
	local function label(name: string, text: string, size: number, color: Color3, bold: boolean?, order: number?): any
		return new("TextLabel", {
			Name = name, Text = text, TextSize = size, TextColor3 = color, BackgroundTransparency = 1, LayoutOrder = order or 0,
			Font = if bold then Enum.Font.BuilderSansBold else Enum.Font.BuilderSans, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		})
	end
	local function button(name: string, text: string, main: boolean, order: number, click: () -> ()): any
		local b = new("TextButton", {
			Name = name, Text = text, TextSize = 15, LayoutOrder = order, AutoButtonColor = true, BorderSizePixel = 0,
			Font = Enum.Font.BuilderSansBold, TextColor3 = if main then c.onAccent else c.text,
			BackgroundColor3 = if main then c.accent else c.raised, Size = UDim2.new(0, 0, 0, 30), AutomaticSize = Enum.AutomaticSize.X,
		}, { pad(12, 0, 0), new("UICorner", { CornerRadius = UDim.new(0, 5) }) })
		hook(b, click)
		return b
	end
	local function row(name: string, order: number, children: { any }): any
		table.insert(children, list(8, true))
		return new("Frame", { Name = name, BackgroundTransparency = 1, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 30) }, children)
	end

	local title = label("Title", "", 21, c.text, true, 1)
	local detail = label("Detail", "", 15, c.dim, false, 2)
	local watch
	local function watchText()
		watch.Text = if watching then "Watching what you insert: on" else "Watching what you insert: off"
		watch.TextColor3 = if watching then c.good else c.dim
	end
	watch = new("TextButton", {
		Name = "Watch", TextSize = 15, Font = Enum.Font.BuilderSans, BackgroundTransparency = 1, LayoutOrder = 4,
		TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 24),
	})
	watchText()
	hook(watch, function()
		watching = not watching
		watchText()
		actions.watch(watching)
	end)
	local head = new("Frame", {
		Name = "Head", BackgroundTransparency = 1, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
	}, {
		pad(14, 14, 10), list(8), title, detail, watch,
		row("Buttons", 3, { button("Game", "Scan the game", true, 1, actions.game), button("Selection", "Scan selection", false, 2, actions.selection) }),
	})
	local body = new("Frame", {
		Name = "Results", BackgroundTransparency = 1, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
	}, { list(0) })
	local root = new("ScrollingFrame", {
		Name = "TrojanOof", BackgroundColor3 = c.back, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, 0), CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8, ScrollingDirection = Enum.ScrollingDirection.Y,
	}, { list(0), head, body })
	root.Parent = parent

	local function say(text: string, more: string, color: Color3?)
		title.Text = text
		title.TextColor3 = color or c.text
		detail.Text = more
	end
	local function clear()
		for _, child in body:GetChildren() do
			if child.ClassName ~= "UIListLayout" then
				child:Destroy()
			end
		end
	end

	local function show(results: { walk.Result }, count: number, what: string)
		clear()
		local danger = 0
		for _, r in results do
			danger += if r.level == "danger" then 1 else 0
		end
		local looked = `Looked at {plural(count, "script", "scripts")} in {what}.`
		if danger > 0 then
			say(`{plural(danger, "script is", "scripts are")} dangerous`, `{looked} {if danger == 1 then "Quarantine stops it, and you can still read it." else "Quarantine stops them, and you can still read them."}`, c.danger)
		elseif #results > 0 then
			say(`{plural(#results, "script", "scripts")} to look at`, `{looked} Nothing that is surely bad, but read these.`, c.accent)
			if not dark then
				title.TextColor3 = c.text
			end
		elseif count == 0 then
			say("No scripts here", `There are no scripts in {what}, so nothing can run.`)
		else
			say("Nothing suspicious", `{looked} This finds known tricks. It cannot promise that a script is good.`, c.good)
		end
		for i, r in results do
			local box = new("Frame", {
				Name = "Result", BackgroundTransparency = 1, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			}, {
				pad(14, 0, 14), list(6),
				new("Frame", { Name = "Rule", LayoutOrder = 0, BackgroundColor3 = c.line, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1) }),
				new("Frame", { Name = "Gap", LayoutOrder = 0, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 2) }),
				label("Name", r.name, 17, if r.level == "danger" then c.danger else c.text, true, 1),
				label("Path", r.path, 13, c.dim, false, 2),
			})
			for j, f in r.findings do
				if j > 6 then
					label("More", `and {plural(#r.findings - 6, "more thing", "more things")}`, 14, c.dim, false, 10).Parent = box
					break
				end
				label("Why", `Line {f.line}: {f.why}`, 15, c.text, false, 2 + j).Parent = box
			end
			local first = r.findings[1].line
			row("Buttons", 20, {
				button("Open", `Open line {first}`, false, 1, function() actions.open(r, first) end),
				button("Quarantine", "Quarantine", false, 2, function() actions.quarantine(r) end),
			}).Parent = box
			box.Parent = body
		end
	end

	say("What is in that free model?", "Models from the Toolbox can carry scripts that give your game to a stranger. Scan the game, or select a model and scan only that.")
	return { show = show, say = say, clear = clear, root = root }
end

return { build = build }
