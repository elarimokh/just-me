--[[ ShopService
	Catalog purchases. Checks: item exists, amount is a whole number 1-10,
	player is near the checkout, and can afford it. The server sets the price.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local Remotes = ReplicatedStorage.Remotes

local ShopService = {}
local MAX_DISTANCE = 30

function ShopService:Init(services) self.Services = services end

function ShopService:Buy(player, itemId, amount)
	local S = self.Services
	local item = type(itemId) == "string" and ItemConfig[itemId]
	if not item then return false, "That item isn't sold here" end
	if type(amount) ~= "number" or amount ~= math.floor(amount) or amount < 1 or amount > 10 then return false, "Invalid amount" end
	local counter = workspace.PetShopWorld.SupplyStore.Checkout.CounterTop
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp or (hrp.Position - counter.Position).Magnitude > MAX_DISTANCE then return false, "Visit the Supply Store checkout to buy" end
	local cost = item.Price * amount
	if not S.CurrencyService:Spend(player, "Coins", cost, "Buy " .. amount .. "x " .. itemId) then
		return false, "Not enough Coins (" .. cost .. " needed)"
	end
	S.InventoryService:Add(player, itemId, amount)
	S.DataService:SaveSoon(player)
	Remotes.Notify:FireClient(player, ("Bought %dx %s 🛍️"):format(amount, item.DisplayName), "mint")
	return true
end

function ShopService:Start()
	Remotes.ShopAction.OnServerEvent:Connect(function(player, action, itemId, amount)
		if action ~= "Buy" or not self.Services.CurrencyService:Allow(player) then return end
		local ok, msg = self:Buy(player, itemId, amount)
		if not ok and msg then Remotes.Notify:FireClient(player, msg, "red") end
	end)
	-- The checkout prompt tells that player's client to open the shop menu
	local prompt = workspace.PetShopWorld.SupplyStore.Checkout:FindFirstChild("ShopPrompt", true)
	if prompt then
		prompt.Triggered:Connect(function(player) Remotes.ShopAction:FireClient(player, "Open") end)
	end
end

return ShopService
