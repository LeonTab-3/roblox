--!strict
-- The Daily window: seven gifts for coming back and three quests per day.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Rewards = require(ReplicatedStorage.Shared.Rewards)

local Icons = require(script.Parent.Icons)
local Rows = require(script.Parent.Rows)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

local actionRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Action") :: RemoteEvent

local GIFT_HEIGHT = 158
local DAY_WIDTH, DAY_GAP = 65, 7

type Day = { tile: Frame, amount: TextLabel }
type QuestRow = { row: Rows.Row, fill: Frame, id: string? }

local DailyPanel = {}

local function createDay(parent: Instance, day: number): Day
	local tile = Ui.frame({
		Position = UDim2.fromOffset(12 + (day - 1) * (DAY_WIDTH + DAY_GAP), 62),
		Size = UDim2.fromOffset(DAY_WIDTH, 84),
		BackgroundColor3 = Ui.Colors.CardShade,
		Parent = parent,
	}, { Ui.corner(18), Ui.edge(0.3) })
	Icons.add(if day == #Config.Gifts then "gift" else "coin", tile, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 18),
		Size = UDim2.fromOffset(44, 44),
	})
	Ui.text({
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 0, 16),
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = `Day {day}`,
		ZIndex = 2,
		Parent = tile,
	})
	local amount = Ui.text({
		Position = UDim2.new(0, 3, 1, -23),
		Size = UDim2.new(1, -6, 0, 17),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
		Parent = tile,
	})
	return { tile = tile, amount = amount }
end

local function buildGiftCard(body: Instance): (any) -> ()
	local card = Ui.frame({
		Name = "Gift",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, GIFT_HEIGHT),
		BackgroundColor3 = Ui.Colors.Card,
		Parent = body,
	}, { Ui.corner(22), Ui.edge(0.3) })
	local title = Ui.text({
		Position = UDim2.fromOffset(16, 16),
		Size = UDim2.new(1, -190, 0, 28),
		Parent = card,
	})
	local button = Ui.button({
		Name = "ClaimGift",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(150, 46),
		Parent = card,
	}, Ui.Colors.Green, "", function()
		actionRemote:FireServer("claimGift")
	end)
	local days: { Day } = {}
	for day in Config.Gifts do
		days[day] = createDay(card, day)
	end
	return function(state)
		local now = Workspace:GetServerTimeNow()
		local canClaim = Rewards.canClaimGift(state.gift, now)
		local streak = if canClaim then Rewards.nextStreak(state.gift, now) else state.gift.streak
		local today = Rewards.giftDay(streak)
		title.Text = if streak == 1 then "Come back every day!" else `{streak} days in a row!`
		Rows.setButton(
			button,
			if canClaim then "CLAIM" else Format.countdown(Rewards.secondsUntilTomorrow(now)),
			if canClaim then Ui.Colors.Green else Ui.Colors.Grey
		)
		for day, entry in days do
			local isTaken = day < today or (day == today and not canClaim)
			entry.amount.Text = if isTaken
				then "DONE"
				else Format.cash(Rewards.amount(Config.Gifts[day], state.income))
			entry.tile.BackgroundColor3 = if isTaken
				then Ui.Colors.Green:Lerp(Ui.Colors.White, 0.7)
				elseif day == today then Ui.Colors.Gold:Lerp(Ui.Colors.White, 0.55)
				else Ui.Colors.CardShade
		end
	end
end

local function createQuestRow(body: Instance, order: number, quest: any): QuestRow
	local definition = (Config.Quests :: any)[quest.id]
	local row = Rows.create(body, order, definition.icon, Ui.Colors.CardShade, function()
		actionRemote:FireServer("claimQuest", quest.id)
	end)
	row.card.Name = "Quest"
	row.title.Text = string.format(definition.text, definition.goal)
	row.detail:Destroy()
	local track = Ui.frame({
		Position = UDim2.fromOffset(92, 52),
		Size = UDim2.new(1, -262, 0, 20),
		BackgroundColor3 = Ui.Colors.CardShade,
		Parent = row.card,
	}, { Ui.corner(10) })
	local fill = Ui.frame({
		BackgroundColor3 = Ui.Colors.Green,
		Parent = track,
	}, { Ui.corner(10), Ui.shine() })
	return { row = row, fill = fill, id = quest.id }
end

local function updateQuestRow(entry: QuestRow, quest: any, income: number)
	local goal = (Config.Quests :: any)[quest.id].goal
	entry.fill.Size = UDim2.fromScale(quest.progress / goal, 1)
	local reward = Format.cash(Rewards.amount(Config.QuestReward, income))
	if quest.claimed then
		Rows.setButton(entry.row.button, "DONE", Ui.Colors.Gold)
	elseif Rewards.isDone(quest) then
		Rows.setButton(entry.row.button, "+" .. reward, Ui.Colors.Green)
	else
		Rows.setButton(entry.row.button, `{quest.progress}/{goal}`, Ui.Colors.Grey)
	end
end

function DailyPanel.build()
	local window = Windows.create("Daily", "DAILY GIFTS", "gift", Ui.Colors.Gold)
	Rows.addList(window.body)
	local questHeight = Config.QuestsPerDay * (Rows.Height + Rows.Gap)
	Windows.setContentHeight(window, GIFT_HEIGHT + questHeight)
	local updateGift = buildGiftCard(window.body)
	local rows: { QuestRow } = {}
	window.update = function(state)
		updateGift(state)
		for index, quest in state.quests do
			local entry = rows[index]
			-- A new day brings other quests.
			if entry and entry.id ~= quest.id then
				entry.row.card:Destroy()
				entry = nil :: any
			end
			if not entry then
				entry = createQuestRow(window.body, 1 + index, quest)
				rows[index] = entry
			end
			updateQuestRow(entry, quest, state.income)
		end
	end
end

return DailyPanel
