-- EconomyConfig: rewards and cooldowns. All values are playtest starting targets.
local EconomyConfig = {}

-- v1.3 tuning (see blueprint "Economy balance"): enough for one Meadow Egg right away.
EconomyConfig.StartingCoins = 150
EconomyConfig.StartingGems = 0

-- Shop tasks: reward in Coins, cooldown in seconds (per player, per task spot)
-- v1.4: the public Supply Store has unlimited stock and no shared restock task.
-- Restocking now happens in each player's own storefront (see Storefront below).
EconomyConfig.Tasks = {
	CustomerOrder = { Reward = 30, Cooldown = 30, XP = 15 },
	CleanPetArea = { Reward = 10, Cooldown = 30, XP = 5 },
	-- Floor 2 Grooming Salon: per activity (Wash / Brush / Dry each have their own cooldown)
	Groom = { Reward = 15, Cooldown = 45, XP = 8 },
	DailyChallenge = { Reward = 100, Gems = 5, XP = 50 },
}

-- NPC customers scale with the server so income stays even from 1 to 12 players:
-- max active = clamp(Base + players, Min, Max); a new one enters every CycleSeconds / max seconds.
EconomyConfig.Customers = { Base = 3, Min = 5, Max = 12, CycleSeconds = 36, CheckoutWait = 18 }

-- Personal storefronts (Market Street bays). Owners put items from their own inventory
-- on their shelf; NPC customers buy them and the OWNER is paid. Visitors can only look.
EconomyConfig.Storefront = {
	Slots = 6,               -- display spots per bay
	SaleMultiplier = 1.6,    -- NPC pays catalog price x 1.6 (profit = 60% of what you paid)
	VisitChance = 0.6,       -- chance a customer stops at a player bay that has stock
	ManageDistance = 12,     -- owner must be standing at their own stall (neighbouring stalls are 18 studs apart)
	RestockXP = 2,           -- small XP per item placed (no Coins, so it can't be farmed)
}

EconomyConfig.DailyReward = { Coins = 150, Gems = 5 }

-- XP needed to reach the next level = Base * Level
EconomyConfig.LevelXPBase = 100

-- Request rate limit per player per remote
EconomyConfig.MaxRequestsPerSecond = 6

return EconomyConfig
