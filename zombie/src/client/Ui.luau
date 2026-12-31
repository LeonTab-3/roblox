--!strict
-- Small helpers so the interface code stays readable.
local Sounds = require(script.Parent.Sounds)

local Ui = {}

Ui.Dark = Color3.fromRGB(16, 18, 24)
Ui.Card = Color3.fromRGB(34, 38, 48)
Ui.Red = Color3.fromRGB(226, 58, 56)
Ui.Green = Color3.fromRGB(80, 190, 110)
Ui.Gold = Color3.fromRGB(255, 196, 70)
Ui.White = Color3.fromRGB(240, 242, 248)

local function corner(of: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = of
end

function Ui.frame(parent: Instance, size: UDim2, position: UDim2, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Size, f.Position = size, position
	f.BackgroundColor3 = color or Ui.Dark
	f.BackgroundTransparency = transparency or 0.15
	f.BorderSizePixel = 0
	f.Parent = parent
	corner(f, 10)
	return f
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
	corner(b, 8)
	b.Activated:Connect(function()
		Sounds.play("click")
		run()
	end)
	return b
end

-- A centred window with a title, a close button and a scrolling body.
function Ui.window(parent: Instance, title: string, width: number, height: number): (Frame, ScrollingFrame)
	local window = Ui.frame(parent, UDim2.fromOffset(width, height), UDim2.fromScale(0.5, 0.5), Ui.Dark, 0.06)
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Visible = false
	window.ZIndex = 5
	local scale = Instance.new("UIScale")
	scale.Parent = window
	local camera = workspace.CurrentCamera
	if camera then
		local view = camera.ViewportSize
		if view.X > 0 then
			scale.Scale = math.min(1, (view.X - 20) / width, (view.Y - 20) / height)
		end
	end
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
