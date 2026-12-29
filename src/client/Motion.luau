--!strict
-- Moves many small models with a single engine call per frame, which matters on phones.

local Workspace = game:GetService("Workspace")

export type Rig = { parts: { BasePart }, offsets: { CFrame } }

local Motion = {}

local parts: { BasePart } = {}
local targets: { CFrame } = {}

-- Remembers where each part sits relative to the model. Parts named in `except` stay put.
function Motion.rig(model: Model, except: string?): Rig
	local pivot = model:GetPivot()
	local rig: Rig = { parts = {}, offsets = {} }
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") and child.Name ~= except then
			local part = child :: BasePart
			table.insert(rig.parts, part)
			local offset: CFrame = pivot:ToObjectSpace(part.CFrame)
			table.insert(rig.offsets, offset)
		end
	end
	return rig
end

function Motion.place(rig: Rig, target: CFrame)
	for index, part in rig.parts do
		table.insert(parts, part)
		table.insert(targets, target * rig.offsets[index])
	end
end

-- Call once per frame, after everything was placed.
function Motion.flush()
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, targets, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(targets)
	end
end

return Motion
