--!strict
-- Smooth meshes of our own (built by art/meshes/make.py), loaded once and copied where needed.
-- They arrive a moment after the map; if one cannot be loaded, the block version is built instead.
local InsertService = game:GetService("InsertService")

local Props = {}

local ASSETS: { [string]: number } = {
	lantern = 131403308713720,
	car = 120020937551269,
	barrel = 100020625130833,
	deadtree = 103083877198695,
	sandbags = 122831709753743,
	rock = 140214340131221,
	grave = 80220376718963,
}

export type Style = { [string]: { color: Color3, material: Enum.Material } }

local templates: { [string]: any } = {}

local function template(name: string): Instance?
	while templates[name] == true do
		task.wait(0.1) -- someone else is loading it
	end
	if templates[name] == nil then
		templates[name] = true
		local ok, model = pcall(function()
			return InsertService:LoadAsset(ASSETS[name])
		end)
		templates[name] = if ok then model else false
		if not ok then
			warn("mesh " .. name .. " not loaded: " .. tostring(model))
		end
	end
	return templates[name] or nil
end

-- `mirror` also puts an upside down copy under the see-through floor.
function Props.place(name: string, at: CFrame, style: Style, parent: Instance, mirror: boolean, fallback: (() -> ())?)
	task.spawn(function()
		local model = template(name)
		if not parent.Parent then
			return
		end
		if not model then
			if fallback then
				fallback()
			end
			return
		end
		for _, found in model:GetDescendants() do
			if not found:IsA("MeshPart") then
				continue
			end
			local look = style[found.Name]
			local piece = found:Clone()
			piece.Anchored = true
			piece.CanCollide, piece.CanQuery, piece.CanTouch = false, false, false
			if look then
				piece.Color, piece.Material = look.color, look.material
			end
			piece.CFrame = at * found.CFrame
			piece.Parent = parent
			if mirror then
				local x, y, z = at.Position.X, at.Position.Y, at.Position.Z
				local _, yaw, _ = at:ToOrientation()
				local copy = piece:Clone()
				copy.Name = "Reflection"
				copy.CastShadow = false
				copy.CFrame = CFrame.new(x, -y - 0.05, z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.pi, 0, 0) * found.CFrame
				copy.Parent = parent
			end
		end
	end)
end

return Props
