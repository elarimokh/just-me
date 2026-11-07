-- PetConfig: every species the game knows about.
-- Model = name of the model in ServerStorage.PetModels
local PetConfig = {}

PetConfig.Species = {
	Puppy  = { DisplayName = "Puppy",  Model = "Puppy",  Emoji = "🐶" },
	Kitten = { DisplayName = "Kitten", Model = "Kitten", Emoji = "🐱" },
	Bunny  = { DisplayName = "Bunny",  Model = "Bunny",  Emoji = "🐰" },
}

PetConfig.Rarities = {
	{ Name = "Common",    Color = Color3.fromRGB(170,170,180) },
	{ Name = "Uncommon",  Color = Color3.fromRGB(120,220,140) },
	{ Name = "Rare",      Color = Color3.fromRGB(90,160,255) },
	{ Name = "Epic",      Color = Color3.fromRGB(180,110,255) },
	{ Name = "Legendary", Color = Color3.fromRGB(255,200,60) },
}

PetConfig.Limits = {
	MaxEquipped = 2,   -- active companions per player
	MaxDisplayed = 3,  -- displayed pets per player
}

PetConfig.Follow = {
	DistanceBehind = 4.5,
	SideSpacing = 3.5,
	TeleportIfFartherThan = 60,
	Smoothing = 8,
}

PetConfig.StarterPet = "Puppy"

return PetConfig
