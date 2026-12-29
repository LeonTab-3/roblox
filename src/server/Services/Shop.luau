--!strict
-- Robux purchases. Offers with id 0 in Monetization.luau do not exist.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local Inventory = require(ReplicatedStorage.Shared.Inventory)
local Monetization = require(ReplicatedStorage.Shared.Monetization)
local Profile = require(ReplicatedStorage.Shared.Profile)

local Net = require(script.Parent.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)

local OWNERSHIP_ATTEMPTS = 3
local PURCHASE_ATTEMPTS = 10
local RETRY_SECONDS = 5

local Shop = {}

-- Set by the entry script, so a fresh pass shows on the character and the base at once.
Shop.onPass = function(_player: Player) end

local function grantPass(session: PlayerData.Session, key: string)
	session.passes[key] = true
	session.dirty = true
	Shop.onPass(session.player)
end

-- Yields. `attempts` counts failed requests, and also "no" answers when `waitForYes` is set,
-- because Roblox can take a moment to report a fresh purchase.
local function ownsPass(player: Player, passId: number, attempts: number, waitForYes: boolean): boolean
	for attempt = 1, attempts do
		local ok, result = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok and (result or not waitForYes) then
			return result
		elseif not ok then
			warn(`[Shop] Pass check {passId} failed (try {attempt}): {result}`)
		end
		if attempt < attempts then
			task.wait(RETRY_SECONDS)
		end
	end
	return false
end

-- Yields.
function Shop.loadPasses(session: PlayerData.Session)
	for key, pass in Monetization.Passes :: any do
		if pass.id ~= 0 and ownsPass(session.player, pass.id, OWNERSHIP_ATTEMPTS, false) then
			grantPass(session, key)
		end
	end
end

local function findDonation(productId: number): any
	for _, donation in Monetization.Donations do
		if donation.id == productId then
			return donation
		end
	end
	return nil
end

-- Set by the entry script, so the donor board and the title list follow at once.
Shop.onDonation = function(_player: Player) end

local function findProduct(productId: number): any
	for _, product in Monetization.Products :: any do
		if product.id ~= 0 and product.id == productId then
			return product
		end
	end
	return nil
end

-- What a product gives: helpers for the bag, or cash that fits the player's income.
local function payOut(session: PlayerData.Session, product: any): (Profile.Profile, string)
	if product.items then
		return Inventory.grant(session.profile, product.items), `{product.name} added to your bag!`
	end
	local income = Profile.incomePerSecond(session.profile, PlayerData.multiplier(session))
	local amount = math.max(product.minimum, math.floor(income * product.incomeSeconds))
	return Profile.addCash(session.profile, amount), `+{Format.cash(amount)}`
end

function Shop.processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local session = player and PlayerData.get(player)
	local product = findProduct(receipt.ProductId)
	local donation = findDonation(receipt.ProductId)
	if not player or not session or not (product or donation) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if donation and not Profile.hasReceipt(session.profile, receipt.PurchaseId) then
		local robux = receipt.CurrencySpent or donation.price
		local paid = Profile.addDonation(session.profile, robux)
		PlayerData.set(session, Profile.recordReceipt(paid, receipt.PurchaseId))
		Net.notify(player, `Thank you for donating {robux} Robux!`, "epic", "victory")
		Net.notifyAll(`💝 {player.DisplayName} donated {robux} Robux!`, "epic")
		task.spawn(Shop.onDonation, player)
	elseif product and not Profile.hasReceipt(session.profile, receipt.PurchaseId) then
		local paid, reward = payOut(session, product)
		PlayerData.set(session, Profile.recordReceipt(paid, receipt.PurchaseId))
		Net.notify(player, `Thank you! {reward}`, "epic", "victory")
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
			if pass.id ~= passId or pass.id == 0 or session.passes[key] then
				continue
			end
			-- Exploiters can fake this event, so only the ownership check counts.
			if ownsPass(player, passId, PURCHASE_ATTEMPTS, true) then
				grantPass(session, key)
				Net.notify(player, `{pass.name} unlocked!`, "epic", "victory")
			else
				Net.notify(player, "If you just bought a pass, rejoin to activate it.", "info")
			end
		end
	end)
end

return Shop
