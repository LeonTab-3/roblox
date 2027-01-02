--!strict
-- Small helpers so the interface code stays readable.
local TweenService = game:GetService("TweenService")
local Sounds = require(script.Parent.Sounds)

local Ui = {}

Ui.Dark = Color3.fromRGB(26, 28, 56)
Ui.Card = Color3.fromRGB(78, 86, 142)
Ui.Red = Color3.fromRGB(255, 66, 88)
Ui.Green = Color3.fromRGB(62, 214, 92)
Ui.Blue = Color3.fromRGB(52, 158, 255)
Ui.Gold = Color3.fromRGB(255, 196, 36)
Ui.Muted = Color3.fromRGB(196, 204, 240)
Ui.White = Color3.fromRGB(255, 255, 255)
-- the thick dark line that gives everything its cartoon edge
Ui.Ink = Color3.fromRGB(14, 12, 30)

local function corner(of: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = of
end

local function outline(of: GuiObject, color: Color3, transparency: number, thickness: number?)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color, stroke.Transparency, stroke.Thickness = color, transparency, thickness or 1.5
	stroke.Parent = of
end

-- A dark line around the letters themselves.
local function inked(of: GuiObject, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color, stroke.Thickness = Ui.Ink, thickness
	stroke.Parent = of
end

-- Light from above; the last stretch drops darker and reads as a thick lower lip.
local function shine(of: GuiObject)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.46, Color3.fromRGB(236, 236, 244)),
		ColorSequenceKeypoint.new(0.52, Color3.fromRGB(206, 206, 222)),
		ColorSequenceKeypoint.new(0.84, Color3.fromRGB(196, 196, 214)),
		ColorSequenceKeypoint.new(0.86, Color3.fromRGB(128, 128, 150)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(128, 128, 150)),
	})
	shade.Parent = of
end

function Ui.frame(parent: Instance, size: UDim2, position: UDim2, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Size, f.Position = size, position
	f.BackgroundColor3 = color or Ui.Dark
	f.BackgroundTransparency = transparency or 0.15
	f.BorderSizePixel = 0
	f.Parent = parent
	corner(f, 14)
	return f
end

-- The one panel style of the game: deep blue glass with a thick dark edge.
function Ui.panel(parent: Instance, size: UDim2, position: UDim2): Frame
	local f = Ui.frame(parent, size, position, Ui.Dark, 0.12)
	outline(f, Ui.Ink, 0, 3)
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
	l.Font = Enum.Font.FredokaOne
	l.Text = text
	l.TextSize = textSize
	l.TextWrapped = true
	l.TextColor3 = color or Ui.White
	l.Parent = parent
	inked(l, if textSize >= 24 then 3 elseif textSize >= 15 then 2 else 1.5)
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
	b.Font = Enum.Font.FredokaOne
	b.Text = text
	b.TextSize = 16
	b.TextWrapped = true
	b.TextColor3 = Ui.White
	b.AutoButtonColor = true
	b.Parent = parent
	corner(b, 14)
	outline(b, Ui.Ink, 0, 3) -- the first stroke is the rim; callers recolour it
	inked(b, 2)
	shine(b)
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
	-- painted in colour
	tags = 101216710261064,
	chest = 113774617859985,
	cash = 88265745292735,
	heart = 113428771119354,
	shield = 125962874001661,
	ammo = 140010988258569,
	turret = 115079181560093,
	mine = 90755990731794,
	wallet = 128612861410681,
	fit = 103757814798168,
	damage = 123642173393714,
	gun = 130038049422833,
	spray = 135527258923478,
	crown = 88565231334429,
	check = 73994925411679,
	skull = 130120773423312,
	medic = 121045683164227,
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
	frost = 102240739991602,
	heal = 121045683164227,
	strike = 71841864016633,
	tag = 111581733251663,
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
	glass.Color = ColorSequence.new(accent, accent:Lerp(Ui.Ink, 0.55))
	glass.Parent = f
	outline(f, Ui.Ink, 0, 3.5)
	local picture = Ui.icon(f, icon, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.5, 0.42))
	local text = Ui.label(f, caption, UDim2.fromScale(0.8, 0.18), UDim2.fromScale(0.1, 0.68), 12, Ui.White)
	text.TextScaled = true
		local squeeze = Instance.new("UIScale")
	squeeze.Parent = f
	return f, function(down: boolean)
		squeeze.Scale = if down then 0.9 else 1
		f.BackgroundTransparency = if down then 0 else 0.22
		picture.ImageColor3 = if down then Ui.Gold else Color3.new(1, 1, 1)
	end
end

-- A button that shows its price: a little picture before the number.
function Ui.price(b: TextButton, icon: string)
	Ui.icon(b, icon, UDim2.fromOffset(24, 24), UDim2.new(0, 18, 0.5, -2))
end

-- A slow breathing, to draw the eye to the one thing worth pressing.
function Ui.pulse(of: GuiObject)
	local scale = of:FindFirstChildOfClass("UIScale")
	if scale then
		TweenService:Create(scale, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.05 }):Play()
	end
end

-- A dark pill with an icon on the left, a rim in its accent colour and a centred caption.
function Ui.pill(parent: Instance, icon: string, text: string, size: UDim2, position: UDim2, accent: Color3, run: () -> ()): (TextButton, TextLabel)
	local b = Ui.button(parent, "", size, position, accent, run)
	local round = b:FindFirstChildOfClass("UICorner")
	if round then
		round.CornerRadius = UDim.new(0.5, 0)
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
	outline(window, Ui.Ink, 0, 4)
	local scale = Instance.new("UIScale")
	scale.Parent = window
	-- as large as the screen allows, measured when it opens (the size is not known at start)
	local function fit(): number
		local camera = workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.zero
		if view.X < 100 or view.Y < 100 then
			return 1
		end
		return math.min(1.35, (view.X - 20) / width, (view.Y - 20) / height)
	end
	scale.Scale = fit()
	local glass = Instance.new("UIGradient")
	glass.Rotation = 90
	glass.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 180))
	glass.Parent = window
	local head = Ui.frame(window, UDim2.new(1, -12, 0, 40), UDim2.fromOffset(6, 5), Color3.fromRGB(150, 76, 255), 0)
	shine(head)
	outline(head, Ui.Ink, 0, 3)
	Ui.label(head, title, UDim2.new(1, -60, 1, -4), UDim2.fromOffset(14, 0), 26)
	local close = Ui.button(window, "X", UDim2.fromOffset(34, 34), UDim2.new(1, -42, 0, 8), Ui.Red, function()
		window.Visible = false
	end)
	close.Modal = true -- frees the mouse in first person while the window is open
	local body = Instance.new("ScrollingFrame")
	body.Size = UDim2.new(1, -20, 1, -62)
	body.Position = UDim2.fromOffset(10, 54)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 6
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.Parent = window
	-- measure again on every opening and when the phone is turned
	window:GetPropertyChangedSignal("Visible"):Connect(function()
		if window.Visible then
			local full = fit()
			scale.Scale = full * 0.85
			TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = full }):Play()
		end
	end)
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if window.Visible then
				scale.Scale = fit()
			end
		end)
	end
	return window, body
end

function Ui.clear(body: Instance)
	for _, child in body:GetChildren() do
		child:Destroy()
	end
end

function Ui.row(body: Instance, index: number, title: string, text: string, buttonText: string?, color: Color3?, run: (() -> ())?): Frame
	local row = Ui.frame(body, UDim2.new(1, -8, 0, 54), UDim2.fromOffset(4, (index - 1) * 60 + 3), Ui.Card, 0)
	outline(row, Ui.Ink, 0, 3)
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
