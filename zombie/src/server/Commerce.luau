--!strict
-- The permanent shop, the battle pass and Robux purchases.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Meta = require(ReplicatedStorage.Shared.Meta)
local Net = require(script.Parent.Net)
local Store = require(script.Parent.Store)

local Commerce = {}

local onRevive: ((Player) -> boolean)?

-- Returns true when the action belonged to the shop.
function Commerce.action(player: Player, name: string, data: any): boolean
	local record = Store.get(player)
	if name == "daily" then
		-- only on a save that was read, so a failed load cannot hand out presents twice
		local amount = if Store.loaded(player) then Meta.claimDaily(record, os.time() // 86400) else nil
		if amount then
			Net.send(player, "toast", { text = "+" .. amount .. " Hundemarken!" })
			Store.sync(player)
			Store.save(player)
		end
	elseif name == "claim" and type(data) == "table" and type(data.tier) == "number" then
		if Meta.claim(record, data.tier, data.premium == true) then
			Store.sync(player)
			task.spawn(Store.save, player)
		end
	elseif name == "metabuy" and type(data) == "string" then
		if Meta.buy(record, data) then
			Store.sync(player)
			task.spawn(Store.save, player) -- saved before a teleport can read the old record
		else
			Net.send(player, "toast", { text = "Nicht genug Hundemarken." })
		end
	elseif name == "robux" and type(data) == "string" then
		if data == "premium" then
			if Meta.PremiumPass > 0 then
				MarketplaceService:PromptGamePassPurchase(player, Meta.PremiumPass)
			else
				Net.send(player, "toast", { text = "Noch nicht im Verkauf." })
			end
		else
			for _, product in Meta.Products do
				if product.key == data then
					if product.id > 0 then
						MarketplaceService:PromptProductPurchase(player, product.id)
					else
						Net.send(player, "toast", { text = "Noch nicht im Verkauf." })
					end
				end
			end
		end
	else
		return false
	end
	return true
end

function Commerce.join(player: Player)
	if Meta.PremiumPass > 0 then
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, Meta.PremiumPass)
		end)
		if ok and owns then
			Store.get(player).premium = true
			Store.sync(player)
		end
	end
end

function Commerce.start(revive: (Player) -> boolean)
	onRevive = revive
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		if bought and passId == Meta.PremiumPass then
			Store.get(player).premium = true
			Store.sync(player)
			Store.save(player)
		end
	end)
	MarketplaceService.ProcessReceipt = function(receipt)
		local later = Enum.ProductPurchaseDecision.NotProcessedYet
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		if not player or not Store.loaded(player) then
			return later
		end
		local record = Store.get(player)
		if not table.find(record.receipts, receipt.PurchaseId) then
			local found = false
			for _, product in Meta.Products do
				if product.id == receipt.ProductId then
					found = true
					if product.key == "revive" then
						-- Nobody to revive (lobby or already standing): pay out tags instead.
						local paid = onRevive
						if not (paid ~= nil and paid(player)) then
							record.tags += 250
						end
					else
						record.tags += product.tags
					end
				end
			end
			if not found then
				return later
			end
			table.insert(record.receipts, receipt.PurchaseId)
			while #record.receipts > 30 do
				table.remove(record.receipts, 1)
			end
			Store.sync(player)
		end
		-- Only confirm once the purchase is safely stored.
		return if Store.save(player) then Enum.ProductPurchaseDecision.PurchaseGranted else later
	end
end

return Commerce
