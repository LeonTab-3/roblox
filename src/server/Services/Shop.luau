--!strict
-- Robux purchases. Offers with id 0 in Monetization.luau do not exist.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local Monetization = require(ReplicatedStorage.Shared.Monetization)
local Profile = require(ReplicatedStorage.Shared.Profile)

local Net = require(script.Parent.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)

local Shop = {}

local function grantPass(session: PlayerData.Session, key: string)
	session.passes[key] = true
	session.dirty = true
end

-- Yields.
function Shop.loadPasses(session: PlayerData.Session)
	for key, pass in Monetization.Passes :: any do
		if pass.id == 0 then
			continue
		end
		local ok, owned = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(session.player.UserId, pass.id)
		end)
		if not ok then
			warn(`[Shop] Pass check for {key} failed: {owned}`)
		elseif owned then
			grantPass(session, key)
		end
	end
end

local function findProduct(productId: number): any
	for _, product in Monetization.Products :: any do
		if product.id ~= 0 and product.id == productId then
			return product
		end
	end
	return nil
end

function Shop.processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local session = player and PlayerData.get(player)
	local product = findProduct(receipt.ProductId)
	if not player or not session or not product then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not Profile.hasReceipt(session.profile, receipt.PurchaseId) then
		local income = Profile.incomePerSecond(session.profile, PlayerData.multiplier(session))
		local amount = math.max(product.minimum, math.floor(income * product.incomeSeconds))
		local paid = Profile.addCash(session.profile, amount)
		PlayerData.set(session, Profile.recordReceipt(paid, receipt.PurchaseId))
		Net.notify(player, `Thank you! +{Format.cash(amount)}`, "epic", "victory")
	end
	-- Only confirm once it is stored. Until then Roblox asks again and the receipt list
	-- stops it from paying out twice.
	if PlayerData.save(session) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function Shop.start()
	MarketplaceService.ProcessReceipt = Shop.processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local session = PlayerData.get(player)
		if not purchased or not session then
			return
		end
		for key, pass in Monetization.Passes :: any do
			if pass.id == passId and pass.id ~= 0 then
				grantPass(session, key)
				Net.notify(player, `{pass.name} unlocked!`, "epic", "victory")
			end
		end
	end)
end

return Shop
