--[[ Bootstrap
	Loads every service, gives each one a reference to the others (Init),
	then starts them in order (Start). Add new services to ORDER.
]]
local Services = script.Parent:WaitForChild("Services")

local ORDER = {
	"DataService", "EconomyTracker", "CurrencyService", "InventoryService",
	"PetAIService", "PetService", "ShowcaseService", "EggService",
	"ShopService", "TaskService", "CustomerService", "BayService", "GroomingService", "MonetizationService",
}

local loaded = {}
for _, name in ipairs(ORDER) do
	loaded[name] = require(Services:WaitForChild(name))
end
for _, name in ipairs(ORDER) do
	loaded[name]:Init(loaded)
end
-- Start DataService last so every listener is connected before profiles load
for _, name in ipairs(ORDER) do
	if name ~= "DataService" then
		local ok, err = pcall(loaded[name].Start, loaded[name])
		if not ok then warn("[Bootstrap] " .. name .. " failed to start: " .. tostring(err)) end
	end
end
loaded.DataService:Start()
print("🐾 Pet Shop Empire server ready")
