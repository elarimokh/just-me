-- ItemConfig: the supply store catalog. Category must match an Inventory bucket.
local ItemConfig = {
	PuppyFood   = { DisplayName = "Puppy Food",   Category = "Food",        Price = 25 },
	KittenFood  = { DisplayName = "Kitten Food",  Category = "Food",        Price = 25 },
	FishFood    = { DisplayName = "Fish Food",    Category = "Food",        Price = 15 },
	Ball        = { DisplayName = "Ball",         Category = "Toys",        Price = 40 },
	PlushToy    = { DisplayName = "Plush Toy",    Category = "Toys",        Price = 60 },
	ChewToy     = { DisplayName = "Chew Toy",     Category = "Toys",        Price = 35 },
	Collar      = { DisplayName = "Collar",       Category = "Accessories", Price = 80 },
	Bow         = { DisplayName = "Bow",          Category = "Accessories", Price = 70 },
	Hat         = { DisplayName = "Hat",          Category = "Accessories", Price = 120 },
	Brush       = { DisplayName = "Brush",        Category = "Care",        Price = 30 },
	Shampoo     = { DisplayName = "Shampoo",      Category = "Care",        Price = 30 },
	Towel       = { DisplayName = "Towel",        Category = "Care",        Price = 20 },
	PetBed      = { DisplayName = "Pet Bed",      Category = "Furniture",   Price = 200 },
	ScratchPost = { DisplayName = "Scratching Post", Category = "Furniture", Price = 180 },
}

return ItemConfig
