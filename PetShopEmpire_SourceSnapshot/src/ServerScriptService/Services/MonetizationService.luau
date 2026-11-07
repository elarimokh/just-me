--[[ MonetizationService  (prepared, switched OFF for the MVP)
	VIP and cosmetics only - nothing here should be required to progress.
	To activate later:
	  1. Create the Game Pass / Developer Product on the Creator Dashboard.
	  2. Put its id below.
	  3. Set ENABLED = true.
	Developer Products are granted ONLY inside ProcessReceipt, never because a client says so.
]]
local MarketplaceService = game:GetService("MarketplaceService")

local ENABLED = false

local MonetizationService = {}
MonetizationService.GamePasses = {
	VIP = 0,              -- VIP shop theme + lounge access
}
MonetizationService.Products = {
	-- [productId] = function(player, services) return true end  -- grant and return true on success
}

function MonetizationService:Init(services) self.Services = services end

function MonetizationService:OwnsPass(player, passName)
	local id = self.GamePasses[passName]
	if not ENABLED or not id or id == 0 then return false end
	local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
	return ok and owns
end

function MonetizationService:Start()
	if not ENABLED then return end
	MarketplaceService.ProcessReceipt = function(receipt)
		local player = game:GetService("Players"):GetPlayerByUserId(receipt.PlayerId)
		local grant = self.Products[receipt.ProductId]
		if not player or not grant then return Enum.ProductPurchaseDecision.NotProcessedYet end
		local ok, result = pcall(grant, player, self.Services)
		if ok and result then
			self.Services.DataService:Save(player, false) -- record the purchase right away
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

return MonetizationService
