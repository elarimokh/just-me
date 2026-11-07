-- EggConfig: what each egg costs and what can hatch from it.
-- Weights are relative chances. Playtest values, tune freely.
local EggConfig = {
	MeadowEgg = {
		DisplayName = "Meadow Egg", Currency = "Coins", Price = 100,
		Drops = {
			{ Species = "Puppy",  Rarity = "Common",   Weight = 45 },
			{ Species = "Bunny",  Rarity = "Common",   Weight = 35 },
			{ Species = "Kitten", Rarity = "Uncommon", Weight = 20 },
		},
	},
	CandyEgg = {
		DisplayName = "Candy Egg", Currency = "Coins", Price = 300,
		Drops = {
			{ Species = "Bunny",  Rarity = "Uncommon", Weight = 50 },
			{ Species = "Kitten", Rarity = "Uncommon", Weight = 35 },
			{ Species = "Puppy",  Rarity = "Rare",     Weight = 15 },
		},
	},
	OceanEgg = {
		DisplayName = "Ocean Egg", Currency = "Coins", Price = 800,
		Drops = {
			{ Species = "Kitten", Rarity = "Rare", Weight = 55 },
			{ Species = "Bunny",  Rarity = "Rare", Weight = 35 },
			{ Species = "Puppy",  Rarity = "Epic", Weight = 10 },
		},
	},
	DreamEgg = {
		DisplayName = "Dream Egg", Currency = "Coins", Price = 2000,
		Drops = {
			{ Species = "Bunny",  Rarity = "Epic",      Weight = 60 },
			{ Species = "Kitten", Rarity = "Epic",      Weight = 35 },
			{ Species = "Puppy",  Rarity = "Legendary", Weight = 5 },
		},
	},
	StarlightEgg = {
		DisplayName = "Starlight Egg", Currency = "Gems", Price = 50,
		Drops = {
			{ Species = "Kitten", Rarity = "Epic",      Weight = 60 },
			{ Species = "Puppy",  Rarity = "Legendary", Weight = 25 },
			{ Species = "Bunny",  Rarity = "Legendary", Weight = 15 },
		},
	},
}

return EggConfig
