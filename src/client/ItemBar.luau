--!strict
-- The bag on the right edge: one button per helper you own, with its count or the time it still works.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Format = require(ReplicatedStorage.Shared.Format)
local Items = require(ReplicatedStorage.Shared.Items)

local Hud = require(script.Parent.Hud)
local Icons = require(script.Parent.Icons)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local actionRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Action") :: RemoteEvent

local SLOT, GAP = 58, 8
local SHORT_SCREEN = 500 -- phones held sideways

type Slot = { root: Frame, count: TextLabel, timer: TextLabel, owned: number }

local ItemBar = {}

local slots: { [string]: Slot } = {}
local bar = Ui.frame({
	Name = "ItemBar",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.62, 0),
	Size = UDim2.fromOffset(SLOT, #Items.List * (SLOT + GAP) - GAP),
	BackgroundTransparency = 1,
	Parent = Hud.gui,
}, {
	Ui.make("UIListLayout", {
		Padding = UDim.new(0, GAP),
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local function createSlot(item: Items.Item, order: number): Slot
	local root = Ui.frame({
		Name = "Slot_" .. item.id,
		LayoutOrder = order,
		Size = UDim2.fromOffset(SLOT, SLOT),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = bar,
	})
	local button = Ui.button({
		Name = "Use_" .. item.id,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Parent = root,
	}, Ui.Colors.Card, nil, function()
		actionRemote:FireServer("useItem", item.id)
	end)
	Icons.add(item.icon, button.face, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromScale(0.68, 0.68),
		ZIndex = 3,
	})
	local count = Ui.label({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -4, 1, -2),
		Size = UDim2.fromOffset(34, 20),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 4,
		Parent = button.face,
	}, 1.5)
	local timer = Ui.label({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(0, -8, 0.5, 0),
		Size = UDim2.fromOffset(60, 22),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = item.color:Lerp(Ui.Colors.White, 0.4),
		ZIndex = 4,
		Parent = root,
	}, 1.5)
	return { root = root, count = count, timer = timer, owned = 0 }
end

function ItemBar.update(state: any)
	for id, slot in slots do
		local owned = state.items[id] or 0
		if owned > slot.owned then
			Ui.pop(slot.root, 1.25)
		end
		slot.owned = owned
		slot.count.Text = if owned > 0 then `x{owned}` else ""
	end
end

function ItemBar.step(now: number)
	local camera = Workspace.CurrentCamera
	local isShort = camera ~= nil and camera.ViewportSize.Y < SHORT_SCREEN
	bar.Position = UDim2.new(1, -14, if isShort then 0.42 else 0.62, 0)
	Ui.scaleOf(bar).Scale = Hud.viewportScale()
	for id, slot in slots do
		local left = ((player:GetAttribute("Boost_" .. id) or 0) :: number) - now
		slot.timer.Text = if left > 0 then Format.duration(left) else ""
		slot.root.Visible = slot.owned > 0 or left > 0
	end
end

function ItemBar.start()
	for order, item in Items.List do
		slots[item.id] = createSlot(item, order)
	end
end

return ItemBar
