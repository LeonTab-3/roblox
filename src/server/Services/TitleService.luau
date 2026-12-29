--!strict
-- Which titles a player has, the one they wear, its bonus and the sign over their head.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Profile = require(ReplicatedStorage.Shared.Profile)
local Titles = require(ReplicatedStorage.Shared.Titles)

local Net = require(script.Parent.Parent.Net)
local StaffTitles = require(script.Parent.Parent.StaffTitles)
local PlayerData = require(script.Parent.PlayerData)

local TitleService = {}

local function values(session: PlayerData.Session): { [string]: number }
	local profile = session.profile
	local found = 0
	for _ in profile.index do
		found += 1
	end
	local result = table.clone(profile.stats)
	result.found = found
	result.rebirths = profile.rebirths
	result.donated = profile.donated
	result.income = Profile.incomePerSecond(profile, 1)
	return result
end

-- Everything this player may see, staff titles only for the owner.
function TitleService.listFor(session: PlayerData.Session): { any }
	local numbers, list = values(session), {}
	if session.player.UserId == StaffTitles.OwnerId then
		for _, entry in StaffTitles.List do
			table.insert(list, { id = entry.id, name = entry.name, color = entry.color, bonus = entry.bonus, goal = entry.goal, unlocked = true })
		end
	end
	for _, entry in Titles.List do
		local unlocked = Titles.isUnlocked(entry, numbers, session.passes)
		table.insert(list, { id = entry.id, name = entry.name, color = entry.color, bonus = entry.bonus, goal = entry.goal, unlocked = unlocked })
	end
	return list
end

local function worn(session: PlayerData.Session): any
	if session.profile.title == "" then
		return nil
	end
	for _, entry in TitleService.listFor(session) do
		if entry.id == session.profile.title and entry.unlocked then
			return entry
		end
	end
	return nil
end

-- Draws the title over the head and puts its bonus on the session.
function TitleService.show(player: Player)
	local session = PlayerData.get(player)
	if not session then
		return
	end
	local entry = worn(session)
	session.titleBonus = if entry then entry.bonus else {}
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("Title")
	if old then
		old:Destroy()
	end
	if not entry then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Title"
	gui.Size = UDim2.fromScale(7, 1.2)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 90
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansExtraBold
	label.TextScaled = true
	label.TextColor3 = entry.color
	label.Text = entry.name
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(18, 18, 30)
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = head
end

function TitleService.wear(player: Player, session: PlayerData.Session, id: string)
	if id ~= "" then
		local allowed = false
		for _, entry in TitleService.listFor(session) do
			allowed = allowed or (entry.id == id and entry.unlocked)
		end
		if not allowed then
			Net.notify(player, "You have not unlocked this title yet.", "bad")
			return
		end
	end
	PlayerData.set(session, Profile.setTitle(session.profile, id))
	TitleService.show(player)
end

return TitleService
