--[[ Bootstrap
	Loads every service, gives each one a reference to the others (Init),
	then starts them in order (Start). Add new services to ORDER.
	Startup failures are collected and reported together:
	- every failure is warned as it happens,
	- one red summary line is printed at the end,
	- ServerScriptService gets StartupOK (bool) and StartupFailures (string) attributes.
	A require or Init failure stops startup before any Start runs (same as before),
	so no service ever runs with a missing dependency and no profile is loaded.
]]
local Services = script.Parent:WaitForChild("Services")

local ORDER = {
	"DataService", "EconomyTracker", "CurrencyService", "InventoryService",
	"PetAIService", "PetService", "ShowcaseService", "EggService",
	"ShopService", "TaskService", "CustomerService", "BayService", "GroomingService", "MonetizationService",
}

local failures = {}
local function fail(phase, name, err)
	local msg = ("%s (%s): %s"):format(name, phase, tostring(err))
	table.insert(failures, msg)
	warn("[Bootstrap] " .. msg)
end

local function report()
	local SSS = script.Parent -- ServerScriptService: server-only, never replicated to clients
	SSS:SetAttribute("StartupOK", #failures == 0)
	SSS:SetAttribute("StartupFailures", table.concat(failures, " | "))
	if #failures == 0 then
		print("🐾 Pet Shop Empire server ready")
	else
		-- error() in its own thread prints red in the Output without stopping this script
		task.spawn(error, ("[Bootstrap] STARTUP FAILURES (%d): %s"):format(#failures, table.concat(failures, " | ")), 0)
	end
end

local loaded = {}
for _, name in ipairs(ORDER) do
	local ok, result = pcall(function()
		local module = Services:WaitForChild(name, 10)
		if not module then error("ModuleScript not found in ServerScriptService.Services") end
		return require(module)
	end)
	if ok then loaded[name] = result else fail("require", name, result) end
end
for _, name in ipairs(ORDER) do
	if loaded[name] then
		local ok, err = pcall(loaded[name].Init, loaded[name], loaded)
		if not ok then fail("Init", name, err) end
	end
end

-- Same rule as before: a broken require/Init means nothing starts (no profiles load, no data touched)
if #failures > 0 then
	report()
	return
end

-- Start DataService last so every listener is connected before profiles load
for _, name in ipairs(ORDER) do
	if name ~= "DataService" then
		local ok, err = pcall(loaded[name].Start, loaded[name])
		if not ok then fail("Start", name, err) end
	end
end
local ok, err = pcall(loaded.DataService.Start, loaded.DataService)
if not ok then fail("Start", "DataService", err) end
report()
