--[[ GroomingConfig  (shared)
	Floor 2 Grooming Salon tuning. Rewards and cooldowns live in EconomyConfig.Tasks.Groom
	so grooming is paid, rate-limited and tracked exactly like the other shop tasks.
]]
return {
	Activities = {
		Wash  = { Label = "Washing",  Verb = "Wash",  Emoji = "🛁", Duration = 6, Done = "Squeaky clean!" },
		Brush = { Label = "Brushing", Verb = "Brush", Emoji = "✨", Duration = 5, Done = "So fluffy!" },
		Dry   = { Label = "Drying",   Verb = "Dry",   Emoji = "💨", Duration = 5, Done = "Warm and dry!" },
	},
	StartDistance = 11, -- player must be this close to the station to start
	MaxDistance = 15,   -- walking farther than this stops the activity (no reward)
}
