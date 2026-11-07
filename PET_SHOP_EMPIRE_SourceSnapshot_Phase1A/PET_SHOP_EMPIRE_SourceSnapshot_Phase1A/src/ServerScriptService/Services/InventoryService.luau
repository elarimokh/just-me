--[[ InventoryService
	Owned items, stored as counts: Inventory[Category][ItemId] = amount
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)

local InventoryService = {}

function InventoryService:Init(services) self.Services = services end
function InventoryService:Start() end

function InventoryService:Add(player, itemId, amount)
	local item = ItemConfig[itemId]
	local data = self.Services.DataService:Get(player)
	if not item or not data then return false end
	local bucket = data.Inventory[item.Category]
	if not bucket then bucket = {}; data.Inventory[item.Category] = bucket end
	bucket[itemId] = (bucket[itemId] or 0) + amount
	self.Services.DataService:Push(player)
	return true
end

-- Take items out of the inventory (e.g. to put them on your storefront shelf).
-- Returns false and changes nothing if the player doesn't have enough.
function InventoryService:Remove(player, itemId, amount)
	local item = ItemConfig[itemId]
	local data = self.Services.DataService:Get(player)
	if not item or not data or type(amount) ~= "number" or amount < 1 then return false end
	local bucket = data.Inventory[item.Category]
	if not bucket or (bucket[itemId] or 0) < amount then return false end
	bucket[itemId] -= amount
	if bucket[itemId] <= 0 then bucket[itemId] = nil end
	self.Services.DataService:Push(player)
	return true
end

function InventoryService:Count(player, itemId)
	local item = ItemConfig[itemId]
	local data = self.Services.DataService:Get(player)
	if not item or not data then return 0 end
	return (data.Inventory[item.Category] or {})[itemId] or 0
end

return InventoryService
