JaxPartyCastBars = LibStub("AceAddon-3.0"):NewAddon("JaxPartyCastBars", "AceEvent-3.0", "AceHook-3.0", "AceConsole-3.0")

local defaults = {
	profile = {
		offsetY = 0,
		offsetX = 210,
		scale = 0.7,
		attachPointBar = "CENTER",
		attachPointFrame = "CENTER",
		selfCasts = false,
	}
}

function JaxPartyCastBars:OnInitialize()
	JaxPartyCastBars.db = LibStub("AceDB-3.0"):New("jpcbDB", defaults, true)
	self:SetupOptions()
end

local JPC = CreateFrame("Frame", "JPC", UIParent)
local GetNumPartyMembers = GetNumGroupMembers
local usingRaidFrames = tonumber(GetCVar("useCompactPartyFrames"))
local spellBars = {}
local InArena = function() return (select(2, IsInInstance()) == "arena") end
local IsSolo, GetSoloRaidFrame, SetCastBarUnit, HideNativeCastBar, RestoreNativeCastBar

local function HookSortFunction()
	if CompactRaidFrameContainer_SetFlowSortFunction and not JPC.sortHooked then
		JPC.sortHooked = true
		hooksecurefunc("CompactRaidFrameContainer_SetFlowSortFunction", function()
			JPC:UpdateBars()
		end)
	end
end

function JPC:UpdateBars()
	-- UpdateBars can be called by QbUI-JaxPartyCastbars or hooks before
	-- JPC_OnLoad has created the cast bars; wait for the first initialization.
	if not spellBars[1] then
		return
	end
	local raidFramesOn = tonumber(GetCVar("useCompactPartyFrames"))
	for k, sp in ipairs(spellBars) do
		sp:SetScale(JaxPartyCastBars.db.profile.scale)
	end

	-- Test mode: show a fake cast bar on the solo SRF/compact party frame.
	if JPC.testMode then
		local spellbar = spellBars[1]
		local frame = GetSoloRaidFrame() or UIParent
		HideNativeCastBar(frame)
		SetCastBarUnit(spellbar, "player")
		spellbar:SetParent(frame)
		spellbar:ClearAllPoints()
		spellbar:SetPoint(
			JaxPartyCastBars.db.profile.attachPointFrame,
			frame,
			JaxPartyCastBars.db.profile.attachPointBar,
			JaxPartyCastBars.db.profile.offsetX,
			JaxPartyCastBars.db.profile.offsetY)
		spellbar.Icon:SetTexture(GetSpellTexture(116))
		if spellbar.Text then spellbar.Text:SetText("Test Cast") end
		spellbar:SetMinMaxValues(0, 1)
		spellbar:SetValue(0.5)
		spellbar:Show()
		spellbar:SetAlpha(1)
		for i = 2, 5 do spellBars[i]:Hide() end
		return
	end

	-- Solo mode: use the player unit on the solo SRF/compact frame. Unlike
	-- test mode, don't force the bar visible; the cast events handle that.
	if IsSolo() then
		if not JaxPartyCastBars.db.profile.selfCasts then
			RestoreNativeCastBar(GetSoloRaidFrame())
			spellBars[1]:Hide()
			SetCastBarUnit(spellBars[1], "party1")
			for i = 2, 5 do spellBars[i]:Hide() end
			return
		end

		local frame = GetSoloRaidFrame()
		if frame then
			local spellbar = spellBars[1]
			HideNativeCastBar(frame)
			SetCastBarUnit(spellbar, "player")
			spellbar:SetParent(frame)
			spellbar:ClearAllPoints()
			spellbar:SetPoint(
				JaxPartyCastBars.db.profile.attachPointFrame,
				frame,
				JaxPartyCastBars.db.profile.attachPointBar,
				JaxPartyCastBars.db.profile.offsetX,
				JaxPartyCastBars.db.profile.offsetY)
			for i = 2, 5 do spellBars[i]:Hide() end
			return
		end
	end

	for k, sp in ipairs(spellBars) do
		if (GetNumPartyMembers() > k) then
			-- Bar 1 may have been switched to "player" while solo.
			SetCastBarUnit(sp, "party"..k)
			sp:ClearAllPoints()
			if (raidFramesOn == 1) or (UnitInRaid("player") and not InArena()) then
				local keepGroups = CompactRaidFrameManager_GetSetting and CompactRaidFrameManager_GetSetting("KeepGroupsTogether")
				for g = 1, GetNumPartyMembers(), 1 do
					local raidFrame = nil
					if keepGroups then
						if UnitInRaid("player") then
							raidFrame = _G["CompactRaidGroup1Member"..g]
						else
							raidFrame = _G["CompactPartyFrameMember"..g]
						end
					else
						raidFrame = _G["CompactRaidFrame"..g]
					end
					if raidFrame and raidFrame.unit and UnitIsUnit(raidFrame.unit, "party"..k) then
						sp:SetParent(raidFrame)
						sp:SetPoint(JaxPartyCastBars.db.profile.attachPointFrame, raidFrame, JaxPartyCastBars.db.profile.attachPointBar, JaxPartyCastBars.db.profile.offsetX, JaxPartyCastBars.db.profile.offsetY)
					end
				end
			else
				local partyFrame = _G["PartyMemberFrame"..k]
				if partyFrame and partyFrame.unit and UnitIsUnit(partyFrame.unit, "party"..k) then
					sp:SetParent(partyFrame)
					sp:SetPoint(JaxPartyCastBars.db.profile.attachPointFrame, partyFrame, JaxPartyCastBars.db.profile.attachPointBar, JaxPartyCastBars.db.profile.offsetX, JaxPartyCastBars.db.profile.offsetY)
				end
			end
		else
			sp:Hide()
		end
	end
end

function JPC:GROUP_ROSTER_UPDATE()
	JPC:UpdateBars()
end

function JPC:PLAYER_ENTERING_WORLD()
	HookSortFunction()
	C_Timer.After(1, function()
		JPC:UpdateBars()
	end)
end

function JPC:ADDON_LOADED(addonName)
	if addonName == "Blizzard_CompactRaidFrames" then
		HookSortFunction()
		JPC:UpdateBars()
	end
end

local updateElapsed = 0
local function JPC_OnUpdate(self, elapsed)
	updateElapsed = updateElapsed + (elapsed or 0)
	if updateElapsed < 1 then
		return
	end
	updateElapsed = 0

	if usingRaidFrames ~= tonumber(GetCVar("useCompactPartyFrames")) then
		usingRaidFrames = tonumber(GetCVar("useCompactPartyFrames"))
		self:UpdateBars()
	end
end

local function StyleCastBar(bar)
	-- SmallCastingBarFrameTemplate has a separate text-box strip above the
	-- actual bar. At this size it looks like two stacked bars, so use one
	-- clean background and put the spell name in the middle instead.
	if bar.TextBorder then
		bar.TextBorder:SetAlpha(0)
	end
	if bar.Background then
		bar.Background:SetTexture(0, 0, 0, 0.65)
	end
	if bar.Border then
		bar.Border:SetAlpha(0)
	end
	if bar.Spark and bar.Spark.SetAtlas then
		bar.Spark:SetAtlas("UI-CastingBar-Pip")
	end
	if bar.Flash and bar.Flash.SetAtlas then
		bar.Flash:SetAtlas("UI-CastingBar-Full-Glow-Standard")
	end
	if bar.SetStatusBarAtlas then
		bar:SetStatusBarAtlas("UI-CastingBar-Filling-Standard")
	end
	if bar.Text then
		bar.Text:ClearAllPoints()
		bar.Text:SetPoint("CENTER", bar, "CENTER", 0, 0)
		bar.Text:SetJustifyH("CENTER")
		bar.Text:SetJustifyV("MIDDLE")
	end
	if bar.Icon then
		bar.Icon:ClearAllPoints()
		bar.Icon:SetPoint("RIGHT", bar, "LEFT", -3, 0)
		bar.Icon:SetSize(20, 20)
	end
end

function HideNativeCastBar(frame)
	if not frame or not frame.castBar or frame.castBar == spellBars[1] then
		return
	end
	local native = frame.castBar
	native.jpcSuppressed = true
	native:Hide()
	if not native.jpcHooked then
		native.jpcHooked = true
		native:HookScript("OnShow", function(self)
			if self.jpcSuppressed then
				self:Hide()
			end
		end)
	end
end

function RestoreNativeCastBar(frame)
	if frame and frame.castBar then
		frame.castBar.jpcSuppressed = false
	end
end

function SetCastBarUnit(bar, unit)
	if bar.unit == unit then return end
	bar.unit = unit
	bar:UnregisterAllEvents()
	bar:RegisterUnitEvent("UNIT_SPELLCAST_START", unit)
	bar:RegisterUnitEvent("UNIT_SPELLCAST_STOP", unit)
	bar:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", unit)
end

function IsSolo()
	return not IsInGroup() and not IsInRaid()
end

function GetSoloRaidFrame()
	local frame = _G.CompactPartyFrameMember1
	if frame then return frame end
	return _G.PartyFrameMember1 or _G.PartyMemberFrame1
end

local function JPC_OnLoad(self)
	JPC.locked = true
	self:RegisterEvent("GROUP_ROSTER_UPDATE")
	self:RegisterEvent("ADDON_LOADED")
	self:RegisterEvent("PLAYER_ENTERING_WORLD")
	self:SetScript("OnEvent", function(self, event, ...) if self[event] then self[event](self, ...) end end)

	for i = 1, 5 do
		local spellbar = CreateFrame("StatusBar", "raid"..i.."SpellBar", UIParent, "SmallCastingBarFrameTemplate")
		StyleCastBar(spellbar)
		spellbar:SetScale(JaxPartyCastBars.db.profile.scale)
		SetCastBarUnit(spellbar, "party"..i)
		spellbar:Hide()
		spellBars[i] = spellbar
	end

	HookSortFunction()
	JPC:UpdateBars()
	self:SetScript("OnUpdate", JPC_OnUpdate)
end

function JPC_Unlock()
	JPC.locked = not JPC.locked
	JPC.testMode = not JPC.locked
	if JPC.testMode then
		JPC:UpdateBars()
	else
		for i = 1, 5 do
			spellBars[i]:Hide()
			spellBars[i]:SetAlpha(1)
		end
		SetCastBarUnit(spellBars[1], "party1")
		JPC:UpdateBars()
	end
end

JPC:RegisterEvent("VARIABLES_LOADED")
JPC:SetScript("OnEvent", JPC_OnLoad)

SLASH_JaxPartyCastbars1 = "/jpcb"
SLASH_JaxPartyCastbars2 = "/jaxpartycastbars"
SlashCmdList.JaxPartyCastbars = function(msg)
end
