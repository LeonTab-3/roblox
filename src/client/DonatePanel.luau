--!strict
-- The donation window: fixed amounts, and every Robux counts for the donor board.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Monetization = require(ReplicatedStorage.Shared.Monetization)

local Rows = require(script.Parent.Rows)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

local player = Players.LocalPlayer
local ROBUX = utf8.char(0xE002)

local DonatePanel = {}

function DonatePanel.build()
	local window = Windows.create("Donate", "DONATE", "donate", Ui.Colors.Pink)
	Rows.addList(window.body)
	local total = Ui.text({
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = window.body,
	})
	for order, donation in Monetization.Donations do
		local row = Rows.create(window.body, order, "donate", Ui.Colors.Pink, function()
			MarketplaceService:PromptProductPurchase(player, donation.id)
		end)
		row.card.Name = "Donate_" .. donation.price
		row.title.Text = `Donate {donation.price} Robux`
		row.detail.Text = "Get your name on the donor board"
		Rows.setButton(row.button, `{ROBUX} {donation.price}`, Ui.Colors.Pink)
	end
	Windows.setContentHeight(window, 24 + Rows.Gap + #Monetization.Donations * (Rows.Height + Rows.Gap))
	window.update = function(state)
		total.Text = if state.donated > 0
			then `Thank you! You gave {state.donated} Robux.`
			else "Support the game. Thank you!"
	end
end

return DonatePanel
