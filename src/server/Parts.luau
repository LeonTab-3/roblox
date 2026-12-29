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

local PANEL = Color3.fromRGB(32, 29, 50)
local OUTLINE = Color3.fromRGB(14, 12, 26)
local PIXELS_PER_STUD = 24

local function signLine(parent: Instance, text: string, color: Color3, top: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Position = UDim2.fromScale(0.05, top)
	label.Size = UDim2.fromScale(0.9, height)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansExtraBold
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = OUTLINE
	stroke.Parent = label
	return label
end

-- A dark panel with a frame in the accent colour, matching the windows of the interface.
function Parts.panel(part: BasePart, face: Enum.NormalId, accent: Color3): Frame
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.LightInfluence = 0
	gui.Parent = part
	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.Position = UDim2.fromOffset(8, 8)
	frame.Size = UDim2.new(1, -16, 1, -16)
	frame.BackgroundColor3 = PANEL
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 22)
	corner.Parent = frame
	local edge = Instance.new("UIStroke")
	edge.Thickness = 6
	edge.Color = accent
	edge.Parent = frame
	return frame
end

-- The first result is the title. `subtitle` goes on a smaller second line.
function Parts.sign(part: BasePart, face: Enum.NormalId, text: string, color: Color3, subtitle: string?): TextLabel
	local frame = Parts.panel(part, face, color)
	if not subtitle then
		return signLine(frame, text, color, 0.1, 0.8)
	end
	signLine(frame, subtitle, Color3.fromRGB(196, 190, 228), 0.62, 0.28)
	return signLine(frame, text, color, 0.08, 0.52)
end

return Parts
