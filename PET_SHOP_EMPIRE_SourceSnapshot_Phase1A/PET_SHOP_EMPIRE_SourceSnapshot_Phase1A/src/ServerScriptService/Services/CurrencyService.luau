--[[ CurrencyService
	The ONLY place Coins, Gems and XP change. Every change is validated and logged.
	Also holds the shared request rate limiter used by all remotes.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)

local CurrencyService = {}
local VALID = { Coins = true, Gems = true }
local buckets = {} -- [player] = { tokens, last }

function CurrencyService:Init(services) self.Services = services end
function CurrencyService:Start()
	game:GetService("Players").PlayerRemoving:Connect(function(p) buckets[p] = nil end)
end

-- Token-bucket rate limit: returns false if this player is spamming requests.
function CurrencyService:Allow(player)
	local now = os.clock()
	local rate = EconomyConfig.MaxRequestsPerSecond
	local b = buckets[player]
	if not b then b = { tokens = rate, last = now }; buckets[player] = b end
	b.tokens = math.min(rate, b.tokens + (now - b.last) * rate)
	b.last = now
	if b.tokens < 1 then return false end
	b.tokens -= 1
	return true
end

local function log(player, kind, currency, amount, reason, balance)
	print(("[Currency] %s %s %d %s (%s) -> %d"):format(player.Name, kind, amount, currency, reason or "?", balance))
end

-- Telemetry must never interrupt a balance change: the change is already applied when this runs.
local function record(self, player, currency, amount, reason, balance)
	local ok, err = pcall(function()
		self.Services.EconomyTracker:Record(player, currency, amount, reason, balance)
	end)
	if not ok then warn("[CurrencyService] EconomyTracker:Record failed (balance change kept): " .. tostring(err)) end
end

function CurrencyService:Get(player, currency)
	local data = self.Services.DataService:Get(player)
	return data and data.Currency[currency] or 0
end

function CurrencyService:Add(player, currency, amount, reason)
	local data = self.Services.DataService:Get(player)
	if not data or not VALID[currency] or type(amount) ~= "number" or amount <= 0 or amount ~= math.floor(amount) then return false end
	data.Currency[currency] += amount
	log(player, "+", currency, amount, reason, data.Currency[currency])
	record(self, player, currency, amount, reason, data.Currency[currency])
	self.Services.DataService:Push(player)
	return true
end

function CurrencyService:Spend(player, currency, amount, reason)
	local data = self.Services.DataService:Get(player)
	if not data or not VALID[currency] or type(amount) ~= "number" or amount <= 0 or amount ~= math.floor(amount) then return false end
	if data.Currency[currency] < amount then return false end
	data.Currency[currency] -= amount
	log(player, "-", currency, amount, reason, data.Currency[currency])
	record(self, player, currency, -amount, reason, data.Currency[currency])
	self.Services.DataService:Push(player)
	return true
end

function CurrencyService:AddXP(player, amount)
	local data = self.Services.DataService:Get(player)
	if not data or amount <= 0 then return end
	local prog = data.Progression
	prog.XP += amount
	local leveled = false
	while prog.XP >= EconomyConfig.LevelXPBase * prog.Level do
		prog.XP -= EconomyConfig.LevelXPBase * prog.Level
		prog.Level += 1
		leveled = true
	end
	if leveled then
		ReplicatedStorage.Remotes.Notify:FireClient(player, "Level up! You're now level " .. prog.Level .. " 🎉", "gold")
	end
	self.Services.DataService:Push(player)
end

return CurrencyService
