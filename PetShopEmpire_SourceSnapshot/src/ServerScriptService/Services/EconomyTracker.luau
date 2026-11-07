--[[ EconomyTracker
	Measures the economy during real playtests so prices and rewards can be tuned from data.
	- Per player, this session: Coins earned by source, Coins spent, Coins per minute,
	  and how many minutes each egg takes at that rate.
	- Lifetime (saved in the profile): TotalCoinsEarned and PlaySeconds -> lifetime Coins/min.
	- Every SERVER_REPORT_EVERY seconds the Output window shows a server summary;
	  each player gets a personal summary when they leave.
	- Also sends Roblox Economy analytics events (Creator Dashboard > Analytics > Economy)
	  when the place is published. Studio play just prints.
	Turn PRINT_REPORTS off for live servers if the Output gets noisy.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnalyticsService = game:GetService("AnalyticsService")
local EggConfig = require(ReplicatedStorage.Shared.Config.EggConfig)

local PRINT_REPORTS = true
local SERVER_REPORT_EVERY = 300
local MIN_MINUTES = 0.5 -- don't report a rate from less than 30 s of play

local EconomyTracker = {}
local sessions = {} -- [player] = { Joined, Earned = {source = n}, Spent = {sink = n}, EarnedTotal }

function EconomyTracker:Init(services) self.Services = services end

local function minutes(s) return math.max((os.clock() - s.Joined) / 60, 1e-6) end

function EconomyTracker:Session(player)
	local s = sessions[player]
	if not s then s = { Joined = os.clock(), LastAccrue = os.clock(), Earned = {}, Spent = {}, EarnedTotal = 0, SpentTotal = 0, OneTime = 0 }; sessions[player] = s end
	return s
end

-- Adds play time since the last call to the saved profile. DataService calls this before every save.
function EconomyTracker:Accrue(player)
	local s = sessions[player]
	local data = self.Services.DataService:Get(player)
	if s and data then
		data.Statistics.PlaySeconds += os.clock() - s.LastAccrue
		s.LastAccrue = os.clock()
	end
end

-- DataService calls this when the player leaves, before the final save.
function EconomyTracker:OnLeave(player)
	self:Accrue(player)
	if PRINT_REPORTS then print(self:Report(player)) end
	sessions[player] = nil
end

-- Called by CurrencyService for every change.
function EconomyTracker:Record(player, currency, amount, reason, balance)
	local s = self:Session(player)
	local source = tostring(reason or "?"):gsub("^Hatch .*", "Hatch"):gsub("^Buy .*", "Shop")
	if currency == "Coins" then
		if amount > 0 then
			s.Earned[source] = (s.Earned[source] or 0) + amount
			s.EarnedTotal += amount
			-- daily gift / daily challenge happen once a day: keep them out of the steady rate
			if source:find("^Daily") then s.OneTime += amount end
			local data = self.Services.DataService:Get(player)
			if data then data.Statistics.TotalCoinsEarned += amount end
		else
			s.Spent[source] = (s.Spent[source] or 0) - amount
			s.SpentTotal -= amount
		end
	end
	-- Roblox Economy analytics (ignored in unpublished Studio places)
	pcall(function()
		AnalyticsService:LogEconomyEvent(player,
			amount > 0 and Enum.AnalyticsEconomyFlowType.Source or Enum.AnalyticsEconomyFlowType.Sink,
			currency, math.abs(amount), balance,
			amount > 0 and Enum.AnalyticsEconomyTransactionType.Gameplay.Name or Enum.AnalyticsEconomyTransactionType.Shop.Name,
			source)
	end)
end

-- Steady Coins per minute from tasks this session, without once-a-day rewards (nil until 30 s of play)
function EconomyTracker:Rate(player)
	local s = sessions[player]
	if not s or minutes(s) < MIN_MINUTES then return nil end
	return (s.EarnedTotal - s.OneTime) / minutes(s)
end

-- Minutes of play each Coin egg would take at this player's current rate
function EconomyTracker:TimeToEggs(rate)
	local out = {}
	for id, egg in pairs(EggConfig) do
		if egg.Currency == "Coins" then table.insert(out, { Name = egg.DisplayName, Price = egg.Price, Minutes = rate and rate > 0 and egg.Price / rate or nil }) end
	end
	table.sort(out, function(a, b) return a.Price < b.Price end)
	return out
end

function EconomyTracker:Report(player)
	local s = sessions[player]
	if not s then return "" end
	local rate = self:Rate(player)
	local parts = {}
	for src, n in pairs(s.Earned) do table.insert(parts, src .. " " .. n) end
	table.sort(parts)
	local eggs = {}
	for _, e in ipairs(self:TimeToEggs(rate)) do table.insert(eggs, e.Name:gsub(" Egg", "") .. " " .. (e.Minutes and string.format("%.1fm", e.Minutes) or "?")) end
	local data = self.Services.DataService:Get(player)
	local lifetime = ""
	if data and data.Statistics.PlaySeconds > 60 then
		lifetime = string.format(" | lifetime %.1f Coins/min over %.0f min", data.Statistics.TotalCoinsEarned / (data.Statistics.PlaySeconds / 60), data.Statistics.PlaySeconds / 60)
	end
	return string.format("[Economy] %s: %.1f min played, earned %d (%s), spent %d, task income %s Coins/min (daily rewards %d not counted) | time to egg: %s%s",
		player.Name, minutes(s), s.EarnedTotal, table.concat(parts, ", "), s.SpentTotal,
		rate and string.format("%.1f", rate) or "?", s.OneTime, table.concat(eggs, ", "), lifetime)
end

function EconomyTracker:Start()
	Players.PlayerAdded:Connect(function(p) self:Session(p) end)
	for _, p in ipairs(Players:GetPlayers()) do self:Session(p) end
	task.spawn(function()
		while true do
			task.wait(SERVER_REPORT_EVERY)
			if PRINT_REPORTS then
				local rates = {}
				for p in pairs(sessions) do local r = self:Rate(p); if r then table.insert(rates, r) end end
				local avg = 0
				for _, r in ipairs(rates) do avg += r end
				avg = #rates > 0 and avg / #rates or 0
				print(string.format("[Economy] server: %d players, avg %.1f Coins/min", #Players:GetPlayers(), avg))
				for p in pairs(sessions) do print(self:Report(p)) end
			end
		end
	end)
end

return EconomyTracker
