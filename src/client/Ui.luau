--!strict
-- The interface kit: dark windows, clean cards with a fine light edge and clear colour accents.

local TweenService = game:GetService("TweenService")

local Sounds = require(script.Parent.Sounds)

local Ui = {}

local rgb = Color3.fromRGB

-- Light "frosted glass", in the manner of Windows 11: white surfaces, soft shadows, round shapes.
Ui.Colors = {
	Ink = rgb(22, 24, 36), -- shadows and outlines over the world
	Window = rgb(240, 242, 249),
	Card = rgb(255, 255, 255),
	CardShade = rgb(226, 229, 240), -- tracks, empty places, input fields
	Line = rgb(208, 212, 228),
	Text = rgb(28, 31, 46),
	Muted = rgb(103, 108, 134),
	Gold = rgb(232, 156, 0),
	Green = rgb(28, 176, 96),
	Red = rgb(232, 72, 86),
	Blue = rgb(0, 112, 224),
	Pink = rgb(232, 76, 156),
	Purple = rgb(122, 88, 236),
	Orange = rgb(244, 124, 32),
	Grey = rgb(150, 156, 180),
	White = Color3.new(1, 1, 1),
}

Ui.Font = Enum.Font.BuilderSansExtraBold
Ui.TextFont = Enum.Font.BuilderSansBold

export type Button = {
	root: TextButton,
	face: Frame,
	shadow: ImageLabel,
	label: TextLabel?,
	color: Color3,
}

local SHADOW_IMAGE = "rbxassetid://140245567958416"
local BLACK = Color3.new()

function Ui.make(className: string, properties: { [string]: any }, children: { Instance }?): any
	local instance = Instance.new(className :: any) :: any
	for key, value in properties do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	instance.Parent = properties.Parent
	return instance
end

local function merged(defaults: { [string]: any }, properties: { [string]: any }): { [string]: any }
	local result = table.clone(defaults)
	for key, value in properties do
		result[key] = value
	end
	return result
end

function Ui.corner(radius: number): UICorner
	return Ui.make("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Ui.outline(thickness: number, color: Color3?): UIStroke
	return Ui.make("UIStroke", {
		Thickness = thickness,
		Color = color or Ui.Colors.Ink,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- A fine line around cards and windows. Over colour it is a light rim.
function Ui.edge(transparency: number?, color: Color3?): UIStroke
	return Ui.make("UIStroke", {
		Thickness = 1.5,
		Color = color or Ui.Colors.Line,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- Lighter at the top, darker at the bottom: makes flat colours look soft and round.
function Ui.shine(strength: number?): UIGradient
	local amount = strength or 0.12
	return Ui.make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Ui.Colors.White, Ui.Colors.White:Lerp(BLACK, amount)),
	})
end

-- A soft shadow that reaches `spread` pixels past its parent. The parent must not clip.
function Ui.shadow(parent: Instance, spread: number?, transparency: number?): ImageLabel
	local size = spread or 16
	return Ui.make("ImageLabel", {
		Name = "Soft",
		BackgroundTransparency = 1,
		Image = SHADOW_IMAGE,
		ImageTransparency = transparency or 0.55,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(100, 100, 156, 156),
		SliceScale = size / 48,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, size * 0.3),
		Size = UDim2.new(1, size * 2, 1, size * 2),
		ZIndex = 0,
		Parent = parent,
	})
end

function Ui.frame(properties: { [string]: any }, children: { Instance }?): Frame
	return Ui.make("Frame", merged({ BorderSizePixel = 0 }, properties), children)
end

-- White text with a soft rim, for anything on colour or over the world.
function Ui.label(properties: { [string]: any }, strokeThickness: number?): TextLabel
	local label = Ui.make(
		"TextLabel",
		merged({
			BackgroundTransparency = 1,
			Font = Ui.Font,
			TextScaled = true,
			TextColor3 = Ui.Colors.White,
		}, properties)
	)
	Ui.make("UIStroke", {
		Thickness = strokeThickness or 1.2,
		Color = Ui.Colors.Ink,
		Transparency = 0.55,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = label,
	})
	return label
end

-- Dark text for light surfaces.
function Ui.text(properties: { [string]: any }): TextLabel
	return Ui.make(
		"TextLabel",
		merged({
			BackgroundTransparency = 1,
			Font = Ui.TextFont,
			TextScaled = true,
			TextColor3 = Ui.Colors.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, properties)
	)
end

function Ui.tween(
	instance: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?
): Tween
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out)
	local tween = TweenService:Create(instance, info, goal)
	tween:Play()
	return tween
end

function Ui.scaleOf(instance: GuiObject): UIScale
	return (instance:FindFirstChildOfClass("UIScale") or Ui.make("UIScale", { Parent = instance })) :: UIScale
end

-- A quick bounce to draw the eye to something that changed.
function Ui.pop(instance: GuiObject, from: number?)
	local scale = Ui.scaleOf(instance)
	scale.Scale = from or 1.18
	Ui.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

function Ui.paint(button: Button, color: Color3)
	button.color = color
	button.face.BackgroundColor3 = color
	button.shadow.ImageColor3 = color:Lerp(BLACK, 0.45)
	-- Dark text on white buttons, white text on coloured ones.
	local isLight = color.R + color.G + color.B > 2.5
	if button.label then
		button.label.TextColor3 = if isLight then Ui.Colors.Text else Ui.Colors.White
	end
end

-- A round "bubble": glossy top, coloured glow underneath, sinks a little when pressed.
function Ui.button(properties: { [string]: any }, color: Color3, text: string?, onClick: () -> ()): Button
	local root: TextButton = Ui.make(
		"TextButton",
		merged({ BackgroundTransparency = 1, AutoButtonColor = false, Text = "" }, properties)
	)
	local shadow = Ui.shadow(root, 10, 0.5)
	local face = Ui.frame({
		Name = "Face",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = root,
	}, { Ui.corner(18), Ui.shine(0.1), Ui.edge(0.45, Ui.Colors.White) })
	Ui.frame({
		Name = "Gloss",
		Position = UDim2.new(0.08, 0, 0, 3),
		Size = UDim2.fromScale(0.84, 0.36),
		BackgroundColor3 = Ui.Colors.White,
		BackgroundTransparency = 0.8,
		ZIndex = 2,
		Parent = face,
	}, { Ui.corner(12) })
	local button: Button = { root = root, face = face, shadow = shadow, label = nil, color = color }
	if text then
		button.label = Ui.make("TextLabel", {
			BackgroundTransparency = 1,
			Font = Ui.Font,
			TextScaled = true,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -20, 0.5, 0),
			ZIndex = 3,
			Text = text,
			Parent = face,
		})
	end
	Ui.paint(button, color)

	local scale = Ui.scaleOf(root)
	local function rest()
		Ui.tween(face, 0.18, { Position = UDim2.new() }, Enum.EasingStyle.Back)
		Ui.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	root.MouseEnter:Connect(function()
		Ui.tween(scale, 0.15, { Scale = 1.05 }, Enum.EasingStyle.Back)
	end)
	root.MouseLeave:Connect(rest)
	root.MouseButton1Down:Connect(function()
		Ui.tween(face, 0.06, { Position = UDim2.fromOffset(0, 2) })
		Ui.tween(scale, 0.06, { Scale = 0.95 })
	end)
	root.MouseButton1Up:Connect(rest)
	root.Activated:Connect(function()
		Sounds.play("click")
		onClick()
	end)
	return button
end

return Ui
