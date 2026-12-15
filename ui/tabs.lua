local _, ns = ...

local ui = ns.ui

local TAB_WIDTH = 84
local TAB_HEIGHT = 24
local TAB_GAP = 3

function ui:BuildTabs()
	local bar = self.frame.TabBar
	self.tabs = {}

	for index, panelID in ipairs(ns.panelOrder) do
		local tab = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
		tab:SetSize(TAB_WIDTH, TAB_HEIGHT)
		-- TabBar already clears the portrait; start flush on the left of the bar.
		tab:SetPoint("LEFT", bar, "LEFT", 4 + (index - 1) * (TAB_WIDTH + TAB_GAP), 0)
		tab:SetText(ns.panelTitles[panelID])
		tab.panelID = panelID
		tab:SetScript("OnClick", function(button)
			if ns.settings.minimized then
				ui:SetMinimized(false)
			end
			ui:SetPanel(button.panelID)
		end)
		self.tabs[panelID] = tab
	end
end

function ui:UpdateTabs()
	if not self.tabs then
		return
	end

	-- Never Disable() tabs: a disabled active tab looks stuck and blocks re-clicks.
	local current = ns.settings.currentPanel
	for panelID, tab in pairs(self.tabs) do
		if ns.ink and ns.ink.StylePillTab then
			ns.ink:StylePillTab(tab, panelID == current)
		elseif panelID == current then
			tab:SetAlpha(0.65)
		else
			tab:SetAlpha(1)
		end
	end
end
