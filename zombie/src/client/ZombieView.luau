--!strict
-- Draws the horde the server describes: bodies, walking, mutations, dying.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Rig = require(ReplicatedStorage.Shared.Rig)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Sounds = require(script.Parent.Sounds)

local ZombieView = {}

type Shown = {
	rig: Rig.Zombie,
	x: number,
	z: number,
	tx: number,
	tz: number,
	heading: number,
	aim: number,
	clock: number,
	attacking: boolean,
	seen: number,
	dying: number,
	mirror: Model?,
	mirrorParts: { BasePart }?,
	parts: { BasePart }?,
}

local shown: { [number]: Shown } = {}
local folder: Folder
local mirrorFolder: Folder
local mirrors = 0
local mirrorLimit = 14
local growlIn = 2
local weakDevice = false
local frame = 0
local random = Random.new()
local now = 0

-- A zombie below the floor: the same pose flipped, seen through the wet ground.
local function addMirror(entry: Shown)
	if mirrors >= mirrorLimit then
		return
	end
	mirrors += 1
	local model = Instance.new("Model")
	local originals, copies = {}, {}
	for _, p in entry.rig.model:GetChildren() do
		if p:IsA("BasePart") then
			local copy = p:Clone()
			copy.CanQuery, copy.CastShadow = false, false
			copy.Parent = model
			table.insert(originals, p)
			table.insert(copies, copy)
		end
	end
	model.Parent = mirrorFolder
	entry.mirror, entry.parts, entry.mirrorParts = model, originals, copies
end

local function reflect(entry: Shown)
	local originals, copies = entry.parts, entry.mirrorParts
	if not originals or not copies then
		return
	end
	for i, p in originals do
		local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = p.CFrame:GetComponents()
		copies[i].CFrame = CFrame.new(x, -y - 0.05, z, r00, -r01, r02, -r10, r11, -r12, r20, -r21, r22)
	end
end

local function create(data): Shown
	local rig = Rig.zombie(data.kind, data.id, not weakDevice)
	rig.model:SetAttribute("ZombieId", data.id)
	local mutation = Config.Mutations[data.mutation]
	if mutation then
		local glow = Instance.new("Highlight")
		glow.FillColor, glow.OutlineColor = mutation.color, mutation.color
		glow.FillTransparency, glow.OutlineTransparency = 0.75, 0.15
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		-- Roblox shows only a few highlights at once, so tint the eyes too.
		if data.id % 3 == 0 or data.mutation == 4 then
			glow.Parent = rig.model
		end
		for _, p in rig.model:GetChildren() do
			if p:IsA("BasePart") and p.Name == "Eye" then
				p.Color = mutation.color
				p.Size *= 1.7
			end
		end
	end
	rig.model.Parent = folder
	local entry: Shown = { rig = rig, x = data.x, z = data.z, tx = data.x, tz = data.z, heading = data.heading, aim = data.heading, clock = random:NextNumber(0, 6), attacking = false, seen = now, dying = 0 }
	Rig.pose(rig, CFrame.new(data.x, 0, data.z) * CFrame.Angles(0, data.heading, 0), 0, "walk")
	addMirror(entry)
	return entry
end

local function destroy(id: number)
	local entry = shown[id]
	if entry then
		entry.rig.model:Destroy()
		if entry.mirror then
			entry.mirror:Destroy()
			mirrors -= 1
		end
		shown[id] = nil
	end
end

function ZombieView.snapshot(data: buffer)
	for _, z in Rules.unpack(data) do
		local entry: Shown? = shown[z.id]
		if entry and entry.rig.kind ~= z.kind then
			destroy(z.id)
			entry = nil
		end
		if not entry then
			entry = create(z)
			shown[z.id] = entry
		end
		local live = entry :: Shown
		if live.dying == 0 then
			live.tx, live.tz, live.aim = z.x, z.z, z.heading
			live.attacking = z.attacking
			live.seen = now
		end
	end
end

function ZombieView.kill(id: number)
	local entry = shown[id]
	if entry and entry.dying == 0 then
		entry.dying = 0.001
		local at = Vector3.new(entry.x, 3, entry.z)
		Sounds.at("death", at)
		Sounds.at("thud", at)
		for _, p in entry.rig.model:GetChildren() do
			if p:IsA("BasePart") then
				p.CanQuery = false
			end
		end
	end
end

function ZombieView.clear()
	for id in table.clone(shown) do
		destroy(id)
	end
end

local numbers = 0

-- The damage of a hit floats up from the zombie.
function ZombieView.damage(id: number, amount: number)
	local entry = shown[id]
	if not entry or numbers >= 8 then
		return
	end
	numbers += 1
	local holder = Instance.new("Part")
	holder.Name = "Damage"
	holder.Size = Vector3.one * 0.2
	holder.Transparency, holder.Anchored = 1, true
	holder.CanCollide, holder.CanQuery, holder.CanTouch = false, false, false
	holder.Position = Vector3.new(entry.x + random:NextNumber(-1, 1), 5.5 * entry.rig.scale, entry.z)
	holder.Parent = workspace
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(80, 30)
	board.AlwaysOnTop = true
	board.Parent = holder
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 20
	label.TextColor3 = Color3.fromRGB(255, 90, 80)
	label.TextStrokeTransparency = 0.2
	label.Text = "-" .. math.floor(amount)
	label.Parent = board
	task.spawn(function()
		for _ = 1, 8 do
			task.wait(0.05)
			holder.Position += Vector3.new(0, 0.35, 0)
		end
		holder:Destroy()
		numbers -= 1
	end)
end

-- Which zombie a ray hits first, and whether it was the head.
function ZombieView.hit(origin: Vector3, direction: Vector3, range: number): (number?, boolean, Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local map = workspace:FindFirstChild("Map")
	params.FilterDescendantsInstances = if map then { folder, map } else { folder }
	local result = workspace:Raycast(origin, direction * range, params)
	if not result then
		return nil, false, origin + direction * range
	end
	local model = result.Instance.Parent
	local id = model and model:GetAttribute("ZombieId") :: number?
	return id, result.Instance.Name == "Head", result.Position
end

function ZombieView.start(weak: boolean)
	weakDevice = weak
	mirrorLimit = if weak then 0 else 14
	folder = Instance.new("Folder")
	folder.Name = "Zombies"
	folder.Parent = workspace
	mirrorFolder = Instance.new("Folder")
	mirrorFolder.Name = "Reflections"
	mirrorFolder.Parent = workspace
	RunService.RenderStepped:Connect(function(dt)
		now += dt
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local parts: { BasePart }, targets: { CFrame } = {}, {}
		frame += 1
		for id, entry in shown do
			if entry.dying > 0 then
				-- fall backwards, then sink into the ground
				entry.dying += dt
				local fall = math.min(1, entry.dying / 0.45) ^ 2
				local sink = math.max(0, entry.dying - 1.4)
				local root = CFrame.new(entry.x, -sink * 1.5, entry.z) * CFrame.Angles(0, entry.heading, 0) * CFrame.Angles(math.rad(86) * fall, 0, 0)
				Rig.pose(entry.rig, root, entry.clock, "walk")
				reflect(entry)
				if entry.dying > 2.4 then
					destroy(id)
				end
				continue
			end
			if now - entry.seen > 1.5 then
				destroy(id)
				continue
			end
			local k = math.min(1, dt * 12)
			local dx, dz = entry.tx - entry.x, entry.tz - entry.z
			entry.x, entry.z = entry.x + dx * k, entry.z + dz * k
			local turn = (entry.aim - entry.heading + math.pi) % (2 * math.pi) - math.pi
			entry.heading += turn * k
			entry.clock += dt * (0.3 + math.min(2, math.sqrt(dx * dx + dz * dz) * 2))
			-- On weak devices far zombies only move every third frame.
			if weakDevice and (entry.x - eye.X) ^ 2 + (entry.z - eye.Z) ^ 2 > 60 ^ 2 and (frame + id) % 3 ~= 0 then
				continue
			end
			Rig.pose(entry.rig, CFrame.new(entry.x, 0, entry.z) * CFrame.Angles(0, entry.heading, 0), if entry.attacking then now else entry.clock, if entry.attacking then "attack" else "walk", parts, targets)
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, targets, Enum.BulkMoveMode.FireCFrameChanged)
			for _, entry in shown do
				if entry.dying == 0 then
					reflect(entry)
				end
			end
		end
		-- One zombie at a time groans, from where it stands.
		growlIn -= dt
		if growlIn <= 0 and camera then
			growlIn = random:NextNumber(2.2, 4.5)
			local close: { Shown } = {}
			for _, entry in shown do
				if entry.dying == 0 and (entry.x - eye.X) ^ 2 + (entry.z - eye.Z) ^ 2 < 75 ^ 2 then
					table.insert(close, entry)
				end
			end
			if #close > 0 then
				local who = close[math.floor(random:NextNumber(0, #close)) + 1] or close[1]
				Sounds.at("groan", Vector3.new(who.x, 4, who.z))
			end
		end
	end)
end

return ZombieView
