--!strict
-- Create these in the Creator Dashboard and paste the ids here.
-- An id of 0 hides the offer completely, so the game is safe to publish without any.
-- Deliberately no paid luck or paid random items: those need odds disclosure and are
-- blocked in some countries. `price` is only a note; the shop shows what Roblox says.

return {
	Passes = {
		vip = {
			id = 2134431893,
			price = 299,
			order = 1,
			icon = "crown",
			name = "VIP",
			description = "+25% cash, golden trail and a crown sign.",
		},
		doubleCash = {
			id = 2134284002,
			price = 199,
			order = 2,
			icon = "coin",
			name = "2x Cash",
			description = "All dragons earn double, forever.",
		},
		autoCollect = {
			id = 2134479758,
			price = 149,
			order = 3,
			icon = "magnet",
			name = "Auto Collect",
			description = "Your cash comes to you, wherever you are.",
		},
		swiftFeet = {
			id = 2134491899,
			price = 129,
			order = 4,
			icon = "boot",
			name = "Swift Feet",
			description = "Run 20% faster, forever.",
		},
		phoenix = {
			id = 2134671452,
			price = 199,
			order = 5,
			icon = "heart",
			name = "Phoenix Heart",
			description = "Survive one deadly hit every 5 minutes.",
		},
		bigBackpack = {
			id = 2134243836,
			price = 99,
			order = 6,
			icon = "backpack",
			name = "+2 Backpack",
			description = "Carry two extra eggs per trip.",
		},
		silentSteps = {
			id = 2134919023,
			price = 99,
			order = 7,
			icon = "hush",
			name = "Silent Steps",
			description = "Grabbing eggs makes half the noise.",
		},
	},
	Products = {
		-- Cash pays out this many seconds of your current income, but at least `minimum`.
		cashSmall = { id = 3755112105, price = 29, order = 1, icon = "coin", name = "Pile of Gold", incomeSeconds = 900, minimum = 1000 },
		cashLarge = { id = 3755112137, price = 99, order = 2, icon = "chest", name = "Dragon's Vault", incomeSeconds = 7200, minimum = 12000 },
		cashHuge = { id = 3755112163, price = 299, order = 3, icon = "gem", name = "King's Treasure", incomeSeconds = 28800, minimum = 60000, tag = "BEST VALUE" },
		-- Packs of the helpers from Items.luau.
		shieldPack = { id = 3755112194, price = 49, order = 4, icon = "shield", name = "5 Fire Shields", description = "Five more lives for the deep zones", items = { shield = 5 } },
		dashPack = { id = 3755112223, price = 29, order = 5, icon = "potion", name = "5 Dash Potions", description = "Outrun every fire five times", items = { dash = 5 } },
		featherPack = { id = 3755112254, price = 59, order = 6, icon = "feather", name = "5 Home Feathers", description = "Five flights home with your eggs", items = { feather = 5 } },
		explorerPack = {
			id = 3755112275,
			price = 129,
			order = 7,
			icon = "gift",
			name = "Explorer Pack",
			description = "Four of every helper in the shop",
			tag = "BUNDLE",
			items = { shield = 4, dash = 4, quiet = 4, warmer = 4, feather = 4 },
		},
	},
	-- The donation board. Every Robux counts for the donor list.
	Donations = {
		{ id = 3755172247, price = 10 },
		{ id = 3755172267, price = 50 },
		{ id = 3755172292, price = 100 },
		{ id = 3755172316, price = 500 },
		{ id = 3755172341, price = 1000 },
		{ id = 3755172375, price = 5000 },
	},
}
