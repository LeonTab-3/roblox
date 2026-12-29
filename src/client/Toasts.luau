--!strict
-- Short messages that slide in under the wake meter, and the big zone name when you enter one.

local Hud = require(script.Parent.Hud)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

local MAX_TOASTS = 4
local OPEN_TOASTS = 2
local TOAST_SECONDS = 4
local BANNER_SECONDS = 1.8

local TONES = {
	good = Ui.Colors.Green,
	bad = Ui.Colors.Red,
	info = Ui.Colors.Blue,
	epic = Ui.Colors.Purple,
}

local Toasts = {}

local list = Ui.frame({
	Name = "Toasts",
	AnchorPoint = Vector2.new(0.5, 0),
	Size = UDim2.fromOffset(440, 200),
	BackgroundTransparency = 1,
	ZIndex = 12, -- above open windows, so "Not enough cash" is readable
	Parent = Hud.gui,
})
local layout: UIListLayout = Ui.make("UIListLayout", {
	Padding = UDim.new(0, 4),
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = list,
})
local count = 0
local active: { Frame } = {} -- newest first

local function remove(toast: Frame)
	local index = table.find(active, toast)
	if index then
		table.remove(active, index)
		toast:Destroy()
	end
end

function Toasts.show(notice: { text: string, tone: string, sound: string? })
	count += 1
	local toast = Ui.frame({
		Name = "Toast",
		LayoutOrder = -count, -- newest on top
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = Ui.Colors.Window,
		Parent = list,
	}, { Ui.corner(18), Ui.edge(0.2, Ui.Colors.White) })
	Ui.shadow(toast, 12, 0.65)
	Ui.frame({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.new(0, 6, 1, -16),
		BackgroundColor3 = TONES[notice.tone] or Ui.Colors.Blue,
		Parent = toast,
	}, { Ui.corner(3) })
	Ui.text({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -32, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
		Text = notice.text,
		Parent = toast,
	})
	Ui.pop(toast, 0.6)
	if notice.sound then
		Sounds.play(notice.sound)
	end
	table.insert(active, 1, toast)
	if #active > MAX_TOASTS then
		remove(active[#active])
	end
	task.delay(TOAST_SECONDS, function()
		if table.find(active, toast) then
			Ui.tween(Ui.scaleOf(toast), 0.2, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			task.delay(0.2, remove, toast)
		end
	end)
end

-- Banner -----------------------------------------------------------------------------------

local banner = Ui.label({
	Name = "Banner",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.34),
	Size = UDim2.fromOffset(560, 64),
	TextTransparency = 1,
	ZIndex = 11,
	Parent = Hud.gui,
}, 2.5)
local bannerStroke = banner:FindFirstChildOfClass("UIStroke") :: UIStroke
bannerStroke.Transparency = 1
local bannerCount = 0

function Toasts.banner(text: string, color: Color3)
	bannerCount += 1
	local mine = bannerCount
	banner.Text = text
	banner.TextColor3 = color
	banner.TextTransparency = 0
	bannerStroke.Transparency = 0
	local scale = Ui.scaleOf(banner)
	scale.Scale = 0.5 * Hud.viewportScale()
	Ui.tween(scale, 0.4, { Scale = Hud.viewportScale() }, Enum.EasingStyle.Back)
	task.delay(BANNER_SECONDS, function()
		if mine == bannerCount then
			Ui.tween(banner, 0.4, { TextTransparency = 1 })
			Ui.tween(bannerStroke, 0.4, { Transparency = 1 })
		end
	end)
end

function Toasts.step()
	local scale = Hud.viewportScale()
	-- With a window open they move to the lower edge, below it.
	local isOpen = Windows.isOpen()
	list.AnchorPoint = Vector2.new(0.5, if isOpen then 1 else 0)
	list.Position = if isOpen then UDim2.new(0.5, 0, 1, -2) else UDim2.new(0.5, 0, 0, Hud.toastTop())
	layout.VerticalAlignment = if isOpen then Enum.VerticalAlignment.Bottom else Enum.VerticalAlignment.Top
	-- Below a window there is only room for the two newest.
	for index, toast in active do
		toast.Visible = not isOpen or index <= OPEN_TOASTS
	end
	Ui.scaleOf(list).Scale = scale
end

return Toasts
