--!strict
-- Titles only the owner of the game can see and wear. Kept on the server, so nobody else
-- ever receives their names unless one is actually worn over the owner's head.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Titles = require(ReplicatedStorage.Shared.Titles)

local rgb = Color3.fromRGB

local StaffTitles = {}

-- The account LEON_TABforReal. A user id cannot be taken over by renaming an account.
StaffTitles.OwnerId = 2450099843

local function staff(id: string, name: string, color: Color3, bonus: Titles.Bonus): Titles.Title
	return { id = id, name = name, color = color, bonus = bonus, goal = "Only for you" }
end

StaffTitles.List = {
	staff("owner", "👑 OWNER", rgb(255, 60, 60), { cash = 0.5, luck = 1, speed = 0.2 }),
	staff("admin", "⚡ ADMIN", rgb(80, 170, 255), { cash = 0.25, luck = 0.5, speed = 0.1 }),
	staff("mod", "🛡 MOD", rgb(90, 220, 120), { cash = 0.15, luck = 0.25 }),
	staff("tester", "🧪 TESTER", rgb(200, 130, 255), { luck = 0.25 }),
}

return StaffTitles
