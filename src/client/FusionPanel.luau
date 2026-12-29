--!strict
-- The Fusion window: every group of equal dragons and what it can become.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Profile = require(ReplicatedStorage.Shared.Profile)

local Icons = require(script.Parent.Icons)
local Rows = require(script.Parent.Rows)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

local actionRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Action") :: RemoteEvent

local HINT_HEIGHT = 28
local LADDER_HEIGHT = 58
local LADDER_GAP = 10

local CONTENT_TOP = LADDER_HEIGHT + Rows.Gap + HINT_HEIGHT

local FusionPanel = {}

local function income(species: string, mutation: string?): string
	return Format.cash(Profile.petIncome({ id = 0, species = species, mutation = mutation })) .. "/s"
end

local function createRow(body: Instance, order: number, fusion: Profile.Fusion): Rows.Row
	local species = Config.SpeciesById[fusion.species]
	local result = Config.MutationById[fusion.result]
	local color = (result.color or Ui.Colors.White):Lerp(Ui.Colors.White, 0.45)
	local row = Rows.create(body, order, nil, color, function()
		actionRemote:FireServer("fuse", { species = fusion.species, mutation = fusion.mutation })
	end)
	row.card.Name = "Fusion"
	Icons.dragon(species, fusion.result, row.tile, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	row.title.Text = `{result.name} {species.name}`
	row.detail.Text = `{income(fusion.species, fusion.mutation)} each, becomes {income(fusion.species, fusion.result)}`
	return row
end

-- Changes whenever the rows have to be built again.
local function describe(fusions: { Profile.Fusion }): string
	local keys = {}
	for _, fusion in fusions do
		table.insert(keys, `{fusion.species}/{fusion.result}`)
	end
	return table.concat(keys, " ")
end

-- Shows what the steps are and how much each one earns.
local function buildLadder(body: Instance)
	local ladder = Ui.frame({
		LayoutOrder = -1,
		Size = UDim2.new(1, 0, 0, LADDER_HEIGHT),
		BackgroundTransparency = 1,
		Parent = body,
	})
	local count = #Config.Mutations
	for step = 1, count do
		local mutation = Config.Mutations[count + 1 - step]
		local pill = Ui.frame({
			Position = UDim2.new((step - 1) / count, 0, 0, 0),
			Size = UDim2.new(1 / count, if step < count then -LADDER_GAP else 0, 1, 0),
			BackgroundColor3 = mutation.color or Ui.Colors.Card,
			Parent = ladder,
		}, { Ui.corner(18), Ui.outline(3.5), Ui.shine(0.2) })
		for row, text in { mutation.name, `{mutation.multiplier}x cash` } do
			Ui.label({
				Position = UDim2.new(0, 6, 0, if row == 1 then 6 else 31),
				Size = UDim2.new(1, -12, 0, if row == 1 then 24 else 18),
				Text = text,
				Parent = pill,
			}, 2.5)
		end
	end
end

function FusionPanel.build()
	local window = Windows.create("Fusion", "FUSION", "star", Ui.Colors.Purple)
	Rows.addList(window.body)
	buildLadder(window.body)
	Ui.text({
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, HINT_HEIGHT),
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = `Fuse {Config.FusionCount} equal dragons into a stronger one!`,
		Parent = window.body,
	})
	local rows: { Rows.Row } = {}
	local shown = ""
	window.update = function(state)
		local key = describe(state.fusions)
		if key ~= shown then
			shown = key
			for _, row in rows do
				row.card:Destroy()
			end
			rows = {}
			for order, fusion in state.fusions do
				rows[order] = createRow(window.body, order, fusion)
			end
			Windows.setContentHeight(window, CONTENT_TOP + #rows * (Rows.Height + Rows.Gap))
		end
		for order, fusion in state.fusions do
			local isReady = fusion.count >= Config.FusionCount
			Rows.setButton(
				rows[order].button,
				if isReady then "FUSE" else `{fusion.count}/{Config.FusionCount}`,
				if isReady then Ui.Colors.Green else Ui.Colors.Grey
			)
		end
	end
end

return FusionPanel
