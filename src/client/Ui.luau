--!strict
-- The interface kit: dark windows, clean cards with a fine light edge and clear colour accents.

local TweenService = game:GetService("TweenService")

local Sounds = require(script.Parent.Sounds)

local Ui = {}

local rgb = Color3.fromRGB

Ui.Colors = {
	Ink = rgb(20, 18, 34), -- outlines and shadows
	Window = rgb(37, 34, 58),
	Card = rgb(56, 52, 84),
	CardShade = rgb(29, 26, 46), -- tracks, empty places, input fields
	Text = rgb(246, 244, 255),
	Muted = rgb(180, 174, 212),
	Gold = rgb(255, 190, 48),
	Green = rgb(70, 196, 92),
	Red = rgb(240, 76, 84),
	Blue = rgb(62, 146, 255),
	Pink = rgb(242, 92, 166),
	Purple = rgb(142, 98, 255),
	Orange = rgb(255, 140, 50),
	Grey = rgb(98, 93, 126),
	White = Color3.new(1, 1, 1),
}

export type Button = {
	root: TextButton,
	face: Frame,
	shadow: Frame,
	label: TextLabel?,
	color: Color3,
}

local FACE_DROP = 4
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

-- A fine light line around cards and windows, so they stand out from the dark ground.
function Ui.edge(transparency: number?): UIStroke
	return Ui.make("UIStroke", {
		Thickness = 1.5,
		Color = Ui.Colors.White,
		Transparency = transparency or 0.86,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- Lighter at the top, darker at the bottom: makes flat colours look soft and round.
function Ui.shine(strength: number?): UIGradient
	local amount = strength or 0.16
	return Ui.make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Ui.Colors.White, Ui.Colors.White:Lerp(BLACK, amount)),
	})
end

function Ui.frame(properties: { [string]: any }, children: { Instance }?): Frame
	return Ui.make("Frame", merged({ BorderSizePixel = 0 }, properties), children)
end

-- White text with a dark outline, for anything on colour or over the world.
function Ui.label(properties: { [string]: any }, strokeThickness: number?): TextLabel
	local label = Ui.make(
		"TextLabel",
		merged({
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextColor3 = Ui.Colors.White,
		}, properties)
	)
	Ui.make("UIStroke", {
		Thickness = strokeThickness or 1.5,
		Color = Ui.Colors.Ink,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = label,
	})
	return label
end

-- Text without outline, for cards.
function Ui.text(properties: { [string]: any }): TextLabel
	return Ui.make(
		"TextLabel",
		merged({
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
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
	button.shadow.BackgroundColor3 = color:Lerp(BLACK, 0.32)
end

-- A button with a thick lower edge. Pressing pushes the face down onto it.
function Ui.button(properties: { [string]: any }, color: Color3, text: string?, onClick: () -> ()): Button
	local root: TextButton = Ui.make(
		"TextButton",
		merged({ BackgroundTransparency = 1, AutoButtonColor = false, Text = "" }, properties)
	)
	local shadow = Ui.frame({
		Name = "Shadow",
		Size = UDim2.fromScale(1, 1),
		Parent = root,
	}, { Ui.corner(13), Ui.outline(2) })
	local face = Ui.frame({
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -FACE_DROP),
		ZIndex = 2,
		Parent = root,
	}, { Ui.corner(13), Ui.shine(0.14), Ui.edge(0.72) })
	local button: Button = { root = root, face = face, shadow = shadow, label = nil, color = color }
	if text then
		button.label = Ui.label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.new(1, -20, 0.54, 0),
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
		Ui.tween(scale, 0.15, { Scale = 1.06 }, Enum.EasingStyle.Back)
	end)
	root.MouseLeave:Connect(rest)
	root.MouseButton1Down:Connect(function()
		Ui.tween(face, 0.06, { Position = UDim2.fromOffset(0, FACE_DROP - 1) })
		Ui.tween(scale, 0.06, { Scale = 0.96 })
	end)
	root.MouseButton1Up:Connect(rest)
	root.Activated:Connect(function()
		Sounds.play("click")
		onClick()
	end)
	return button
end

return Ui
