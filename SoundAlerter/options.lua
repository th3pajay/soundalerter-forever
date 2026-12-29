local sadb
local AceConfigDialog = LibStub("AceConfigDialog-3.0")
local AceConfig = LibStub("AceConfig-3.0")
local SoundAlerter = SoundAlerter

local CONFIG = "SoundAlerter"
local DEFAULT_WIDTH, DEFAULT_HEIGHT = 940, 640
local built, restored = false, false

local function initOptions()
	if built then return end
	SoundAlerter:OnOptionsCreate()
	for _, v in SoundAlerter:IterateModules() do
		if type(v.OnOptionsCreate) == "function" then
			v:OnOptionsCreate()
		end
	end
	AceConfig:RegisterOptionsTable(CONFIG, SoundAlerter.options)
	built = true
end

local function windowStore()
	local global = SoundAlerter.db1 and SoundAlerter.db1.global
	if not global then return nil end
	global.optionsWindow = global.optionsWindow or {}
	return global.optionsWindow
end

local function restoreWindow()
	if restored then return end
	restored = true
	local status = AceConfigDialog:GetStatusTable(CONFIG)
	local store = windowStore()
	local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
	if not SA_OptionsNav.RestoreWindow(status, store, screenW, screenH) and not status.width then
		AceConfigDialog:SetDefaultSize(CONFIG, DEFAULT_WIDTH, DEFAULT_HEIGHT)
	end
end

local function onWindowHide()
	SA_OptionsNav.RememberPage(AceConfigDialog, sadb.ui)
	local store = windowStore()
	if store then SA_OptionsNav.SaveWindow(AceConfigDialog:GetStatusTable(CONFIG), store) end
end

function SoundAlerter:ShowConfig()
	initOptions()

    local widget = AceConfigDialog.OpenFrames[CONFIG]
    if widget and widget.frame and widget.frame:IsVisible() then
        widget:Hide()
    else
        SA_OptionsNav.RestorePage(AceConfigDialog, sadb.ui)
        restoreWindow()
	    AceConfigDialog:Open(CONFIG)
        local opened = AceConfigDialog.OpenFrames[CONFIG]
        if opened then
            pcall(SA_WindowSkin.Badge, opened)
            pcall(SA_WindowSkin.Chrome, opened)
        end
        if opened and sadb.flatWindow ~= false then pcall(SA_WindowSkin.Apply, opened) end
        if opened then pcall(SA_WindowSkin.Pages, opened) end
        if opened and opened.frame and not opened.frame.saRemembersPage then
            opened.frame.saRemembersPage = true
            opened.frame:HookScript("OnHide", onWindowHide)
        end
    end
end

function SoundAlerter:ShowStatisticsBG()
	local statistics = self:GetModule("Statistics", true)
	if statistics then statistics:SetSetting("overviewMode", "bg") end
	self:ShowConfigPage("Statistics")
end

function SoundAlerter:ShowConfigPage(page)
	initOptions()
	local widget = AceConfigDialog.OpenFrames[CONFIG]
	if not (widget and widget.frame and widget.frame:IsVisible()) then
		if sadb and sadb.ui then sadb.ui.lastPage = page end
		self:ShowConfig()
	end
	pcall(AceConfigDialog.SelectGroup, AceConfigDialog, CONFIG, page)
	local registry = LibStub("AceConfigRegistry-3.0", true)
	if registry then registry:NotifyChange(CONFIG) end
end

function SoundAlerter:OnOptionsProfileChanged()
	sadb = self.db1.profile
	sadb.custom = sadb.custom or {}
	sadb.proximityToasts = sadb.proximityToasts or {}
	sadb.ui = sadb.ui or {}
	sadb.ui.collapsed = sadb.ui.collapsed or {}
end

function SoundAlerter:AddModuleOptions()
	local entries = SA_Modules.Entries()
	for index = 1, #entries do
		local entry = entries[index]
		if entry.options then
			local page = self[entry.options](self)
			local spec = page.args and page.args.page and page.args.page.arg
			if type(spec) == "table" and spec.key ~= nil and spec.key ~= entry.key then
				error("the options page of " .. entry.key .. " uses the key '" .. tostring(spec.key) .. "'", 2)
			end
			self:AddOption(entry.key, page)
		end
	end
end

function SoundAlerter:OnOptionsCreate()
	sadb = self.db1.profile
	self:InvalidateTrackedAuraIDs()
	sadb.ui = sadb.ui or {}
	sadb.ui.collapsed = sadb.ui.collapsed or {}
	SA_OptionsRail.Store = function() return sadb.ui.collapsed end
	self:AddOption("profiles", self:BuildProfileOptions())
	self.options.args.profiles.order = -1

	self:AddOption('QuickStart', self:BuildQuickStartOptions())

	self:AddOption('General', self:BuildGeneralOptions())

	self:AddOption('ProximityAlerts', self:BuildProximityOptions())

	self:AddOption('BattlegroundAlerts', self:BuildFlagOptions())

	self:AddModuleOptions()

	self:AddOption('Spells', self:BuildVoiceAlertOptions())
	self:AddOption('FindSpell', self:BuildSpellFinderOptions())
	SA_OptionsNav.AddModules(SA_Modules.Entries())
	SA_OptionsNav.Layout(self.options)
end
