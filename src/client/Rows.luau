--!strict
-- The white cards with an icon, two lines of text and a button that most windows are made of.

local Icons = require(script.Parent.Icons)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

export type Row = { card: Frame, tile: Frame, title: TextLabel, detail: TextLabel, button: Ui.Button }

local Rows = {}

Rows.Height = 88
Rows.Gap = 12

-- Without an icon the tile stays empty, for a picture of your own.
function Rows.create(parent: Instance, order: number, icon: string?, tileColor: Color3, onClick: () -> ()): Row
	local card = Ui.frame({
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, Rows.Height),
		BackgroundColor3 = Ui.Colors.Card,
		Parent = parent,
	}, { Ui.corner(22), Ui.edge(0.3) })
	local tile = Ui.frame({
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(68, 68),
		BackgroundColor3 = tileColor:Lerp(Ui.Colors.White, 0.78),
		Parent = card,
	}, { Ui.corner(20) })
	if icon then
		Icons.add(icon, tile, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.72, 0.72),
			ZIndex = 2,
		})
	end
	local title = Ui.text({
		Position = UDim2.fromOffset(92, 10),
		Size = UDim2.new(1, -256, 0, 28),
		Parent = card,
	})
	local detail = Ui.text({
		Position = UDim2.fromOffset(92, 38),
		Size = UDim2.new(1, -256, 0, 20),
		TextColor3 = Ui.Colors.Muted,
		Parent = card,
	})
	local button = Ui.button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(140, 52),
		Parent = card,
	}, Ui.Colors.Green, "", onClick)
	return { card = card, tile = tile, title = title, detail = detail, button = button }
end

function Rows.setButton(button: Ui.Button, text: string, color: Color3)
	(button.label :: TextLabel).Text = text
	Ui.paint(button, color)
end

function Rows.addList(body: Instance, padding: number?)
	Ui.make("UIListLayout", {
		Padding = UDim.new(0, padding or Rows.Gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = body,
	})
end

function Rows.fit(window: Windows.Window, count: number)
	Windows.setContentHeight(window, count * (Rows.Height + Rows.Gap) - Rows.Gap)
end

return Rows
