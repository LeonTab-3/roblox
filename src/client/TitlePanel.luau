--!strict
-- The Titles window. The server sends the list, so staff titles only ever reach the owner.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Titles = require(ReplicatedStorage.Shared.Titles)

local Rows = require(script.Parent.Rows)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

local actionRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Action") :: RemoteEvent

local TitlePanel = {}

function TitlePanel.build()
	local window = Windows.create("Titles", "TITLES", "title", Ui.Colors.Pink)
	Rows.addList(window.body)
	local rows: { [string]: Rows.Row } = {}
	local worn = ""
	window.update = function(state)
		worn = state.title
		for order, entry in state.titles do
			local row = rows[entry.id]
			if not row then
				local id = entry.id
				row = Rows.create(window.body, order, "crown", entry.color, function()
					actionRemote:FireServer("title", if worn == id then "" else id)
				end)
				row.card.Name = "Title_" .. id
				rows[id] = row
			end
			row.title.Text = entry.name
			row.title.TextColor3 = (entry.color :: Color3):Lerp(Ui.Colors.Ink, 0.35)
			row.detail.Text = if entry.unlocked then Titles.describe(entry.bonus) else `{entry.goal}  ({Titles.describe(entry.bonus)})`
			Rows.setButton(
				row.button,
				if worn == entry.id then "TAKE OFF" elseif entry.unlocked then "WEAR" else "LOCKED",
				if worn == entry.id then Ui.Colors.Gold elseif entry.unlocked then Ui.Colors.Blue else Ui.Colors.Grey
			)
		end
		Rows.fit(window, #state.titles)
	end
end

return TitlePanel
