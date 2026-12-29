--!strict
-- The frame every pop-up window shares: header, close button, scrolling body, open and close.

local Hud = require(script.Parent.Hud)
local Icons = require(script.Parent.Icons)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

export type Window = { frame: TextButton, body: ScrollingFrame, update: ((any) -> ())? }

local WIDTH, HEIGHT = 580, 500
local HEADER = 66
local PADDING_TOP, PADDING_BOTTOM = 6, 10

local Windows = {}

local windows: { [string]: Window } = {}
local latest: any = nil

-- Behind an open window; tapping it closes the window.
local shade: TextButton = Ui.make("TextButton", {
	Name = "Shade",
	Position = UDim2.fromOffset(0, -100),
	Size = UDim2.new(1, 0, 1, 200),
	BackgroundColor3 = Ui.Colors.Ink,
	BackgroundTransparency = 0.55,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	Visible = false,
	ZIndex = 9,
	Parent = Hud.gui,
})

local function fitScale(): number
	local size = Hud.gui.AbsoluteSize
	if size.X == 0 then
		return Hud.viewportScale()
	end
	return math.min(1.4, size.X * 0.94 / WIDTH, size.Y * 0.92 / HEIGHT)
end

function Windows.close()
	for _, window in windows do
		if window.frame.Visible then
			window.frame.Visible = false
			Sounds.play("close")
		end
	end
	shade.Visible = false
end

function Windows.toggle(name: string)
	local window = windows[name]
	if not window then
		return -- the shop only exists once something is for sale
	end
	local wasOpen = window.frame.Visible
	Windows.close()
	if wasOpen then
		return
	end
	if window.update and latest then
		window.update(latest)
	end
	window.frame.Visible = true
	shade.Visible = true
	Sounds.play("open")
	local scale = Ui.scaleOf(window.frame)
	scale.Scale = fitScale() * 0.7
	Ui.tween(scale, 0.3, { Scale = fitScale() }, Enum.EasingStyle.Back)
end

function Windows.create(name: string, title: string, icon: string, color: Color3): Window
	-- A button, so taps between the rows do not reach the shade behind it.
	local frame: TextButton = Ui.make("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		BackgroundColor3 = Ui.Colors.Cream,
		Visible = false,
		ZIndex = 10,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = "",
		Parent = Hud.gui,
	}, { Ui.corner(26), Ui.outline(5) })
	local header = Ui.frame({
		Size = UDim2.new(1, 0, 0, HEADER),
		BackgroundColor3 = color,
		Parent = frame,
	}, { Ui.corner(26) })
	-- Squares off the lower corners of the header and adds a soft highlight on top.
	Ui.frame({
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromScale(1, 0.5),
		BackgroundColor3 = color,
		Parent = header,
	})
	Ui.frame({
		Position = UDim2.fromOffset(16, 6),
		Size = UDim2.new(1, -32, 0, 14),
		BackgroundColor3 = Ui.Colors.White,
		BackgroundTransparency = 0.7,
		Parent = header,
	}, { Ui.corner(7) })
	Ui.frame({
		Position = UDim2.new(0, 0, 1, -5),
		Size = UDim2.new(1, 0, 0, 5),
		BackgroundColor3 = Ui.Colors.Ink,
		Parent = header,
	})
	Icons.add(icon, header, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 42, 0.5, -8),
		Size = UDim2.fromOffset(92, 92),
		Rotation = -8,
		ZIndex = 3,
	})
	Ui.label({
		Position = UDim2.fromOffset(94, 11),
		Size = UDim2.new(1, -180, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title,
		Parent = header,
	}, 3.5)
	Ui.button({
		Name = "Close",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -38, 0.5, -1),
		Size = UDim2.fromOffset(48, 50),
		Parent = header,
	}, Ui.Colors.Red, "X", Windows.close)
	local body: ScrollingFrame = Ui.make("ScrollingFrame", {
		Name = "Body",
		Position = UDim2.fromOffset(14, HEADER + 8),
		Size = UDim2.new(1, -24, 1, -HEADER - 18),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 10,
		ScrollBarImageColor3 = color,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(),
		Parent = frame,
	})
	Ui.make("UIPadding", {
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 18),
		PaddingTop = UDim.new(0, PADDING_TOP),
		PaddingBottom = UDim.new(0, PADDING_BOTTOM),
		Parent = body,
	})
	local window: Window = { frame = frame, body = body, update = nil }
	windows[name] = window
	return window
end

-- Set by hand, because automatic canvas sizes are off when the window is scaled.
function Windows.setContentHeight(window: Window, height: number)
	window.body.CanvasSize = UDim2.fromOffset(0, height + PADDING_TOP + PADDING_BOTTOM)
end

function Windows.update(state: any)
	latest = state
	for _, window in windows do
		if window.frame.Visible and window.update then
			window.update(state)
		end
	end
end

function Windows.isOpen(): boolean
	return shade.Visible
end

shade.Activated:Connect(Windows.close)

return Windows
