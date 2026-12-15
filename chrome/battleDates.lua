local _, ns = ...
local C = ns.constants

ns.battleDates = {}
local battleDates = ns.battleDates

-- NA schedules (Squirt Calendar / Wowhead Pet Battle Bonus event=565).
-- Squirt: garrison Menagerie trainer rotation (~15 days).
-- Bonus: Sign of the Critter week (~every 7 weeks).
-- Super Squirt: days that appear in both lists.
local SQUIRT_SEED = {
	"2026-01-02", "2026-01-17", "2026-02-01", "2026-03-03", "2026-03-18",
	"2026-04-17", "2026-05-02", "2026-05-17", "2026-06-01", "2026-06-16",
	"2026-07-01", "2026-07-16", "2026-07-31", "2026-08-15", "2026-09-14",
	"2026-09-29", "2026-10-29", "2026-11-13", "2026-11-28", "2026-12-13",
	"2026-12-28",
}

-- Wowhead current window is Dec 1–8 2026; earlier weeks match Squirt Calendar.
local BONUS_WEEK_STARTS = {
	"2026-02-10", "2026-03-31", "2026-05-19", "2026-07-07",
	"2026-08-25", "2026-10-13", "2026-12-01",
}

-- EU Squirt days from the published "Super Squirt Day" spreadsheet,
-- Squirt (EU) sheet, created by ZeShmoutt and updated by EvilOverlord1989
-- (last update 2026-02-15, WoW v12.0.1.65893):
-- https://docs.google.com/spreadsheets/d/e/2PACX-1vTsSW0wyFbgVlloZu5_lFMg--auVNlqxsNBOxm0Eq-xowjXoOqYTgdVv2V-iV80nGbaibz-x2sKqsE4/pubhtml
-- Cross-checked against Xu-Fu's Pet Guides weekly notes, which name the EU
-- garrison dates 11 January, 26 January, 26 April, 8 September, 22 November,
-- and 7 December 2026, plus 22 December 2026 as the next EU Squirt day:
-- https://www.wow-petguide.com/News/590
-- https://www.wow-petguide.com/News/592
-- https://www.wow-petguide.com/News/605
-- https://www.wow-petguide.com/News/620
-- Super Squirt is not stored here; it is the overlap of these days with the
-- EU bonus days, the same way the NA tables are built.
local EU_SQUIRT_SEED = {
	"2026-01-11", "2026-01-26", "2026-02-10", "2026-02-25", "2026-03-12",
	"2026-03-27", "2026-04-11", "2026-04-26", "2026-05-11", "2026-05-26",
	"2026-06-10", "2026-06-25", "2026-07-10", "2026-07-25", "2026-08-09",
	"2026-08-24", "2026-09-08", "2026-09-23", "2026-10-08", "2026-10-23",
	"2026-11-07", "2026-11-22", "2026-12-07", "2026-12-22",
}

-- EU Pet Battle Bonus week starts, taken from regional listings rather than
-- by shifting the NA starts.
-- 2026-02-11 and 2026-04-01: Darmory occurrence list for event 599, which
-- records Wednesday starts (EU reset day). Event 565 on the same site records
-- the Tuesday NA starts.
-- https://www.darmory.com/events/599-pet-battle-bonus-event
-- 2026-02-11: noob-club.ru weekly events for 11-17 February 2026 list the
-- pet battle bonus as that week's additional event.
-- https://www.noob-club.ru/index.php?topic=106678.0
-- 2026-04-01: noob-club.ru weekly events for 1-7 April 2026.
-- https://www.noob-club.ru/index.php?topic=107699.0
-- 2026-05-20: noob-club.ru weekly events for 20-26 May 2026, including
-- Super Squirt on 26 May.
-- https://www.noob-club.ru/index.php?topic=108670.0
-- 2026-07-08: WowDB world event 599 listed start 07/08/2026 06:00 AM and
-- end 07/15/2026 05:00 AM.
-- https://www.wowdb.com/world-events/599-pet-battle-bonus-event
-- 2026-08-26: no separate regional listing of this start was found. It is
-- the week between the verified 8 July and 14 October starts. It is omitted
-- here so the seed stays limited to published starts. Later weeks are still
-- projected from the last seed by the same 49-day step used for NA.
-- 2026-10-14: Kluntjewalker EU calendar from the in-game calendar for
-- European realms, week of 14.10.2026, "Schlachtfelder und Haustierkämpfe";
-- the KW 42 report dates that window 14 October 06:00 through 21 October
-- 05:00. Also noob-club.ru weekly events for 14-20 October 2026, and WowDB
-- event 599 start 10/14/2026 06:00 AM through 10/21/2026 05:00 AM.
-- https://kluntjewalker.de/anleitungen/wow-events-kalender/
-- https://kluntjewalker.de/wochenbericht/wochenbericht-kw42-2026/
-- https://www.noob-club.ru/index.php?topic=111533.0
-- 2026-12-02: the same EU calendar's client 12.1.0 listing named
-- "Schlachtfelder und Haustierkämpfe" from 2 December 2026 (noted in the
-- 2 December 2026 correction on that page). thewowdb records the client
-- holiday window as Dec 2 05:00 to Dec 9 04:00. Xu-Fu's 1 December note
-- places EU Super Squirt on 7 December during that bonus week, and
-- goldgoblin.net records EU Super Spatz on 7 December 2026 while the pet
-- battle bonus was active.
-- https://thewowdb.com/guides/this-week/
-- https://www.wow-petguide.com/
-- https://www.goldgoblin.net/super-spatz-tag-strategie-tipps-4-2/
local EU_BONUS_WEEK_STARTS = {
	"2026-02-11", "2026-04-01", "2026-05-20", "2026-07-08",
	"2026-10-14", "2026-12-02",
}

local MONTH_NAMES = {
	"January", "February", "March", "April", "May", "June",
	"July", "August", "September", "October", "November", "December",
}

local UNAVAILABLE_TEXT = "Dates are unavailable for this region."

local popup
local toastFrame
local SQUIRT_DAYS
local SUPER_SQUIRT_DAYS
local PET_BATTLE_BONUS_DAYS
local tablesAvailable = false
local builtRegion

local function dateStringToEpoch(dateStr)
	local year, month, day = dateStr:match("^(%d+)%-(%d+)%-(%d+)$")
	year, month, day = tonumber(year), tonumber(month), tonumber(day)
	if not year then
		return 0
	end
	local a = math.floor((14 - month) / 12)
	local y = year + 4800 - a
	local m = month + 12 * a - 3
	local jd = day + math.floor((153 * m + 2) / 5) + 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) - 32045
	return (jd - 2440588) * 86400
end

local function epochToDateString(epoch)
	return date("!%Y-%m-%d", epoch)
end

local function addDays(dateStr, days)
	return epochToDateString(dateStringToEpoch(dateStr) + (days * 86400))
end

local function formatDateString(dateStr)
	local year, month, day = dateStr:match("^(%d+)%-(%d+)%-(%d+)$")
	year, month, day = tonumber(year), tonumber(month), tonumber(day)
	if not year then
		return dateStr
	end
	return string.format("%s %d, %d", MONTH_NAMES[month] or "?", day, year)
end

local function getServerDateString()
	if C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime then
		local t = C_DateAndTime.GetCurrentCalendarTime()
		if t and t.year and t.month and t.monthDay then
			return string.format("%04d-%02d-%02d", t.year, t.month, t.monthDay)
		end
	end
	return date("%Y-%m-%d")
end

-- Prefer the logged-in game account region, then the portal region.
local function detectRegionID()
	if C_BattleNet and C_BattleNet.GetGameAccountInfoByGUID and UnitGUID then
		local guid = UnitGUID("player")
		if guid then
			local ok, info = pcall(C_BattleNet.GetGameAccountInfoByGUID, guid)
			if ok and type(info) == "table" and info.regionID ~= nil then
				return tonumber(info.regionID)
			end
		end
	end
	if GetCurrentRegion then
		local ok, region = pcall(GetCurrentRegion)
		if ok and region ~= nil then
			return tonumber(region)
		end
	end
	return nil
end

local function buildDateTables(squirtSeed, bonusWeekStarts)
	-- Extend Squirt ~15 days out for another year past the seed list.
	local squirt = {}
	local seen = {}
	for i = 1, #squirtSeed do
		local d = squirtSeed[i]
		if not seen[d] then
			seen[d] = true
			squirt[#squirt + 1] = d
		end
	end
	local cursor = squirtSeed[#squirtSeed]
	for _ = 1, 30 do
		cursor = addDays(cursor, 15)
		if not seen[cursor] then
			seen[cursor] = true
			squirt[#squirt + 1] = cursor
		end
	end
	table.sort(squirt)

	-- Bonus weeks: 7 calendar days from each start; project forward ~7 weeks cadence.
	local bonusStarts = {}
	for i = 1, #bonusWeekStarts do
		bonusStarts[#bonusStarts + 1] = bonusWeekStarts[i]
	end
	cursor = bonusWeekStarts[#bonusWeekStarts]
	for _ = 1, 12 do
		cursor = addDays(cursor, 49) -- ~7-week holiday rotation
		bonusStarts[#bonusStarts + 1] = cursor
	end

	local bonus = {}
	local bonusSeen = {}
	for i = 1, #bonusStarts do
		for offset = 0, 6 do
			local d = addDays(bonusStarts[i], offset)
			if not bonusSeen[d] then
				bonusSeen[d] = true
				bonus[#bonus + 1] = d
			end
		end
	end
	table.sort(bonus)

	local squirtSet = {}
	for i = 1, #squirt do
		squirtSet[squirt[i]] = true
	end
	local superList = {}
	for i = 1, #bonus do
		if squirtSet[bonus[i]] then
			superList[#superList + 1] = bonus[i]
		end
	end

	return squirt, superList, bonus
end

-- Region 1 keeps the NA tables. Region 3 uses the EU tables.
-- Korea and Taiwan (2 and 4) have no verified Squirt and bonus lists here.
-- China, PTR, unknown ids, and a failed lookup stay unavailable.
local function ensureRegionalTables()
	local region = detectRegionID()
	if region == builtRegion and (tablesAvailable or region ~= nil) then
		return tablesAvailable
	end
	builtRegion = region
	if region == 1 then
		SQUIRT_DAYS, SUPER_SQUIRT_DAYS, PET_BATTLE_BONUS_DAYS = buildDateTables(SQUIRT_SEED, BONUS_WEEK_STARTS)
		tablesAvailable = true
	elseif region == 3 then
		SQUIRT_DAYS, SUPER_SQUIRT_DAYS, PET_BATTLE_BONUS_DAYS = buildDateTables(EU_SQUIRT_SEED, EU_BONUS_WEEK_STARTS)
		tablesAvailable = true
	else
		SQUIRT_DAYS, SUPER_SQUIRT_DAYS, PET_BATTLE_BONUS_DAYS = nil, nil, nil
		tablesAvailable = false
	end
	return tablesAvailable
end

local function nextEvent(dateList)
	local today = getServerDateString()
	local todayEpoch = dateStringToEpoch(today)
	for i = 1, #dateList do
		local dateStr = dateList[i]
		if dateStr == today then
			return "Today!", formatDateString(dateStr), true
		end
		local epoch = dateStringToEpoch(dateStr)
		if epoch > todayEpoch then
			local days = math.floor((epoch - todayEpoch) / 86400 + 0.5)
			return tostring(days), formatDateString(dateStr), false
		end
	end
	return "—", "No upcoming dates", false
end

function battleDates:GetSummaries()
	local today = getServerDateString()
	if not ensureRegionalTables() then
		return {
			unavailable = true,
			squirt = { days = "—", date = UNAVAILABLE_TEXT, isToday = false },
			superSquirt = { days = "—", date = UNAVAILABLE_TEXT, isToday = false },
			bonus = { days = "—", date = UNAVAILABLE_TEXT, isToday = false },
			today = today,
		}
	end
	local squirtDays, squirtDate, squirtToday = nextEvent(SQUIRT_DAYS)
	local superDays, superDate, superToday = nextEvent(SUPER_SQUIRT_DAYS)
	local bonusDays, bonusDate, bonusToday = nextEvent(PET_BATTLE_BONUS_DAYS)
	return {
		squirt = { days = squirtDays, date = squirtDate, isToday = squirtToday },
		superSquirt = { days = superDays, date = superDate, isToday = superToday },
		bonus = { days = bonusDays, date = bonusDate, isToday = bonusToday },
		today = today,
	}
end

local function lineText(label, info)
	if info.days == "Today!" then
		return string.format("%s: |cff00ff00Today!|r  (%s)", label, info.date)
	end
	if info.days == "—" then
		return string.format("%s: |cffaaaaaa%s|r", label, info.date)
	end
	local dayWord = (info.days == "1") and "day" or "days"
	return string.format("%s: |cffffffff%s %s|r  (%s)", label, info.days, dayWord, info.date)
end

local function makeNotifyCheckbox(parent, settingKey)
	local btn = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	btn:SetSize(20, 20)
	btn:SetChecked(ns.settings[settingKey] and true or false)
	local text = btn.Text or btn.text
	if text then
		text:SetText("")
		text:Hide()
	end
	btn:SetScript("OnClick", function(self)
		ns.settings[settingKey] = self:GetChecked() and true or false
	end)
	btn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Notify on login", 1, 1, 1)
		GameTooltip:AddLine("Show a toast when you log in on a day this event is available.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", GameTooltip_Hide)
	return btn
end

function battleDates:RefreshPopup()
	if not popup then
		return
	end
	local summary = self:GetSummaries()
	if summary.unavailable then
		popup.Squirt:SetText(UNAVAILABLE_TEXT)
		popup.SuperSquirt:SetText("")
		popup.Bonus:SetText("")
	else
		popup.Squirt:SetText(lineText("Squirt Day", summary.squirt))
		popup.SuperSquirt:SetText(lineText("Super Squirt Day", summary.superSquirt))
		popup.Bonus:SetText(lineText("Pet Battle Bonus", summary.bonus))
	end
	local y, m, d = summary.today:match("^(%d+)%-(%d+)%-(%d+)$")
	popup.Today:SetText(string.format(
		"Today: %s %s, %s",
		MONTH_NAMES[tonumber(m)] or "?",
		tonumber(d) or "?",
		y or "?"
	))
	if popup.NotifySquirt then
		popup.NotifySquirt:SetChecked(ns.settings.notifySquirtDay and true or false)
		popup.NotifySuper:SetChecked(ns.settings.notifySuperSquirtDay and true or false)
		popup.NotifyBonus:SetChecked(ns.settings.notifyPetBattleBonus and true or false)
	end
end

function battleDates:EnsurePopup()
	if popup then
		return popup
	end

	popup = CreateFrame("Frame", "FightClubBattleDatesPopup", UIParent, "BackdropTemplate")
	-- Width hugs the longest event line so left/right margins stay similar.
	popup:SetSize(340, 132)
	popup:SetPoint("CENTER")
	popup:SetFrameStrata("FULLSCREEN_DIALOG")
	popup:SetToplevel(true)
	popup:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true,
		tileSize = 32,
		edgeSize = 32,
		insets = { left = 8, right = 8, top = 8, bottom = 8 },
	})
	popup:SetBackdropColor(0, 0, 0, 0.95)
	popup:EnableMouse(true)
	popup:SetMovable(true)
	popup:RegisterForDrag("LeftButton")
	popup:SetScript("OnDragStart", popup.StartMoving)
	popup:SetScript("OnDragStop", popup.StopMovingOrSizing)
	popup:Hide()
	tinsert(UISpecialFrames, "FightClubBattleDatesPopup")

	popup.Title = popup:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	popup.Title:SetPoint("TOP", 0, -12)
	popup.Title:SetText("Battle Dates")

	popup.Today = popup:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	popup.Today:SetPoint("TOP", popup.Title, "BOTTOM", 0, -6)

	popup.NotifySquirt = makeNotifyCheckbox(popup, "notifySquirtDay")
	popup.NotifySuper = makeNotifyCheckbox(popup, "notifySuperSquirtDay")
	popup.NotifyBonus = makeNotifyCheckbox(popup, "notifyPetBattleBonus")

	-- Equal side insets; checkbox left of each line.
	local sidePad = 20
	popup.NotifySquirt:SetPoint("TOPLEFT", sidePad, -50)
	popup.NotifySuper:SetPoint("TOPLEFT", popup.NotifySquirt, "BOTTOMLEFT", 0, -2)
	popup.NotifyBonus:SetPoint("TOPLEFT", popup.NotifySuper, "BOTTOMLEFT", 0, -2)

	popup.Squirt = popup:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	popup.Squirt:SetPoint("LEFT", popup.NotifySquirt, "RIGHT", 4, 1)
	popup.Squirt:SetPoint("RIGHT", -sidePad, 0)
	popup.Squirt:SetJustifyH("LEFT")

	popup.SuperSquirt = popup:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	popup.SuperSquirt:SetPoint("LEFT", popup.NotifySuper, "RIGHT", 4, 1)
	popup.SuperSquirt:SetPoint("RIGHT", -sidePad, 0)
	popup.SuperSquirt:SetJustifyH("LEFT")

	popup.Bonus = popup:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	popup.Bonus:SetPoint("LEFT", popup.NotifyBonus, "RIGHT", 4, 1)
	popup.Bonus:SetPoint("RIGHT", -sidePad, 0)
	popup.Bonus:SetJustifyH("LEFT")

	popup.Close = CreateFrame("Button", nil, popup, "UIPanelCloseButton")
	popup.Close:SetPoint("TOPRIGHT", -2, -2)

	return popup
end

function battleDates:TogglePopup()
	local frame = self:EnsurePopup()
	if frame:IsShown() then
		frame:Hide()
		return
	end
	self:RefreshPopup()
	frame:Show()
	frame:Raise()
end

local function ensureToast()
	if toastFrame then
		return toastFrame
	end

	-- RareScanner-style complete toast: parchment fill + tooltip border (not cropped alert art).
	toastFrame = CreateFrame("Button", "FightClubBattleDatesToast", UIParent, "BackdropTemplate")
	toastFrame:SetSize(260, 58)
	toastFrame:SetPoint("TOP", 0, -160)
	toastFrame:SetFrameStrata("DIALOG")
	toastFrame:SetClampedToScreen(true)
	toastFrame:RegisterForClicks("LeftButtonUp")
	toastFrame:Hide()

	toastFrame:SetNormalTexture([[Interface\AchievementFrame\UI-Achievement-Parchment-Horizontal-Desaturated]])
	local parchment = toastFrame:GetNormalTexture()
	parchment:SetDrawLayer("BACKGROUND")
	parchment:ClearAllPoints()
	parchment:SetPoint("BOTTOMLEFT", 3, 3)
	parchment:SetPoint("TOPRIGHT", -3, -3)
	parchment:SetTexCoord(0, 1, 0, 0.25)

	toastFrame:SetBackdrop({
		tile = true,
		edgeSize = 16,
		edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
	})
	toastFrame:SetBackdropBorderColor(0, 0, 0)

	local titleBar = toastFrame:CreateTexture(nil, "BORDER")
	titleBar:SetTexture([[Interface\AchievementFrame\UI-Achievement-RecentHeader]])
	titleBar:SetPoint("TOPLEFT", 8, -8)
	titleBar:SetPoint("TOPRIGHT", -8, -8)
	titleBar:SetHeight(12)
	titleBar:SetTexCoord(0, 1, 0, 1)
	titleBar:SetAlpha(0.85)

	toastFrame.Title = toastFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	toastFrame.Title:SetPoint("TOPLEFT", titleBar, "TOPLEFT", 0, 1)
	toastFrame.Title:SetPoint("RIGHT", titleBar, "RIGHT", 0, 0)
	toastFrame.Title:SetJustifyH("CENTER")
	toastFrame.Title:SetTextColor(1, 1, 1, 1)
	toastFrame.Title:SetText("Battle Dates")

	toastFrame.Body = toastFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	toastFrame.Body:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", 0, -6)
	toastFrame.Body:SetPoint("RIGHT", -28, 0)
	toastFrame.Body:SetJustifyH("CENTER")

	toastFrame.Hint = toastFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	toastFrame.Hint:SetPoint("BOTTOM", 0, 8)
	toastFrame.Hint:SetText("Click to open")

	-- Calendar icon sits above the frame (same pop-out idea as RareScanner's model).
	toastFrame.Icon = toastFrame:CreateTexture(nil, "OVERLAY")
	toastFrame.Icon:SetSize(36, 36)
	toastFrame.Icon:SetPoint("BOTTOM", toastFrame, "TOP", 0, -6)
	toastFrame.Icon:SetTexture("Interface\\Calendar\\UI-Calendar-Button")
	toastFrame.Icon:SetTexCoord(0.0, 0.390625, 0.0, 0.78125)

	toastFrame.Close = CreateFrame("Button", nil, toastFrame, "UIPanelCloseButton")
	toastFrame.Close:SetSize(16, 16)
	toastFrame.Close:SetPoint("BOTTOMRIGHT", -3, 3)
	toastFrame.Close:SetScript("OnClick", function()
		toastFrame:Hide()
	end)

	toastFrame:SetScript("OnEnter", function(self)
		self:SetBackdropBorderColor(0.9, 0.9, 0.9)
	end)
	toastFrame:SetScript("OnLeave", function(self)
		self:SetBackdropBorderColor(0, 0, 0)
	end)
	toastFrame:SetScript("OnClick", function(self)
		self:Hide()
		battleDates:TogglePopup()
	end)

	return toastFrame
end

local TOAST_SOUND = "Interface\\AddOns\\FightClub\\media\\achievementsound.ogg"

function battleDates:ShowToast(message)
	local toast = ensureToast()
	toast.Body:SetText(message)
	toast:Show()
	toast:SetAlpha(1)
	PlaySoundFile(TOAST_SOUND, "Master")
	if toast.fade then
		toast.fade:Cancel()
	end
	toast.fade = C_Timer.NewTimer(10, function()
		if toast:IsShown() then
			UIFrameFadeOut(toast, 1.2, 1, 0)
			C_Timer.After(1.3, function()
				toast:Hide()
				toast:SetAlpha(1)
			end)
		end
	end)
end

function battleDates:CheckLoginToasts()
	local summary = self:GetSummaries()
	if summary.unavailable then
		return
	end
	local messages = {}
	if ns.settings.notifySquirtDay and summary.squirt.isToday then
		messages[#messages + 1] = "Squirt Day is available today!"
	end
	if ns.settings.notifySuperSquirtDay and summary.superSquirt.isToday then
		messages[#messages + 1] = "Super Squirt Day is available today!"
	end
	if ns.settings.notifyPetBattleBonus and summary.bonus.isToday then
		messages[#messages + 1] = "Pet Battle Bonus is active today!"
	end
	if #messages == 0 then
		return
	end
	-- Stagger slightly so multiple toasts don't fully overlap.
	for i, msg in ipairs(messages) do
		C_Timer.After(1.5 + (i - 1) * 1.2, function()
			battleDates:ShowToast(msg)
		end)
	end
end

ns.events:Register(battleDates, "FIGHTCLUB_READY", function(self)
	C_Timer.After(2, function()
		self:CheckLoginToasts()
	end)
end)
