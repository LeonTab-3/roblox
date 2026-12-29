--!strict
-- Create these in the Creator Dashboard and paste the ids here.
-- An id of 0 hides the offer completely, so the game is safe to publish without any.
-- Deliberately no paid luck or paid random items: those need odds disclosure and are
-- blocked in some countries.

return {
	Passes = {
		doubleCash = { id = 2134284002, name = "2x Cash", description = "All dragons earn double, forever." },
		bigBackpack = { id = 2134243836, name = "+2 Backpack", description = "Carry two extra eggs per trip." },
	},
	Products = {
		-- Pays out this many seconds of your current income, but at least `minimum`.
		cashSmall = { id = 0, name = "Pile of Gold", incomeSeconds = 900, minimum = 1000 },
		cashLarge = { id = 0, name = "Dragon's Vault", incomeSeconds = 7200, minimum = 12000 },
	},
}
