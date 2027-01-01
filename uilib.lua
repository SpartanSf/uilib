--[[
	uilib — a small modular UI builder for Roblox.
	Dark sidebar window, cards, pill toggles, thin sliders. Native instances only,
	no image assets. Returns the Library table, so it works both inline and with
	loadstring(game:HttpGet(url))().

	local UI = loadstring(game:HttpGet(url))()
	local window = UI.Window({ name = "MyHub", title = "My Hub" })
	local tab = window:Tab({ name = "Main", group = "General", icon = "aim" })
	local card = tab:Card({ title = "Aim", icon = "aim", column = 1 })
	local toggle = card:Toggle({ label = "Enabled", callback = function(on) end })
	card:Slider({ label = "FOV", min = 1, max = 180, default = 35, callback = print })

	Window:  Tab, Action, SetStatus, SelectTab, SetVisible, Ring, Pointer, Destroy
	Tab:     Card, Toolbar, List, SetBadge
	Card:    Toggle, Slider, Chips, Dropdown, Button, Text, MoveTo
	Toolbar: Search, Chip, Dropdown
	List:    Row, SetEmpty

	Every Set() method is silent: callbacks only fire for user input.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Library = {}

Library.Theme = {
	background = Color3.fromRGB(14, 14, 16),
	sidebar = Color3.fromRGB(17, 17, 20),
	card = Color3.fromRGB(22, 22, 26),
	control = Color3.fromRGB(31, 31, 37),
	hover = Color3.fromRGB(40, 40, 48),
	border = Color3.fromRGB(36, 36, 43),
	accent = Color3.fromRGB(187, 146, 248),
	onAccent = Color3.fromRGB(22, 14, 34),
	text = Color3.fromRGB(233, 233, 239),
	muted = Color3.fromRGB(129, 129, 142),
	faint = Color3.fromRGB(84, 84, 96),
	danger = Color3.fromRGB(240, 98, 110),
	white = Color3.fromRGB(255, 255, 255),
}

local FONT = Enum.Font.Gotham
local FONT_MEDIUM = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold

local SIDEBAR_WIDTH = 184
local TOPBAR_HEIGHT = 56

-- ---------------------------------------------------------------------------
-- Primitives
-- ---------------------------------------------------------------------------
local function new(className, props, children)
	local object = Instance.new(className)
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
	end
	local parent = nil
	for key, value in pairs(props or {}) do
		if key == "Parent" then
			parent = value
		else
			object[key] = value
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = object
	end
	object.Parent = parent
	return object
end

local function corner(radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function round()
	return new("UICorner", { CornerRadius = UDim.new(1, 0) })
end

local function stroke(color, thickness, transparency)
	return new("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function padding(top, right, bottom, left)
	return new("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right),
		PaddingBottom = UDim.new(0, bottom),
		PaddingLeft = UDim.new(0, left),
	})
end

local function listLayout(gap, direction, verticalAlignment)
	return new("UIListLayout", {
		Padding = UDim.new(0, gap),
		FillDirection = direction or Enum.FillDirection.Vertical,
		VerticalAlignment = verticalAlignment or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

local function frame(props, children)
	if props.BackgroundColor3 == nil then
		props.BackgroundTransparency = 1
	end
	return new("Frame", props, children)
end

local function label(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or FONT
	props.TextSize = props.TextSize or 12
	props.TextColor3 = props.TextColor3 or Library.Theme.text
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return new("TextLabel", props)
end

local function button(props, children)
	props.AutoButtonColor = false
	props.Text = props.Text or ""
	props.Font = props.Font or FONT_MEDIUM
	props.TextSize = props.TextSize or 12
	props.TextColor3 = props.TextColor3 or Library.Theme.text
	return new("TextButton", props, children)
end

local function tween(object, props)
	TweenService:Create(object, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

-- ---------------------------------------------------------------------------
-- Icons (drawn from frames, on an 16x16 grid)
-- ---------------------------------------------------------------------------
local function makeIcon(kind, color)
	local holder = frame({ Size = UDim2.fromOffset(16, 16) })
	local fills, strokes = {}, {}

	local function fill(x, y, w, h, r)
		local part = frame({
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = color,
			Parent = holder,
		}, { corner(r or 1) })
		table.insert(fills, part)
	end

	local function outline(x, y, w, h, r)
		local line = stroke(color, 1.4)
		frame({
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			Parent = holder,
		}, { corner(r), line })
		table.insert(strokes, line)
	end

	if kind == "aim" then
		outline(2, 2, 12, 12, 8)
		fill(7, 0, 2, 5)
		fill(7, 11, 2, 5)
		fill(0, 7, 5, 2)
		fill(11, 7, 5, 2)
	elseif kind == "box" then
		outline(2, 2, 12, 12, 3)
		fill(2, 6, 12, 1)
		fill(6, 9, 4, 2)
	elseif kind == "car" then
		outline(4, 3, 8, 4, 2)
		outline(1, 7, 14, 5, 2)
		fill(3, 12, 3, 3)
		fill(10, 12, 3, 3)
	elseif kind == "person" then
		outline(5, 1, 6, 6, 8)
		outline(2, 10, 12, 5, 4)
	elseif kind == "eye" then
		outline(1, 4, 14, 8, 8)
		fill(6, 6, 4, 4, 4)
	elseif kind == "move" then
		fill(4, 3, 11, 2)
		fill(1, 7, 11, 2)
		fill(4, 11, 11, 2)
	elseif kind == "camera" then
		outline(1, 4, 14, 10, 3)
		outline(6, 7, 4, 4, 4)
		fill(4, 1, 6, 2)
	else -- gem
		outline(3, 3, 10, 10, 2)
		fill(6, 6, 4, 4, 4)
	end

	return holder, function(newColor)
		for _, part in ipairs(fills) do
			part.BackgroundColor3 = newColor
		end
		for _, line in ipairs(strokes) do
			line.Color = newColor
		end
	end
end

-- ---------------------------------------------------------------------------
-- Controls shared by cards and toolbars
-- ---------------------------------------------------------------------------
local function makeChip(window, parent, options)
	local theme = window.Theme
	local outline = stroke(theme.border)
	local btn = button({
		Text = options.label,
		Size = UDim2.fromOffset(options.width or 84, options.height or 28),
		BackgroundColor3 = theme.control,
		TextColor3 = theme.muted,
		LayoutOrder = options.order or 0,
		Parent = parent,
	}, { corner(7), outline })

	local chip = { Instance = btn, value = options.default and true or false }

	local function render()
		local on = chip.value
		tween(btn, {
			BackgroundColor3 = on and theme.accent or theme.control,
			TextColor3 = on and theme.onAccent or theme.muted,
		})
		outline.Color = on and theme.accent or theme.border
	end

	function chip:Set(value)
		value = value and true or false
		if value ~= self.value then
			self.value = value
			render()
		end
	end

	btn.MouseButton1Click:Connect(function()
		chip:Set(not chip.value)
		if options.callback then
			options.callback(chip.value)
		end
	end)

	render()
	return chip
end

local function makeDropdown(window, parent, options)
	local theme = window.Theme
	local btn = button({
		Size = UDim2.fromOffset(options.width or 120, options.height or 28),
		BackgroundColor3 = theme.control,
		LayoutOrder = options.order or 0,
		Parent = parent,
	}, { corner(7), stroke(theme.border) })

	local valueLabel = label({
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -30, 1, 0),
		Font = FONT_MEDIUM,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = btn,
	})
	label({
		Position = UDim2.new(1, -22, 0, -1),
		Size = UDim2.new(0, 14, 1, 0),
		Text = "▾",
		TextColor3 = theme.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = btn,
	})

	local dropdown = { Instance = btn, value = options.default or options.options[1] }

	function dropdown:Set(value)
		self.value = value
		valueLabel.Text = (options.prefix or "") .. tostring(value)
	end

	btn.MouseButton1Click:Connect(function()
		window:_openMenu(btn, options.options, dropdown.value, function(choice)
			dropdown:Set(choice)
			if options.callback then
				options.callback(choice)
			end
		end)
	end)

	dropdown:Set(dropdown.value)
	return dropdown
end

-- ---------------------------------------------------------------------------
-- Card
-- ---------------------------------------------------------------------------
local Card = {}
Card.__index = Card

function Card:_row(height)
	self.count = self.count + 1
	return frame({
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = self.count,
		Parent = self.Instance,
	})
end

function Card:Toggle(options)
	local theme = self.window.Theme
	local row = self:_row(30)
	local hit = button({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = row,
	})
	local title = label({
		Size = UDim2.new(1, -46, 1, 0),
		Text = options.label,
		TextColor3 = theme.muted,
		Parent = row,
	})

	if options.key then
		label({
			Position = UDim2.new(1, -82, 0.5, -10),
			Size = UDim2.fromOffset(36, 20),
			Text = options.key,
			TextSize = 10,
			Font = FONT_BOLD,
			TextColor3 = theme.faint,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = row,
		})
		title.Size = UDim2.new(1, -86, 1, 0)
	end

	local track = frame({
		Position = UDim2.new(1, -38, 0.5, -10),
		Size = UDim2.fromOffset(38, 20),
		BackgroundColor3 = theme.control,
		Parent = row,
	}, { round() })
	local knob = frame({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = theme.muted,
		Parent = track,
	}, { round() })

	local toggle = { value = options.default and true or false }

	local function render()
		local on = toggle.value
		tween(track, { BackgroundColor3 = on and theme.accent or theme.control })
		tween(knob, {
			Position = UDim2.new(0, on and 21 or 3, 0.5, 0),
			BackgroundColor3 = on and theme.white or theme.muted,
		})
		tween(title, { TextColor3 = on and theme.text or theme.muted })
	end

	function toggle:Set(value)
		value = value and true or false
		if value ~= self.value then
			self.value = value
			render()
		end
	end

	hit.MouseButton1Click:Connect(function()
		toggle:Set(not toggle.value)
		if options.callback then
			options.callback(toggle.value)
		end
	end)

	render()
	return toggle
end

function Card:Slider(options)
	local window = self.window
	local theme = window.Theme
	local minValue, maxValue = options.min, options.max
	local step = options.step or 1
	local inline = self.column == nil

	local row = self:_row(inline and 30 or 46)
	label({
		Size = inline and UDim2.new(0, 120, 1, 0) or UDim2.new(1, -76, 0, 22),
		Text = options.label,
		Parent = row,
	})

	local box = frame({
		Position = inline and UDim2.new(1, -72, 0.5, -12) or UDim2.new(1, -72, 0, 0),
		Size = UDim2.fromOffset(72, 22),
		BackgroundColor3 = theme.control,
		Parent = row,
	}, { corner(6), stroke(theme.border) })
	local valueLabel = label({
		Size = UDim2.fromScale(1, 1),
		Font = FONT_MEDIUM,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = box,
	})

	local hit = button({
		Position = inline and UDim2.new(0, 128, 0, 5) or UDim2.new(0, 7, 0, 26),
		Size = inline and UDim2.new(1, -220, 0, 20) or UDim2.new(1, -14, 0, 20),
		BackgroundTransparency = 1,
		Parent = row,
	})
	local rail = frame({
		Position = UDim2.new(0, 0, 0.5, -2),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = theme.control,
		Parent = hit,
	}, { round() })
	local fill = frame({
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = theme.accent,
		Parent = rail,
	}, { round() })
	local knob = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = theme.white,
		ZIndex = 2,
		Parent = rail,
	}, { round() })

	local slider = { value = options.default or minValue }

	local function render()
		local span = maxValue - minValue
		local fraction = span > 0 and math.clamp((slider.value - minValue) / span, 0, 1) or 0
		fill.Size = UDim2.fromScale(fraction, 1)
		knob.Position = UDim2.fromScale(fraction, 0.5)
		valueLabel.Text = tostring(slider.value) .. (options.suffix or "")
	end

	function slider:Set(value)
		self.value = value
		render()
	end

	local function setFromPosition(position)
		local fraction = math.clamp((position.X - rail.AbsolutePosition.X) / math.max(rail.AbsoluteSize.X, 1), 0, 1)
		local raw = minValue + fraction * (maxValue - minValue)
		local value = math.clamp(math.floor(raw / step + 0.5) * step, minValue, maxValue)
		if value ~= slider.value then
			slider:Set(value)
			if options.callback then
				options.callback(value)
			end
		end
	end

	hit.InputBegan:Connect(function(input)
		if isPress(input) then
			window.drag = setFromPosition
			setFromPosition(input.Position)
		end
	end)

	render()
	return slider
end

-- A row of small on/off pills that share the card width.
function Card:Chips(items)
	local row = self:_row(28)
	listLayout(8, Enum.FillDirection.Horizontal).Parent = row
	local chips = {}
	for index, item in ipairs(items) do
		local chip = makeChip(self.window, row, {
			label = item.label,
			default = item.default,
			callback = item.callback,
			order = index,
		})
		chip.Instance.Size = UDim2.new(1 / #items, -math.ceil(8 * (#items - 1) / #items), 1, 0)
		chips[index] = chip
	end
	return chips
end

function Card:Dropdown(options)
	local row = self:_row(30)
	label({ Size = UDim2.new(1, -130, 1, 0), Text = options.label, Parent = row })
	local dropdown = makeDropdown(self.window, row, options)
	dropdown.Instance.Position = UDim2.new(1, -(options.width or 120), 0, 1)
	return dropdown
end

function Card:Button(options)
	local theme = self.window.Theme
	local row = self:_row(30)
	local btn = button({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = theme.control,
		Text = options.label,
		Parent = row,
	}, { corner(7), stroke(theme.border) })
	btn.MouseButton1Click:Connect(function()
		if options.callback then
			options.callback()
		end
	end)
	return btn
end

function Card:Text(text)
	self.count = self.count + 1
	return label({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = text,
		TextSize = 11,
		TextColor3 = self.window.Theme.muted,
		TextWrapped = true,
		LineHeight = 1.25,
		LayoutOrder = self.count,
		Parent = self.Instance,
	})
end

-- Re-parents a full-width card, so one set of controls can be shared by tabs.
function Card:MoveTo(tab)
	self.Instance.LayoutOrder = 0 -- always first on the destination page
	self.Instance.Parent = tab.Instance
end

-- ---------------------------------------------------------------------------
-- Toolbar
-- ---------------------------------------------------------------------------
local Toolbar = {}
Toolbar.__index = Toolbar

function Toolbar:Search(options)
	local theme = self.window.Theme
	self.count = self.count + 1
	local holder = frame({
		Size = UDim2.new(0, 80, 1, 0),
		BackgroundColor3 = theme.card,
		LayoutOrder = self.count,
		Parent = self.Instance,
	}, {
		corner(7),
		stroke(theme.border),
		new("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
	})
	local box = new("TextBox", {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -20, 1, 0),
		BackgroundTransparency = 1,
		ClearTextOnFocus = false,
		Text = "",
		PlaceholderText = options.placeholder or "Search...",
		PlaceholderColor3 = theme.faint,
		TextColor3 = theme.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = FONT,
		TextSize = 12,
		ClipsDescendants = true,
		Parent = holder,
	})
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if options.callback then
			options.callback(box.Text)
		end
	end)
	return {
		Set = function(_, text)
			if box.Text ~= text then
				box.Text = text
			end
		end,
	}
end

function Toolbar:Chip(options)
	self.count = self.count + 1
	options.order = self.count
	options.height = 32
	return makeChip(self.window, self.Instance, options)
end

function Toolbar:Dropdown(options)
	self.count = self.count + 1
	options.order = self.count
	options.height = 32
	return makeDropdown(self.window, self.Instance, options)
end

-- ---------------------------------------------------------------------------
-- List: a scrolling card of rows with fixed-width value columns
-- ---------------------------------------------------------------------------
local List = {}
List.__index = List

-- options: color, title, onAction
function List:Row(options)
	local theme = self.window.Theme
	local row = frame({
		Name = "Row",
		Size = UDim2.new(1, -8, 0, 40),
		BackgroundColor3 = theme.control,
		BackgroundTransparency = 1,
		Parent = self.Scroll,
	}, { corner(8) })
	row.MouseEnter:Connect(function()
		row.BackgroundTransparency = 0
	end)
	row.MouseLeave:Connect(function()
		row.BackgroundTransparency = 1
	end)

	local dot = frame({
		Position = UDim2.new(0, 10, 0.5, -4),
		Size = UDim2.fromOffset(8, 8),
		BackgroundColor3 = options.color or theme.accent,
		Parent = row,
	}, { round() })

	local actionOutline = stroke(theme.border)
	local action = button({
		Position = UDim2.new(1, -74, 0.5, -13),
		Size = UDim2.fromOffset(68, 26),
		BackgroundColor3 = theme.control,
		Text = self.action,
		TextSize = 11,
		Parent = row,
	}, { corner(7), actionOutline })
	action.MouseButton1Click:Connect(function()
		if options.onAction then
			options.onAction()
		end
	end)

	local cells = {}
	local right = 84
	for index = #self.columns, 1, -1 do
		local column = self.columns[index]
		cells[column.name] = label({
			Position = UDim2.new(1, -(right + column.width), 0, 0),
			Size = UDim2.new(0, column.width, 1, 0),
			Text = "-",
			TextSize = 11,
			Font = FONT_MEDIUM,
			TextColor3 = theme.muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = row,
		})
		right = right + column.width + 8
	end

	local title = label({
		Position = UDim2.fromOffset(28, 0),
		Size = UDim2.new(1, -(28 + right), 1, 0),
		Text = options.title or "",
		Font = FONT_MEDIUM,
		TextSize = 13,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row,
	})

	local listAction, listActive = self.action, self.activeAction
	return {
		Instance = row,
		Dot = dot,
		Title = title,
		Cells = cells,
		SetActive = function(_, active)
			action.Text = active and listActive or listAction
			action.BackgroundColor3 = active and theme.accent or theme.control
			action.TextColor3 = active and theme.onAccent or theme.text
			actionOutline.Color = active and theme.accent or theme.border
		end,
	}
end

function List:SetEmpty(empty)
	self.Empty.Visible = empty
end

-- ---------------------------------------------------------------------------
-- Tab
-- ---------------------------------------------------------------------------
local Tab = {}
Tab.__index = Tab

-- options: title, icon, column (1 or 2; nil spans the page)
function Tab:Card(options)
	options = options or {}
	local theme = self.window.Theme
	local parent = self.Instance
	self.count = self.count + 1

	if options.column then
		if not self.columns then
			local holder = frame({
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = self.count,
				Parent = self.Instance,
			})
			self.columns = {}
			for i = 1, 2 do
				self.columns[i] = frame({
					Position = UDim2.new((i - 1) * 0.5, (i - 1) * 5, 0, 0),
					Size = UDim2.new(0.5, -5, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					Parent = holder,
				}, { listLayout(10) })
			end
		end
		parent = self.columns[options.column]
	end

	local body = frame({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = theme.card,
		LayoutOrder = self.count,
		Parent = parent,
	}, { corner(10), stroke(theme.border), padding(12, 14, 12, 14), listLayout(8) })

	local card = setmetatable({
		window = self.window,
		Instance = body,
		column = options.column,
		count = 0,
	}, Card)

	if options.title then
		local header = card:_row(22)
		local offset = 0
		if options.icon then
			local icon = makeIcon(options.icon, theme.accent)
			icon.Position = UDim2.fromOffset(0, 3)
			icon.Parent = header
			offset = 24
		end
		label({
			Position = UDim2.fromOffset(offset, 0),
			Size = UDim2.new(1, -offset, 1, 0),
			Text = options.title,
			Font = FONT_BOLD,
			TextSize = 13,
			Parent = header,
		})
	end

	return card
end

function Tab:Toolbar()
	self.count = self.count + 1
	local holder = frame({
		Size = UDim2.new(1, 0, 0, 32),
		LayoutOrder = self.count,
		Parent = self.Instance,
	}, { listLayout(8, Enum.FillDirection.Horizontal) })
	return setmetatable({ window = self.window, Instance = holder, count = 0 }, Toolbar)
end

-- options: columns = { { name, width } }, action, activeAction, emptyText
-- The list takes the remaining height, so create the tab with scroll = false.
function Tab:List(options)
	local theme = self.window.Theme
	self.count = self.count + 1
	local body = frame({
		Size = UDim2.new(1, 0, 0, 120),
		BackgroundColor3 = theme.card,
		LayoutOrder = self.count,
		Parent = self.Instance,
	}, {
		corner(10),
		stroke(theme.border),
		new("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
	})
	local scroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.new(1, -10, 1, -12),
		BackgroundTransparency = 1,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.accent,
		ScrollBarImageTransparency = 0.4,
		Parent = body,
	}, { listLayout(2) })
	local empty = label({
		Size = UDim2.fromScale(1, 1),
		Text = options.emptyText or "Nothing here yet",
		TextColor3 = theme.faint,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = body,
	})
	return setmetatable({
		window = self.window,
		Scroll = scroll,
		Empty = empty,
		columns = options.columns or {},
		action = options.action or "Select",
		activeAction = options.activeAction or "Selected",
	}, List)
end

function Tab:SetBadge(value)
	local text = tostring(value)
	if self.badge.Text ~= text then
		self.badge.Text = text
	end
end

-- ---------------------------------------------------------------------------
-- Window
-- ---------------------------------------------------------------------------
local Window = {}
Window.__index = Window

--[[ options: name, title, subtitle, size (Vector2), position (UDim2),
	toggleKey, onClose, accent ]]
function Library.Window(options)
	local theme = {}
	for key, value in pairs(Library.Theme) do
		theme[key] = value
	end
	theme.accent = options.accent or theme.accent

	local size = options.size or Vector2.new(760, 520)
	local player = Players.LocalPlayer
	local self = setmetatable({
		Theme = theme,
		size = size,
		connections = {},
		tabs = {},
		groups = {},
		navCount = 0,
		minimized = false,
	}, Window)

	local gui = new("ScreenGui", {
		Name = options.name or "uilib",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 10,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	self.Gui = gui

	local main = frame({
		Name = "Window",
		Position = options.position or UDim2.fromOffset(40, 60),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = theme.background,
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = gui,
	}, { corner(12), stroke(theme.border, 1.2) })
	self.Main = main

	-- Shrink to fit small screens.
	local scale = new("UIScale", { Parent = main })
	self.scale = scale
	local camera = workspace.CurrentCamera
	if camera then
		local viewport = camera.ViewportSize
		if viewport.X > 100 and viewport.Y > 100 then
			scale.Scale = math.min(1, (viewport.X - 40) / size.X, (viewport.Y - 80) / size.Y)
		end
	end

	-- Sidebar ------------------------------------------------------------
	local sidebar = frame({
		Size = UDim2.new(0, SIDEBAR_WIDTH, 1, 0),
		BackgroundColor3 = theme.sidebar,
		Parent = main,
	}, { corner(12) })
	frame({ -- squares off the inner edge
		Position = UDim2.new(1, -12, 0, 0),
		Size = UDim2.new(0, 12, 1, 0),
		BackgroundColor3 = theme.sidebar,
		Parent = sidebar,
	})
	frame({
		Position = UDim2.new(1, -1, 0, 0),
		Size = UDim2.new(0, 1, 1, 0),
		BackgroundColor3 = theme.border,
		Parent = sidebar,
	})

	local brand = frame({ Size = UDim2.new(1, 0, 0, TOPBAR_HEIGHT), Active = true, Parent = sidebar })
	local mark = makeIcon("gem", theme.accent)
	mark.Position = UDim2.fromOffset(18, 20)
	mark.Parent = brand
	label({
		Position = UDim2.fromOffset(44, 12),
		Size = UDim2.new(1, -50, 0, 18),
		Text = options.title or "Window",
		Font = FONT_BOLD,
		TextSize = 14,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = brand,
	})
	label({
		Position = UDim2.fromOffset(44, 30),
		Size = UDim2.new(1, -50, 0, 14),
		Text = options.subtitle or "",
		TextSize = 11,
		TextColor3 = theme.muted,
		Parent = brand,
	})

	local nav = new("ScrollingFrame", {
		Position = UDim2.fromOffset(10, TOPBAR_HEIGHT),
		Size = UDim2.new(1, -20, 1, -(TOPBAR_HEIGHT + 58)),
		BackgroundTransparency = 1,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 0,
		Parent = sidebar,
	}, { listLayout(2) })
	self.nav = nav

	local profile = frame({
		Position = UDim2.new(0, 0, 1, -56),
		Size = UDim2.new(1, -1, 0, 56),
		Parent = sidebar,
	})
	frame({ Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = theme.border, Parent = profile })
	new("ImageLabel", {
		Position = UDim2.fromOffset(14, 13),
		Size = UDim2.fromOffset(30, 30),
		BackgroundColor3 = theme.control,
		Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=48&h=48", player.UserId),
		Parent = profile,
	}, { round() })
	label({
		Position = UDim2.fromOffset(52, 13),
		Size = UDim2.new(1, -58, 0, 16),
		Text = player.DisplayName,
		Font = FONT_MEDIUM,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = profile,
	})
	label({
		Position = UDim2.fromOffset(52, 29),
		Size = UDim2.new(1, -58, 0, 14),
		Text = "@" .. player.Name,
		TextSize = 10,
		TextColor3 = theme.muted,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = profile,
	})

	-- Top bar ------------------------------------------------------------
	local topbar = frame({
		Position = UDim2.fromOffset(SIDEBAR_WIDTH, 0),
		Size = UDim2.new(1, -SIDEBAR_WIDTH, 0, TOPBAR_HEIGHT),
		Active = true,
		Parent = main,
	})
	frame({
		Position = UDim2.new(0, 0, 1, -1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = theme.border,
		Parent = topbar,
	})
	self.crumb = label({
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(1, -200, 0, 20),
		Font = FONT_BOLD,
		TextSize = 14,
		RichText = true,
		Parent = topbar,
	})
	self.status = label({
		Position = UDim2.fromOffset(16, 31),
		Size = UDim2.new(1, -200, 0, 14),
		TextSize = 11,
		TextColor3 = theme.muted,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = topbar,
	})

	local function windowButton(offset, text, hoverColor)
		local btn = button({
			Position = UDim2.new(1, offset, 0, 14),
			Size = UDim2.fromOffset(28, 28),
			BackgroundColor3 = theme.control,
			BackgroundTransparency = 1,
			TextColor3 = theme.muted,
			Text = text,
			TextSize = 14,
			Parent = topbar,
		}, { corner(7) })
		btn.MouseEnter:Connect(function()
			btn.BackgroundTransparency = 0
			btn.TextColor3 = hoverColor
		end)
		btn.MouseLeave:Connect(function()
			btn.BackgroundTransparency = 1
			btn.TextColor3 = theme.muted
		end)
		return btn
	end
	local minimize = windowButton(-72, "–", theme.text)
	local close = windowButton(-40, "✕", theme.danger)

	local body = frame({
		Position = UDim2.fromOffset(SIDEBAR_WIDTH, TOPBAR_HEIGHT),
		Size = UDim2.new(1, -SIDEBAR_WIDTH, 1, -TOPBAR_HEIGHT),
		Parent = main,
	})
	self.body = body
	self.topbar = topbar

	minimize.MouseButton1Click:Connect(function()
		self:_closeMenu()
		self.minimized = not self.minimized
		local open = not self.minimized
		main.Size = UDim2.fromOffset(size.X, open and size.Y or TOPBAR_HEIGHT)
		body.Visible = open
		nav.Visible = open
		profile.Visible = open
		minimize.Text = open and "–" or "+"
	end)
	close.MouseButton1Click:Connect(function()
		if options.onClose then
			options.onClose()
		else
			self:Destroy()
		end
	end)

	-- Input: window drag, slider drag and the hide key -------------------
	local function beginWindowDrag(input)
		if not isPress(input) then
			return
		end
		self:_closeMenu()
		local origin, start = input.Position, main.Position
		self.drag = function(position)
			local delta = position - origin
			main.Position = UDim2.new(start.X.Scale, start.X.Offset + delta.X, start.Y.Scale, start.Y.Offset + delta.Y)
		end
	end
	brand.InputBegan:Connect(beginWindowDrag)
	topbar.InputBegan:Connect(beginWindowDrag)

	self:_connect(UserInputService.InputChanged, function(input)
		local kind = input.UserInputType
		if self.drag and (kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch) then
			self.drag(input.Position)
		end
	end)
	self:_connect(UserInputService.InputEnded, function(input)
		if isPress(input) then
			self.drag = nil
		end
	end)
	if options.toggleKey then
		self:_connect(UserInputService.InputBegan, function(input, gameProcessed)
			if input.KeyCode == options.toggleKey and not gameProcessed then
				self:SetVisible(not main.Visible)
			end
		end)
	end

	return self
end

function Window:_connect(signal, fn)
	table.insert(self.connections, signal:Connect(fn))
end

function Window:_closeMenu()
	if self.menu then
		self.menu:Destroy()
		self.menu = nil
	end
end

function Window:_openMenu(anchor, choices, current, onPick)
	self:_closeMenu()
	local theme = self.Theme
	local scale = self.scale.Scale
	local offset = (anchor.AbsolutePosition - self.Main.AbsolutePosition) / scale

	-- A full-window catcher closes the menu when clicking elsewhere.
	local catcher = button({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 20,
		Parent = self.Main,
	})
	catcher.MouseButton1Click:Connect(function()
		self:_closeMenu()
	end)

	local menu = frame({
		Position = UDim2.fromOffset(offset.X, offset.Y + anchor.AbsoluteSize.Y / scale + 4),
		Size = UDim2.fromOffset(anchor.AbsoluteSize.X / scale, #choices * 28 + 8),
		BackgroundColor3 = theme.control,
		Parent = catcher,
	}, { corner(8), stroke(theme.border), padding(4, 4, 4, 4), listLayout(0) })

	for index, choice in ipairs(choices) do
		local item = button({
			Size = UDim2.new(1, 0, 0, 28),
			BackgroundColor3 = theme.hover,
			BackgroundTransparency = 1,
			Text = tostring(choice),
			TextColor3 = choice == current and theme.accent or theme.text,
			LayoutOrder = index,
			Parent = menu,
		}, { corner(6) })
		item.MouseEnter:Connect(function()
			item.BackgroundTransparency = 0
		end)
		item.MouseLeave:Connect(function()
			item.BackgroundTransparency = 1
		end)
		item.MouseButton1Click:Connect(function()
			self:_closeMenu()
			onPick(choice)
		end)
	end

	self.menu = catcher
end

-- options: name, group, icon, scroll (default true), onSelect
function Window:Tab(options)
	local theme = self.Theme
	local group = options.group or "General"

	if not self.groups[group] then
		self.groups[group] = true
		self.navCount = self.navCount + 1
		local heading = label({
			Size = UDim2.new(1, 0, 0, 28),
			Text = string.upper(group),
			Font = FONT_BOLD,
			TextSize = 9,
			TextColor3 = theme.faint,
			LayoutOrder = self.navCount,
			Parent = self.nav,
		})
		padding(8, 0, 0, 8).Parent = heading
	end

	self.navCount = self.navCount + 1
	local item = button({
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = theme.control,
		BackgroundTransparency = 1,
		LayoutOrder = self.navCount,
		Parent = self.nav,
	}, { corner(8) })
	local icon, setIconColor = makeIcon(options.icon, theme.muted)
	icon.Position = UDim2.fromOffset(10, 9)
	icon.Parent = item
	local title = label({
		Position = UDim2.fromOffset(36, 0),
		Size = UDim2.new(1, -72, 1, 0),
		Text = options.name,
		Font = FONT_MEDIUM,
		TextColor3 = theme.muted,
		Parent = item,
	})
	local badge = label({
		Position = UDim2.new(1, -40, 0, 0),
		Size = UDim2.new(0, 30, 1, 0),
		Text = "",
		TextSize = 10,
		TextColor3 = theme.faint,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = item,
	})

	local scrolls = options.scroll ~= false
	local page = new(scrolls and "ScrollingFrame" or "Frame", {
		Name = options.name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = self.body,
	}, { padding(14, 14, 14, 14), listLayout(10) })
	if scrolls then
		page.CanvasSize = UDim2.new()
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.ScrollingDirection = Enum.ScrollingDirection.Y
		page.ScrollBarThickness = 3
		page.ScrollBarImageColor3 = theme.accent
	end

	local tab = setmetatable({
		window = self,
		name = options.name,
		group = group,
		Instance = page,
		badge = badge,
		onSelect = options.onSelect,
		count = 0,
	}, Tab)

	function tab._style(active)
		tween(item, { BackgroundTransparency = active and 0 or 1 })
		tween(title, { TextColor3 = active and theme.text or theme.muted })
		setIconColor(active and theme.accent or theme.muted)
		page.Visible = active
	end

	item.MouseButton1Click:Connect(function()
		self:SelectTab(tab)
	end)

	table.insert(self.tabs, tab)
	if not self.selected then
		self:SelectTab(tab, true)
	end
	return tab
end

function Window:SelectTab(tab, silent)
	self:_closeMenu()
	if self.selected == tab then
		return
	end
	if self.selected then
		self.selected._style(false)
	end
	self.selected = tab
	tab._style(true)
	self.crumb.Text = string.format(
		'<font color="#%s">%s  /  </font>%s',
		self.Theme.muted:ToHex(), tab.group, tab.name
	)
	if tab.onSelect and not silent then
		tab.onSelect(tab)
	end
end

function Window:SetStatus(text)
	if self.status.Text ~= text then
		self.status.Text = text
	end
end

-- A small top-bar button, hidden until SetVisible(true).
function Window:Action(options)
	local theme = self.Theme
	local btn = button({
		Position = UDim2.new(1, -176, 0, 14),
		Size = UDim2.fromOffset(94, 28),
		BackgroundColor3 = theme.control,
		Text = options.label,
		TextColor3 = theme.accent,
		TextSize = 11,
		Visible = false,
		Parent = self.topbar,
	}, { corner(7), stroke(theme.border) })
	btn.MouseButton1Click:Connect(options.callback)
	return {
		SetVisible = function(_, visible)
			btn.Visible = visible
		end,
	}
end

function Window:SetVisible(visible)
	self:_closeMenu()
	self.drag = nil
	self.Main.Visible = visible
end

-- A screen-centred circle, e.g. for a field-of-view indicator.
function Window:Ring()
	local ring = frame({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Visible = false,
		Parent = self.Gui,
	}, { round(), stroke(self.Theme.accent, 1.2, 0.2) })
	return {
		Set = function(_, radius) -- nil hides
			ring.Visible = radius ~= nil
			if radius then
				ring.Size = UDim2.fromOffset(radius * 2, radius * 2)
			end
		end,
	}
end

-- An arrow that orbits the screen centre.
function Window:Pointer()
	local holder = frame({
		Name = "Pointer",
		Position = UDim2.fromScale(0.5, 0.5),
		Visible = false,
		Parent = self.Gui,
	})
	local arrow = label({
		Position = UDim2.new(0.5, -25, 0, -200),
		Size = UDim2.fromOffset(50, 50),
		Text = "▲",
		Font = Enum.Font.GothamBlack,
		TextSize = 34,
		TextStrokeTransparency = 0.25,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = holder,
	})
	return {
		Set = function(_, angle, color) -- nil angle hides
			holder.Visible = angle ~= nil
			if angle then
				holder.Rotation = angle
				arrow.TextColor3 = color
			end
		end,
	}
end

function Window:Destroy()
	self.drag = nil
	for _, connection in ipairs(self.connections) do
		connection:Disconnect()
	end
	table.clear(self.connections)
	self.Gui:Destroy()
end

return Library
