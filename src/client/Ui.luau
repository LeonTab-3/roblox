--!strict
-- Small helpers for building interface pieces in one consistent style.

local TweenService = game:GetService("TweenService")

local Ui = {}

Ui.Colors = {
	Ink = Color3.fromRGB(28, 18, 36),
	Panel = Color3.fromRGB(58, 38, 72),
	Card = Color3.fromRGB(82, 56, 98),
	Gold = Color3.fromRGB(255, 200, 60),
	Green = Color3.fromRGB(84, 204, 96),
	Red = Color3.fromRGB(240, 78, 78),
	Blue = Color3.fromRGB(80, 160, 255),
	Pink = Color3.fromRGB(255, 104, 176),
	Grey = Color3.fromRGB(122, 110, 132),
	White = Color3.new(1, 1, 1),
}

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

function Ui.label(properties: { [string]: any }): TextLabel
	local defaults: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = Ui.Colors.White,
	}
	for key, value in properties do
		defaults[key] = value
	end
	local label = Ui.make("TextLabel", defaults)
	Ui.make("UIStroke", { Thickness = 2, Color = Ui.Colors.Ink, Parent = label })
	return label
end

function Ui.button(properties: { [string]: any }, onClick: () -> ()): TextButton
	local defaults: { [string]: any } = {
		AutoButtonColor = true,
		BackgroundColor3 = Ui.Colors.Green,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = Ui.Colors.White,
	}
	for key, value in properties do
		defaults[key] = value
	end
	local button = Ui.make("TextButton", defaults, { Ui.corner(12), Ui.outline(3) })
	Ui.make("UIPadding", {
		PaddingTop = UDim.new(0.14, 0),
		PaddingBottom = UDim.new(0.14, 0),
		PaddingLeft = UDim.new(0.06, 0),
		PaddingRight = UDim.new(0.06, 0),
		Parent = button,
	})
	Ui.make("UIStroke", {
		Thickness = 1.5,
		Color = Ui.Colors.Ink,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Parent = button,
	})
	button.Activated:Connect(onClick)
	return button
end

function Ui.tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?): Tween
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = TweenService:Create(instance, info, goal)
	tween:Play()
	return tween
end

-- A quick bounce to draw the eye to something that changed.
function Ui.pop(instance: GuiObject)
	local scale = instance:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Ui.make("UIScale", { Parent = instance }) :: UIScale
	end
	(scale :: UIScale).Scale = 1.15
	Ui.tween(scale :: UIScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
end

return Ui
