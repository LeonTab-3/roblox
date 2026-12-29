--!strict
-- Rainbow dragons slowly run through all colors.

local Rainbow = {}

local MUTATION = "rainbow"
local STEP_SECONDS = 0.1 -- ten color changes per second look smooth and stay cheap
local CYCLE_SECONDS = 4
local SATURATION = 0.65

local skins: { [Model]: { BasePart } } = {}
local nextStep = 0

-- The parts that share the color of the body; belly, eyes and horns keep theirs.
local function skinOf(model: Model): { BasePart }
	local body = model:FindFirstChild("Body") :: BasePart?
	local skin: { BasePart } = {}
	for _, child in if body then model:GetDescendants() else {} do
		if child:IsA("BasePart") and (child :: BasePart).Color == (body :: BasePart).Color then
			table.insert(skin, child :: BasePart)
		end
	end
	return skin
end

function Rainbow.add(model: Model)
	if model:GetAttribute("Mutation") == MUTATION then
		skins[model] = skinOf(model)
	end
end

function Rainbow.remove(model: Model)
	skins[model] = nil
end

function Rainbow.step(now: number)
	if now < nextStep then
		return
	end
	nextStep = now + STEP_SECONDS
	local color = Color3.fromHSV(now / CYCLE_SECONDS % 1, SATURATION, 1)
	for _, skin in skins do
		for _, part in skin do
			part.Color = color
		end
	end
end

return Rainbow
