--!strict
-- The one place that turns a short description into an anchored map part.

export type Options = {
	name: string?,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	collide: boolean?,
	class: string?,
	round: boolean?, -- stretched into an ellipsoid
	disc: boolean?, -- an upright cylinder; size is (diameter, height, diameter)
}

local SHADOW_MIN_LENGTH = 4
local SHADOW_MIN_THICKNESS = 1

local Parts = {}

-- Shadows of small or flat parts are hardly seen but cost as much as big ones.
local function castsShadow(size: Vector3): boolean
	local longest = math.max(size.X, size.Y, size.Z)
	local thinnest = math.min(size.X, size.Y, size.Z)
	return longest >= SHADOW_MIN_LENGTH and thinnest >= SHADOW_MIN_THICKNESS
end

function Parts.part(parent: Instance, options: Options): BasePart
	local part = Instance.new((options.class or "Part") :: any) :: BasePart
	part.Name = options.name or "Part"
	part.Size = options.size
	part.CFrame = options.cframe
	part.Color = options.color
	part.Material = options.material or Enum.Material.SmoothPlastic
	part.Transparency = options.transparency or 0
	part.Anchored = true
	part.CanCollide = options.collide ~= false
	part.CanTouch = false
	part.CastShadow = castsShadow(options.size)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if options.round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	elseif options.disc then
		-- Cylinders lie along X, so they are tipped over to stand up.
		(part :: Part).Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(options.size.Y, options.size.X, options.size.Z)
		part.CFrame = options.cframe * CFrame.Angles(0, 0, math.pi / 2)
	end
	part.Parent = parent
	return part
end

function Parts.sign(part: BasePart, face: Enum.NormalId, text: string, color: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 5
	stroke.Color = Color3.fromRGB(60, 34, 24)
	stroke.Parent = label
	return label
end

return Parts
