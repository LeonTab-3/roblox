--!strict
-- Small helpers so the interface code stays readable.
local TweenService = game:GetService("TweenService")
local Sounds = require(script.Parent.Sounds)

local Ui = {}

Ui.Dark = Color3.fromRGB(18, 21, 30)
Ui.Card = Color3.fromRGB(40, 46, 62)
Ui.Red = Color3.fromRGB(235, 68, 70)
Ui.Green = Color3.fromRGB(66, 190, 118)
Ui.Blue = Color3.fromRGB(78, 156, 255)
Ui.Gold = Color3.fromRGB(255, 200, 72)
Ui.Muted = Color3.fromRGB(168, 178, 202)
Ui.White = Color3.fromRGB(242, 244, 250)

local function corner(of: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = of
end

local function outline(of: GuiObject, color: Color3, transparency: number)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color, stroke.Transparency, stroke.Thickness = color, transparency, 1.5
	stroke.Parent = of
end

function Ui.frame(parent: Instance, size: UDim2, position: UDim2, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Size, f.Position = size, position
	f.BackgroundColor3 = color or Ui.Dark
	f.BackgroundTransparency = transparency or 0.15
	f.BorderSizePixel = 0
	f.Parent = parent
	corner(f, 12)
	return f
end

-- The one panel style of the game: dark glass with a thin light edge.
function Ui.panel(parent: Instance, size: UDim2, position: UDim2): Frame
	local f = Ui.frame(parent, size, position, Ui.Dark, 0.2)
	outline(f, Ui.White, 0.82)
	return f
end

-- A bar that fills from the left; returns the fill.
function Ui.bar(parent: Instance, size: UDim2, position: UDim2, color: Color3): Frame
	local back = Ui.frame(parent, size, position, Color3.fromRGB(8, 10, 16), 0.3)
	return Ui.frame(back, UDim2.fromScale(1, 1), UDim2.new(), color, 0)
end

function Ui.label(parent: Instance, text: string, size: UDim2, position: UDim2, textSize: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.Size, l.Position = size, position
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBlack
	l.Text = text
	l.TextSize = textSize
	l.TextWrapped = true
	l.TextColor3 = color or Ui.White
	l.TextStrokeTransparency = 0.55
	l.Parent = parent
	return l
end

-- Calls `run` on a click or a tap. Roblox's own click events only answer the first finger,
-- so on touch screens every finger is followed by hand: a button works while you walk.
function Ui.tap(b: GuiButton, run: () -> ())
	b.Activated:Connect(function(input: InputObject?)
		if not input or input.UserInputType ~= Enum.UserInputType.Touch then
			run()
		end
	end)
	b.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local from = input.Position
		local connection: RBXScriptConnection
		connection = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				connection:Disconnect()
				-- a finger that wandered was scrolling or looking around, not tapping
				if (input.Position - from).Magnitude < 24 then
					run()
				end
			elseif input.UserInputState == Enum.UserInputState.Cancel then
				connection:Disconnect()
			end
		end)
	end)
end

function Ui.button(parent: Instance, text: string, size: UDim2, position: UDim2, color: Color3, run: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size, b.Position = size, position
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold
	b.Text = text
	b.TextSize = 15
	b.TextWrapped = true
	b.TextColor3 = Ui.White
	b.AutoButtonColor = true
	b.Parent = parent
	corner(b, 10)
	outline(b, Ui.White, 0.7)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(214, 214, 224)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 166)),
	})
	shade.Parent = b
	local give = Instance.new("UIScale")
	give.Parent = b
	local function to(scale: number)
		TweenService:Create(give, TweenInfo.new(0.1), { Scale = scale }):Play()
	end
	b.MouseEnter:Connect(function()
		to(1.05)
	end)
	b.MouseLeave:Connect(function()
		to(1)
	end)
	Ui.tap(b, function()
		give.Scale = 0.92
		to(1)
		Sounds.play("click")
		run()
	end)
	return b
end

Ui.Icons = {
	fire = 103552903055125,
	aim = 87293598813061,
	reload = 111162228878885,
	swap = 94545844159033,
	light = 116016775976577,
	shop = 103426860940942,
	ready = 72177431356938,
	gift = 101381709995745,
	pass = 119405908575230,
	friends = 86210318992447,
	frost = 89949782805645,
	heal = 119374489910477,
	strike = 115105950119357,
	tag = 90837523940003,
}

function Ui.icon(parent: Instance, name: string, size: UDim2, position: UDim2): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = "Icon"
	image.BackgroundTransparency = 1
	image.Image = "rbxassetid://" .. (Ui.Icons :: { [string]: number })[name]
	image.ScaleType = Enum.ScaleType.Fit
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Size, image.Position = size, position
	image.Parent = parent
	return image
end

-- A round glass touch control with an icon and a small caption. It takes no input by
-- itself; `press` gives it the squeeze when a finger is on it.
function Ui.control(parent: Instance, icon: string, caption: string, accent: Color3): (Frame, (boolean) -> ())
	local f = Instance.new("Frame")
	f.Name = icon
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BackgroundTransparency = 0.22
	f.BorderSizePixel = 0
	f.Active = false
	f.Parent = parent
	corner(f, 999)
	local glass = Instance.new("UIGradient")
	glass.Rotation = 90
	glass.Color = ColorSequence.new(accent:Lerp(Ui.Dark, 0.45), Ui.Dark)
	glass.Parent = f
	outline(f, accent:Lerp(Color3.new(1, 1, 1), 0.45), 0.35)
	local picture = Ui.icon(f, icon, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.5, 0.42))
	local text = Ui.label(f, caption, UDim2.fromScale(0.8, 0.18), UDim2.fromScale(0.1, 0.68), 12, Ui.White)
	text.TextScaled = true
	text.TextStrokeTransparency = 0.8
	local squeeze = Instance.new("UIScale")
	squeeze.Parent = f
	return f, function(down: boolean)
		squeeze.Scale = if down then 0.9 else 1
		f.BackgroundTransparency = if down then 0 else 0.22
		picture.ImageColor3 = if down then Ui.Gold else Color3.new(1, 1, 1)
	end
end

-- A dark pill with an icon on the left, a rim in its accent colour and a centred caption.
function Ui.pill(parent: Instance, icon: string, text: string, size: UDim2, position: UDim2, accent: Color3, run: () -> ()): (TextButton, TextLabel)
	local b = Ui.button(parent, "", size, position, accent:Lerp(Ui.Dark, 0.62), run)
	local round = b:FindFirstChildOfClass("UICorner")
	if round then
		round.CornerRadius = UDim.new(0.5, 0)
	end
	local rim = b:FindFirstChildOfClass("UIStroke")
	if rim then
		rim.Color, rim.Thickness, rim.Transparency = accent, 1.5, 0.15
	end
	Ui.icon(b, icon, UDim2.fromScale(0.2, 0.56), UDim2.fromScale(0.17, 0.5))
	local caption = Ui.label(b, text, UDim2.fromScale(0.64, 0.5), UDim2.fromScale(0.29, 0.25), 14)
	caption.TextScaled = true
	return b, caption
end

-- A centred window with a title, a close button and a scrolling body.
function Ui.window(parent: Instance, title: string, width: number, height: number): (Frame, ScrollingFrame)
	local window = Ui.frame(parent, UDim2.fromOffset(width, height), UDim2.fromScale(0.5, 0.5), Ui.Dark, 0.06)
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Visible = false
	window.ZIndex = 5
	outline(window, Ui.White, 0.75)
	local scale = Instance.new("UIScale")
	scale.Parent = window
	local camera = workspace.CurrentCamera
	if camera then
		local view = camera.ViewportSize
		if view.X > 0 then
			scale.Scale = math.min(1.35, (view.X - 20) / width, (view.Y - 20) / height)
		end
	end
	local glass = Instance.new("UIGradient")
	glass.Rotation = 90
	glass.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 170))
	glass.Parent = window
	Ui.frame(window, UDim2.new(1, -24, 0, 2), UDim2.fromOffset(12, 45), Ui.Red, 0)
	local full = scale.Scale
	window:GetPropertyChangedSignal("Visible"):Connect(function()
		full = math.max(full, 0.1)
		if window.Visible then
			scale.Scale = full * 0.85
			TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = full }):Play()
		end
	end)
	Ui.label(window, title, UDim2.new(1, -60, 0, 40), UDim2.fromOffset(12, 4), 22, Ui.Gold)
	local close = Ui.button(window, "X", UDim2.fromOffset(34, 34), UDim2.new(1, -42, 0, 8), Ui.Red, function()
		window.Visible = false
	end)
	close.Modal = true -- frees the mouse in first person while the window is open
	local body = Instance.new("ScrollingFrame")
	body.Size = UDim2.new(1, -20, 1, -58)
	body.Position = UDim2.fromOffset(10, 50)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 6
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.Parent = window
	return window, body
end

function Ui.clear(body: Instance)
	for _, child in body:GetChildren() do
		child:Destroy()
	end
end

function Ui.row(body: Instance, index: number, title: string, text: string, buttonText: string?, color: Color3?, run: (() -> ())?): Frame
	local row = Ui.frame(body, UDim2.new(1, -8, 0, 54), UDim2.fromOffset(0, (index - 1) * 60), Ui.Card, 0)
	local name = Ui.label(row, title, UDim2.new(1, -150, 0, 26), UDim2.fromOffset(10, 3), 16)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local sub = Ui.label(row, text, UDim2.new(1, -150, 0, 22), UDim2.fromOffset(10, 28), 13, Color3.fromRGB(170, 178, 196))
	sub.TextXAlignment = Enum.TextXAlignment.Left
	if buttonText and run then
		Ui.button(row, buttonText, UDim2.fromOffset(122, 40), UDim2.new(1, -130, 0, 7), color or Ui.Green, run)
	end
	return row
end

return Ui
