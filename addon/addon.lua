---------------------------------------------------------------------------------
--
-- Prat - A framework for World of Warcraft chat modification
-- and a collection of modules which utilize the framework
--
-- Copyright (C) 2006-2020  Prat Development Team
--
-- This program is free software; you can redistribute it and/or
-- modify it under the terms of the GNU General Public License
-- as published by the Free Software Foundation; either version 2
-- of the License, or (at your option) any later version.
--
-- This program is distributed in the hope that it will be useful,
-- but WITHOUT ANY WARRANTY; without even the implied warranty of
-- MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
-- GNU General Public License for more details.
--
-- You should have received a copy of the GNU General Public License
-- along with this program; if not, write to:
--
-- Free Software Foundation, Inc.,
-- 51 Franklin Street, Fifth Floor,
-- Boston, MA  02110-1301, USA.
--
--
-------------------------------------------------------------------------------

local _, private = ...

Prat = private

--[[ BEGIN STANDARD HEADER ]] --

-- Imports
local LibStub = LibStub
local tonumber = tonumber
local tostring = tostring
local pairs = pairs
local ipairs = ipairs
local type = type
local Prat = Prat
local setmetatable, getmetatable = setmetatable, getmetatable
local strfind = strfind
local IsSecureCmd = IsSecureCmd
local wipe = table.wipe

local issecretvalue = issecretvalue or function() return false end

-- True if any argument is a secret value. A chat event can carry secrets in its
-- numeric arguments while the message text itself is readable.
local function AnySecretArg(...)
	for i = 1, select("#", ...) do
		if issecretvalue((select(i, ...))) then
			return true
		end
	end
	return false
end

--[[ END STANDARD HEADER ]] --

--@debug@
Prat.Version = "Prat |cff8080ff3.0|r (|cff8080ff" .. "DEBUG" .. "|r)"
--@end-debug@

--[===[@non-debug@
Prat.Version = "Prat |cff8080ff3.0|r (|cff8080ff".."@project-version@".."|r)"
--@end-non-debug@]===]

local am = {}
local om = getmetatable(Prat)
if om then
	for k, v in pairs(om) do
		am[k] = v
	end
end
am.__tostring = function()
	return "Prat |cff8080ff3.0|r"
end
setmetatable(Prat, am)

Prat.IsClassic = WOW_PROJECT_ID == (WOW_PROJECT_CLASSIC or 2)
Prat.IsRetail = WOW_PROJECT_ID == (WOW_PROJECT_MAINLINE or 1)
Prat.IsMop = WOW_PROJECT_ID == (WOW_PROJECT_MISTS_CLASSIC or 19)
Prat.IsForever = WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18)

Prat.IsModernAPI = Prat.IsRetail or Prat.IsForever

Prat.Frames = {
	["ChatFrame1"] = ChatFrame1,
	["ChatFrame2"] = ChatFrame2,
	["ChatFrame3"] = ChatFrame3,
	["ChatFrame4"] = ChatFrame4,
	["ChatFrame5"] = ChatFrame5,
	["ChatFrame6"] = ChatFrame6,
	["ChatFrame7"] = ChatFrame7,
	["ChatFrame8"] = ChatFrame8,
	["ChatFrame9"] = ChatFrame9,
	["ChatFrame10"] = ChatFrame10
}
Prat.HookedFrames = {}
Prat.ExternalFrames = {}

local builtinSounds = {
	["Bell"] = "Interface\\AddOns\\Prat-3.0\\sounds\\Bell.ogg",
	["Chime"] = "Interface\\AddOns\\Prat-3.0\\Sounds\\Chime.ogg",
	["Heart"] = "Interface\\AddOns\\Prat-3.0\\Sounds\\Heart.ogg",
	["IM"] = "Interface\\AddOns\\Prat-3.0\\Sounds\\IM.ogg",
	["Info"] = "Interface\\AddOns\\Prat-3.0\\Sounds\\Info.ogg",
	["Kachink"] = "Interface\\AddOns\\Prat-3.0\\Sounds\\Kachink.ogg",
	["popup"] = "Interface\\AddOns\\Prat-3.0\\Sounds\\Link.ogg",
	["Text1"] = "Interface\\AddOns\\Prat-3.0\\Sounds\\Text1.ogg",
	["Text2"] = "Interface\\AddOns\\Prat-3.0\\Sounds\\Text2.ogg",
	["Xylo"] = "Interface\\AddOns\\Prat-3.0\\Sounds\\Xylo.ogg",
}

-- Symbolic names for all the events which Prat uses
Prat.Events = {
	MODULE_ENABLED = "Prat_ModuleCreated",
	DISABLED = "Prat_Disabled",
	ENABLING = "Prat_Starting",
	ENABLED = "Prat_Ready",
	STARTUP = "Prat_Initialized",
	DEBUG_UPDATE = "Prat_DebugModeChanged",
	PRE_OUTBOUND = "Prat_PreOutboundChat",
	OUTBOUND = "Prat_OutboundChat",
	PRE_ADDMESSAGE = "Prat_PreAddMessage",
	POST_ADDMESSAGE = "Prat_PostAddMessage",
	POST_ADDMESSAGE_BLOCKED = "Prat_PostAddMessageBlocked",
	FRAME_MESSAGE = "Prat_FrameMessage",
	SECTIONS_UPDATED = "Prat_ChatSectionsUpdated",
	FRAMES_UPDATED = "Prat_FramesUpdated",
	FRAMES_REMOVED = "Prat_FramesRemoved",
}

Prat.EnableTasks = {}

local addon = LibStub("AceAddon-3.0"):NewAddon("Prat", "AceEvent-3.0", "AceConsole-3.0", "AceTimer-3.0", "AceHook-3.0")
Prat.Addon = addon

-- 2 = disabled, 3 = enabled
local defaults = {
	profile = {
		modules = {
			["Clear"] = 2,
			["AddonMsgs"] = 2,
			["CustomFilters"] = 2,
			["EventNames"] = 2,
			["Substitutions"] = 2,
			["Filtering"] = 2,
			["KeyBindings"] = 3,
			["ChatTabs"] = 2,
			["SideTabs"] = 2,
			["*"] = 3
		}
	},
	realm = {
		PlayerNameBlackList = {
			["you"] = true
		}
	}
}
local SOUND
function addon:OnInitialize()
	local IsAddOnLoaded = C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	if IsAddOnLoaded("Prat") == 1 then
		Prat:Print("Prat 2.0 was detected, and disabled. Please reload your UI.")
	end

	Prat.db = LibStub("AceDB-3.0"):New("Prat3DB", defaults, "Default")

	Prat3CharDB = Prat3CharDB or {}

	Prat.PlayerNameBlackList = Prat.db.realm.PlayerNameBlackList or {}

	Prat.callbacks = LibStub("CallbackHandler-1.0"):New(Prat, "RegisterChatEvent", "UnregisterChatEvent", "UnregisterAllChatEvents")

	Prat.Options.args.profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(Prat.db)
	Prat.Options.args.profiles.order = tonumber(-1)

	Prat.Media = LibStub("LibSharedMedia-3.0")
	SOUND = Prat.Media.MediaType.SOUND

	for k, v in pairs(builtinSounds) do
		Prat.Media:Register(SOUND, k, v)
	end

	Prat.AddonName = self.baseName

	Prat.builtinSounds = nil

	-- Build the list of frames which we should hook addmessage on
	for _, v in pairs(Prat.Frames) do
		if (not IsCombatLog(v)) then
			Prat.HookedFrames[v:GetName()] = v
		end
	end

	Prat.db.RegisterCallback(self, "OnProfileChanged", "UpdateProfile")
	Prat.db.RegisterCallback(self, "OnProfileCopied", "UpdateProfile")
	Prat.db.RegisterCallback(self, "OnProfileReset", "UpdateProfile")

	Prat:LoadModules()

	self.OnInitalize = nil
end

-- Used for Prat/WIM integration
function Prat.Format(smf, event, color, ...)
	local PRE_ADDMESSAGE = "Prat_PreAddMessage"
	local POST_ADDMESSAGE = "Prat_PostAddMessage"
	local FRAME_MESSAGE = "Prat_FrameMessage"
	local this = smf
	local formattedText = ""
	local m, info = Prat.SplitChatMessage(smf, event, ...)

	if type(m) == "boolean" and m == true then
		return ""
	end

	Prat.CurrentMessage = m

	m.DONOTPROCESS = nil
	local process = Prat.EventProcessingType.Full

	Prat.callbacks:Fire(FRAME_MESSAGE, m, this, event)

	if not m.DONOTPROCESS then
		color = color or info
		local r, g, b, id = color.r or 1, color.g or 1, color.b or 1, 1

		-- Remove all the pattern matches ahead of time
		m.MESSAGE = Prat:MatchPatterns(m)

		Prat.callbacks:Fire(PRE_ADDMESSAGE, m, this, event, Prat.BuildChatText(m), r, g, b, id)

		-- Pattern Matches Put Back IN
		m.MESSAGE = Prat:ReplaceMatches(m)

		if process == Prat.EventProcessingType.Full then
			-- We are about to send the message
			m.OUTPUT = Prat.BuildChatText(m) -- Combine all the chat sections
		elseif process == Prat.EventProcessingType.PatternsOnly then
			m.OUTPUT = (m.PRE or "") .. m.MESSAGE .. (m.POST or "")
		else
			if type(m.OUTPUT) == "string" then
				-- Now we have the chatstring that the client was planning to output
				-- For now just do it. (Tack on POST too)
				m.OUTPUT = (m.PRE or "") .. m.OUTPUT .. (m.POST or "")
			end
		end

		-- Allow for message blocking during the patern match phase
		if not m.DONOTPROCESS then
			formattedText = m.OUTPUT
		end

		-- We have called addmessage by now, or we have skipped it
		-- regardless, we call postaddmessage. This was changed to allow
		-- for more flexibility in the customfilters module, speficially
		-- it allows for replacements to occur in blocked messages

		Prat.callbacks:Fire(POST_ADDMESSAGE, m, this, event, m.OUTPUT, r, g, b, id)
	end

	m.CAPTUREOUTPUT = nil
	m.OUTPUT = nil
	m.INFO = nil

	Prat.CurrentMessage = nil

	return formattedText
end

function addon:OnEnable()
	for _, v in ipairs(Prat.EnableTasks) do
		v(self)
	end
	Prat.EnableTasks = nil

	Prat.RegisterLinkType({
		linkid = "rldui",
		linkfunc = function()
			ReloadUI()
			return false
		end
	}, "Prat")

	self:PostEnable()
end

function addon:UpdateProfile()
	self:ScheduleTimer("UpdateProfileDelayed", 0)
end

function addon:UpdateProfileDelayed()
	for _, v in self:IterateModules() do
		if v.db.profile.on then
			if v:IsEnabled() then
				v:Disable()
				v:Enable()
			else
				v:Enable()
			end
		else
			v:Disable()
		end
	end

	Prat:UpdateOptions()
end

do
	local org_GetChannelName = GetChannelName
	local chanTable
	Prat.EnableTasks[#Prat.EnableTasks + 1] = function()
		chanTable = Prat.GetChannelTable()
	end
	function Prat.GetChannelName(n)
		local a, b, c = org_GetChannelName(n)

		if b == nil and chanTable then
			n = chanTable[n]

			if n ~= nil then
				a, b, c = org_GetChannelName(n)
			end
		end

		return a, b, c
	end
end

function addon:FCF_SetTemporaryWindowType(chatFrame, chatType, chatTarget)
	local name = chatFrame:GetName()

	Prat.Frames[name] = chatFrame
	Prat.HookedFrames[name] = chatFrame

	if ChatFrameMixin and ChatFrameMixin.MessageEventHandler then
		chatFrame.MessageEventHandler = function(frame, event, ...)
			return addon:ChatFrame_MessageEventHandler(frame, event, ...)
		end
	end

	Prat.callbacks:Fire(Prat.Events.FRAMES_UPDATED, name, chatFrame, chatType, chatTarget)
end

function addon:FCF_Close(frame)
	local name = frame:GetName()

	Prat.Frames[name] = nil
	Prat.HookedFrames[name] = nil
	if ChatFrameMixin and ChatFrameMixin.MessageEventHandler then
		frame.MessageEventHandler = ChatFrameMixin.MessageEventHandler
	end

	Prat.callbacks:Fire(Prat.Events.FRAMES_REMOVED, name, frame)
end

function addon:FCF_CopyChatSettings(chatFrame)
	if not chatFrame.isTemporary then
		local name = chatFrame:GetName()

		Prat.Frames[name] = chatFrame

		if not IsCombatLog(chatFrame) then
			Prat.HookedFrames[name] = chatFrame

			if ChatFrameMixin and ChatFrameMixin.MessageEventHandler then
				chatFrame.MessageEventHandler = function(frame, event, ...)
					return addon:ChatFrame_MessageEventHandler(frame, event, ...)
				end
			end
		end

		Prat.callbacks:Fire(Prat.Events.FRAMES_UPDATED, name, chatFrame)
	end
end

function addon:FloatingChatFrame_Update(id)
	local chatFrame = FCF_GetChatFrameByID(id)

	if not chatFrame.isTemporary then
		local name = chatFrame:GetName()

		Prat.Frames[name] = chatFrame

		if not IsCombatLog(chatFrame) then
			Prat.HookedFrames[name] = chatFrame

			if ChatFrameMixin and ChatFrameMixin.MessageEventHandler then
				chatFrame.MessageEventHandler = function(frame, event, ...)
					return addon:ChatFrame_MessageEventHandler(frame, event, ...)
				end
			end
		end

		Prat.callbacks:Fire(Prat.Events.FRAMES_UPDATED, name, chatFrame)
	end
end

function Prat.IsGamepadUIEnabled()
	return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled()
end

-- Never override HasGamepadFocus, even temporarily. Forever calls it on the
-- previous tab before writing dock.selected. Taint there carries over to the
-- next click and can block ChatFrame1:Show() in combat.
local gamepadOverrides = {
	SetGamepadFocus = function() end,
	ClearGamepadFocus = function(self)
		-- OnEditFocusLost calls back here and handles deactivation for empty drafts.
		local editBox = self.editBox
		if editBox and editBox:HasFocus() then
			editBox:ClearFocus()
		end
	end,
	IsGamepadMenuOpen = function() return false end,
}
local originalGamepadMethods = {}

local function UpdateGamepadOverrides()
	if Prat.IsGamepadUIEnabled() then
		for _, frame in pairs(Prat.HookedFrames) do
			if not originalGamepadMethods[frame] then
				local originals = {}
				for name, override in pairs(gamepadOverrides) do
					originals[name] = frame[name]
					frame[name] = override
				end
				originalGamepadMethods[frame] = originals
			end
		end
	else
		for frame, originals in pairs(originalGamepadMethods) do
			for name, override in pairs(gamepadOverrides) do
				if frame[name] == override then
					frame[name] = originals[name]
				end
			end
			originalGamepadMethods[frame] = nil
		end
	end
end

function addon:PostEnable()
	Prat.AddPrintMethods()

	UpdateGamepadOverrides()
	if InputUtil and InputUtil.RegisterInterfaceTransitionCallback then
		InputUtil.RegisterInterfaceTransitionCallback(UpdateGamepadOverrides)
	end

	if Prat.PrintSlashCommand then
		self:RegisterChatCommand("print", Prat.PrintSlashCommand)
	end
	-- Inbound Hooking
	if ChatFrame_MessageEventHandler then
		self:RawHook("ChatFrame_MessageEventHandler", true)
	elseif ChatFrameMixin and ChatFrameMixin.MessageEventHandler then
		for _, v in pairs(Prat.HookedFrames) do
			v.MessageEventHandler = function(frame, event, ...)
				return addon:ChatFrame_MessageEventHandler(frame, event, ...)
			end
		end
	end

	-- Outbound hooking
	if ChatFrame1EditBox and ChatFrame1EditBox.OnPreSendText then
		EventRegistry:RegisterCallback("ChatFrame.OnEditBoxPreSendText", function(_, editBox)
			local success, ret = pcall(function()
				addon:ChatEdit_ParseText(editBox)
			end)
			if not success then
				geterrorhandler()(ret)
			end
		end)
	else
		self:SecureHook("ChatEdit_ParseText")
	end

	-- Display Hooking
	Prat.DummyFrame = CreateFrame("ScrollingMessageFrame")
	if Mixin and ChatFrameMixin then
		Mixin(Prat.DummyFrame, ChatFrameMixin)
	end
	self:RawHook(Prat.DummyFrame, "AddMessage", true)

	if not Prat.UseLinkHandlers then
		self:RawHook(ItemRefTooltip, "SetHyperlink", true)
	end
	self:SecureHook("FCF_SetTemporaryWindowType")
	self:SecureHook("FCF_Close")
	self:SecureHook("FCF_CopyChatSettings")
	self:SecureHook("FloatingChatFrame_Update")

	-- Combat hooking
	self:RegisterEvent("PLAYER_REGEN_ENABLED")

	-- This event fires after Prat's hooks are installed
	-- Prat's core wont operate until after this event
	Prat.callbacks:Fire(Prat.Events.SECTIONS_UPDATED)
	Prat.callbacks:Fire(Prat.Events.ENABLED)
end

function addon:PLAYER_REGEN_ENABLED()
	Prat.RebuildChannelTable()
end

function addon:SetHyperlink(frame, ...)
	return Prat.SetHyperlinkHook(self.hooks[frame], frame, ...)
end

function addon:ChatEdit_ParseText(editBox, send)
	local command = editBox:GetText()

	if issecretvalue(command) then
		return
	end

	-- This is what blizzard does
	local cmd = command:match("^(#%s*[Ss][Hh][Oo][Ww]:*)%s[^%s]") or
		command:match("^(#%s*[Ss][Hh][Oo][Ww][Tt][Oo][Oo][Ll][Tt][Ii][Pp]:*)%s[^%s]") or
		command:match("^(/[^%s]+)");

	-- Hack from blizzard's code
	if (cmd and strfind(cmd, "^#")) then
		-- This is a hack, but the "USE" code below handles bags and slots
		cmd = SLASH_USE1;
	end

	if cmd and IsSecureCmd(cmd) then
		return
	end

	local m = Prat.SplitMessageOut
	wipe(m)
	Prat.CurrentMessage = m

	if issecretvalue(command) then
		m.MESSAGE = command
	else
		m.MESSAGE = command:gsub("^%s*(.-)%s*$", "%1") -- trim whitespace
	end

	m.CTYPE = editBox:GetAttribute("chatType")
	m.TARGET = editBox:GetAttribute("tellTarget")
	m.CHANNEL = editBox:GetAttribute("channelTarget")
	m.LANGUAGE = editBox.language
	m.SEND = send

	if send ~= 1 then
		return
	end

	self:ProcessUserEnteredChat(m)

	if Prat.IsModernAPI and InCombatLockdown() then
		Prat.CurrentMessage = nil
		return
	end

	editBox:SetAttribute("chatType", m.CTYPE)
	editBox:SetAttribute("tellTarget", m.TARGET)
	editBox:SetAttribute("channelTarget", m.CHANNEL)
	editBox.languague = m.LANGUAGE

	if m.DONOTPROCESS then
		editBox:SetText("")
	else
		editBox:SetText(m.MESSAGE)
	end

	Prat.CurrentMessage = nil
end

function addon:ProcessUserEnteredChat(m)
	if m.MESSAGE:len() <= 0 then
		return
	end

	Prat.callbacks:Fire(Prat.Events.PRE_OUTBOUND, m)

	-- Remove all the pattern matches ahead of time
	m.MESSAGE = Prat:MatchPatterns(m, "OUTBOUND")

	Prat.callbacks:Fire(Prat.Events.OUTBOUND, m)

	-- Pattern Matches Put Back IN
	m.MESSAGE = Prat:ReplaceMatches(m, "OUTBOUND")
end

local fieldBlacklist = {
	historyBuffer = true,
	isLayoutDirty = true,
	isDisplayDirty = true,
	onDisplayRefreshedCallback = true,
	onScrollChangedCallback = true,
	onTextCopiedCallback = true,
	scrollOffset = true,
	visibleLines = true,
	highlightTexturePool = true,
	fontStringPool = true,
}
local savedFrame = {}
function Prat.CreateProxy(frame)
	for k, v in pairs(frame) do
		if type(v) ~= "function" and not fieldBlacklist[k] then
			savedFrame[k] = Prat.DummyFrame[k]
			Prat.DummyFrame[k] = v
		end
	end
	Prat.DummyFrame.IsShown = function()
		return true
	end
	return Prat.DummyFrame
end

function Prat.RestoreProxy()
	for k, v in pairs(savedFrame) do
		Prat.DummyFrame[k] = v
	end
	for k, v in pairs(Prat.DummyFrame) do
		if type(v) ~= "function" and not fieldBlacklist[k] then
			if savedFrame[k] == nil then
				Prat.DummyFrame[k] = nil
			end
		end
	end
end

local function HandleChatMessage(self, this, event, ...)
	local PRE_ADDMESSAGE = "Prat_PreAddMessage"
	local POST_ADDMESSAGE = "Prat_PostAddMessage"
	local FRAME_MESSAGE = "Prat_FrameMessage"
	local POST_ADDMESSAGE_BLOCKED = "Prat_PostAddMessageBlocked"

	local arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14, arg15, arg16, arg17, arg18 = ...
	-- Check every argument, not just arg1: ChatFrameMixin.MessageEventHandler can't be
	-- called from here with any secret argument (it compares them, and this call is tainted).
	local isSecret = AnySecretArg(...)

	Prat.loading = nil -- clear any batch message loading that may be happening

	-- This is only ever called on classic
	if not Prat.HookedFrames[this:GetName()] then
		if ChatFrame_MessageEventHandler then
			return self.hooks["ChatFrame_MessageEventHandler"](this, event, ...)
		else
			return ChatFrameMixin.MessageEventHandler(this, event, ...)
		end
	end

	local process = Prat.EventIsProcessed(event)

	if not isSecret and type(arg1) == "string" and (arg1):find("\r") then
		-- Stupid exploit. Protect our users.
		arg1 = arg1:gsub("\r", " ")
	end

	-- Create a message table. This table contains the chat message in a non-concatenated form
	-- so that it can be modified easily without lots of complex gsub's
	local message, info = Prat.SplitChatMessage(this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14, arg15, arg16, arg17, arg18)

	-- Handle Default-UI filtering: Since the default UI now provides filtering functions
	-- similar to the way Prat's pattern registry works, we need to be sure not to call the
	-- filtering functions twice by calling back into the hook chain - otherwise you could
	-- have side effects of the handler functions being called more than once for a given event.
	-- I don't see any way around this.
	if type(message) == "boolean" and message == true then
		return true
	end

	if not isSecret and not info then
		if ChatFrame_MessageEventHandler then
			return self.hooks["ChatFrame_MessageEventHandler"](this, event, ...)
		else
			return ChatFrameMixin.MessageEventHandler(this, event, ...)
		end
	end

	local m = message --SplitMessage


	-- Prat_FrameMessage is fired for every message going to the
	-- chatframe which is displayable (has a chat infotype)
	-- It may not be displayed, in which case no Pre/Post Addmessage
	-- events will fire
	-- Any addons which hook things will operate following this event
	-- but before Prat_PreAddMessage, OUTPUT will contain the chat line
	-- it may be modified by other addons.
	--
	-- Right now, prat will discard the chat line for chat types that
	-- it is handling
	--
	m.OUTPUT = nil
	m.DONOTPROCESS = nil

	Prat.callbacks:Fire(FRAME_MESSAGE, message, this, message.EVENT)

	-- A return value of true means that the message was processed
	-- normally this would result in the OnEvent returning
	-- for that chatframe
	local proxy = Prat.CreateProxy(this)
	local CMEResult
	local secretHandlerFailed = false
	m.CAPTUREOUTPUT = proxy
	if isSecret or issecretvalue(this.chatTarget) then
		-- An error here must not skip RestoreProxy() or lose the message.
		local ok, result = pcall(Prat.MessageEventHandler, proxy, event, ...)
		if ok then
			CMEResult = result
		else
			secretHandlerFailed = true
		end
	elseif ChatFrame_MessageEventHandler then
		CMEResult = self.hooks["ChatFrame_MessageEventHandler"](proxy, event, ...)
	else
		CMEResult = ChatFrameMixin.MessageEventHandler(proxy, event, ...)
	end
	Prat.RestoreProxy()

	m.CAPTUREOUTPUT = false

	-- The secret-safe handler failed before producing output: show the plain message
	-- instead of nothing. Only type() checks here, since comparing a secret value errors.
	if secretHandlerFailed and type(m.OUTPUT) ~= "string" then
		local chatTypeInfo = ChatTypeInfo[strsub(event, 10)] or ChatTypeInfo.SAY
		if type(arg1) == "string" then
			this:AddMessage(arg1, chatTypeInfo.r, chatTypeInfo.g, chatTypeInfo.b, chatTypeInfo.id)
		end
		m.CAPTUREOUTPUT = nil
		Prat.CurrentMessage = nil
		return true
	end

	if type(m.OUTPUT) == "string" and not m.DONOTPROCESS then
		Prat.CurrentMessage = m
		local r, g, b, id = m.INFO.r, m.INFO.g, m.INFO.b, m.INFO.id

		if not isSecret and process == Prat.EventProcessingType.Full or process == Prat.EventProcessingType.PatternsOnly then
			-- Remove all the pattern matches ahead of time
			m.MESSAGE = Prat:MatchPatterns(m, "FRAME")
		end

		Prat.callbacks:Fire(PRE_ADDMESSAGE, message, this, message.EVENT, Prat.BuildChatText(message), r, g, b, id)

		if not isSecret and process == Prat.EventProcessingType.Full or process == Prat.EventProcessingType.PatternsOnly then
			-- Pattern Matches Put Back IN
			m.MESSAGE = Prat:ReplaceMatches(m, "FRAME")
		end

		if process == Prat.EventProcessingType.Full then
			-- We are about to send the message
			m.OUTPUT = Prat.BuildChatText(message) -- Combine all the chat sections
		elseif process == Prat.EventProcessingType.PatternsOnly then
			m.OUTPUT = (m.PRE or "") .. m.MESSAGE .. (m.POST or "")
		else
			-- Now we have the chatstring that the client was planning to output
			-- For now just do it. (Tack on POST too)
			m.OUTPUT = (m.PRE or "") .. m.OUTPUT .. (m.POST or "")
		end

		-- Allow for message blocking during the patern match phase
		if m.DONOTPROCESS then
			Prat.callbacks:Fire(POST_ADDMESSAGE_BLOCKED, m, this, message.EVENT, m.OUTPUT, r, g, b, id)
		elseif isSecret then
			this:AddMessage(m.OUTPUT, r, g, b, id, m.ACCESSID, m.TYPEID)
		elseif m.OUTPUT:len() > 0 then
			-- Hack to get the censored message display working with Prat
			local isChatLineCensored = arg11 and C_ChatInfo.IsChatLineCensored(arg11);
			local msg = isChatLineCensored and arg1 or m.OUTPUT

			-- Hack to strip out timestamps if injected
			local chatTimestampFmt = ChatFrameUtil and ChatFrameUtil.GetTimestampFormat and ChatFrameUtil.GetTimestampFormat()
			if chatTimestampFmt and TimeUtil and TimeUtil.BetterDate then
				local stamp = TimeUtil.BetterDate(chatTimestampFmt, time())
				msg = msg:gsub(stamp:gsub("%W", "%%%0"), "")
			end

			local eventArgs = SafePack(...)
			this:AddMessage(msg, r, g, b, id, m.ACCESSID, m.TYPEID, event, eventArgs, function(text)
				return text
			end)

			-- We have called addmessage by now, or we have skipped it
			-- regardless, we call postaddmessage. This was changed to allow
			-- for more flexibility in the customfilters module, speficially
			-- it allows for replacements to occur in blocked messages

			Prat.callbacks:Fire(POST_ADDMESSAGE, m, this, message.EVENT, m.OUTPUT, r, g, b, id, m.ACCESSID, m.TYPEID)

			if (not this:IsShown()) then
				if ((this == DEFAULT_CHAT_FRAME and m.INFO.flashTabOnGeneral) or (this ~= DEFAULT_CHAT_FRAME and m.INFO.flashTab)) then
					if (m.CHATTYPE == "WHISPER" or m.CHATTYPE == "BN_WHISPER") then
						if (not FCFManager_ShouldSuppressMessageFlash(this, m.CHATGROUP, m.CHATTARGET)) then
							FCF_StartAlertFlash(this);
						end
					end
				end
			end

			Prat.LastMessage = m
			if not ChatFrame_MessageEventHandler then
				CMEResult = true
			end
		end
	end

	m.CAPTUREOUTPUT = nil

	Prat.CurrentMessage = nil

	return CMEResult
end

local function EscapeDiscordName(name)
	if type(name) ~= "string" or issecretvalue(name) or not name:find("|", 1, true) then
		return nil
	end

	-- WoW reads || as a literal pipe. Leave already escaped pairs intact.
	return (name:gsub("|+", function(pipes)
		if #pipes % 2 == 1 then
			return pipes .. "|"
		end
	end))
end

function addon:ChatFrame_MessageEventHandler(this, event, ...)
	if event == "CHAT_MSG_GUILD" or event == "CHAT_MSG_GUILD_DISCORD" then
		local info = select(18, ...)
		if not issecretvalue(info) and info and not issecretvalue(info.userID) and info.userID and info.userID ~= 0 then
			local sender = EscapeDiscordName(select(2, ...))
			local globalName = EscapeDiscordName(info.globalName)
			local lastOnlineName = EscapeDiscordName(info.lastOnlineName)
			if sender or globalName or lastOnlineName then
				-- Both Prat and Blizzard format these names. Escape before either
				-- adds markup, without changing the event for other listeners.
				local args = { ... }
				args[2] = sender or args[2]
				args[18] = CopyTable(info, true)
				args[18].globalName = globalName or info.globalName
				args[18].lastOnlineName = lastOnlineName or info.lastOnlineName
				return HandleChatMessage(self, this, event, unpack(args, 1, select("#", ...)))
			end
		end
	end

	return HandleChatMessage(self, this, event, ...)
end

function addon:AddMessage(frame, text, r, g, b, id, ...)
	local s = Prat.SplitMessage
	if s.OUTPUT == nil and s.CAPTUREOUTPUT == frame then
		s.ORG.OUTPUT = text
	else
		self.hooks[frame].AddMessage(frame, text, r, g, b, id, ...)
	end
end

function Prat.PlaySound(_, sound)
	if not sound then
		return
	end

	local play = Prat.Media:Fetch(SOUND, sound)
	if play == nil then
		return
	end

	PlaySoundFile(play, "Master")
end

function Prat.CanSendChatMessage(chatType)
	if Prat.IsModernAPI and InCombatLockdown() then
		return false
	end
	if chatType == "SAY" or chatType == "YELL" then
		return IsInInstance("player")
	elseif chatType == "RAID" or chatType == "GUILD" or chatType == "WHISPER" then
		return true
	end

	return false
end

Prat.MULTIBYTE_FIRST_CHAR = "^([%a\192-\255]?[\128-\191]*)"
Prat.AnyNamePattern = "%f[%a\128-\255]([%a\128-\255]+)%f[^%a\128-\255]"

function Prat.GetNamePattern(name)
	local function getWordPattern(word)
		local u = word:match(Prat.MULTIBYTE_FIRST_CHAR):upper()

		if not u or u:len() == 0 then
			return
		end

		local l = u:lower()
		if u == l then
			return word:lower()
		elseif u:len() == 1 then
			return "[" .. u .. l .. "]" .. word:sub(2):lower()
		elseif u:len() > 1 then
			local wordpat = ""
			for i = 1, u:len() do
				wordpat = wordpat .. "[" .. u:sub(i, i) .. l:sub(i, i) .. "]"
			end
			return wordpat .. word:sub(u:len() + 1)
		end
	end

	local namepat
	if Prat.IsForever and name:find("%s") then
		namepat = name:gsub("%S+", getWordPattern):gsub("%s+", "%%s+")
	else
		namepat = getWordPattern(name)
	end

	if not namepat then
		Prat:Print("GetNamePattern: name error ", name)
		return
	end

	return "%f[%a\128-\255]" .. namepat .. "%f[^%a\128-\255]"
end

function Prat.RegisterChatCommand(cmd, func)
	addon:RegisterChatCommand(cmd, func)
end

Prat.RegisterChatCommand("pratblacklist", function(name)
	if name and #name > 0 then
		Prat:Print("Blacklisting: '" .. tostring(name) .. "'. Reload to activate.")
		Prat.db.realm.PlayerNameBlackList[tostring(name):lower()] = true
	end
end)

Prat.RegisterChatCommand("pratunblacklist", function(name)
	if name and #name > 0 then
		Prat:Print("Un-Blacklisting: '" .. tostring(name) .. "'. Reload to activate")
		Prat.db.realm.PlayerNameBlackList[tostring(name):lower()] = nil
	end
end)

Prat.RegisterChatCommand("pratdebugmsg", function()
	if Prat.LastMessage then
		Prat:PrintLiteral(Prat.LastMessage)
	end

	local cc = Prat:GetModule("CopyChat")
	if cc then
		cc:DoCopyChat(DEFAULT_CHAT_FRAME, true)
	end
end)

tinsert(Prat.EnableTasks, function()
	local ldb = LibStub:GetLibrary("LibDataBroker-1.1", true)
	if not ldb then
		return
	end

	ldb:NewDataObject("Prat", {
		type = "launcher",
		text = "Prat |cff8080ff3.0|r",
		icon = "Interface\\Addons\\Prat-3.0\\textures\\prat-logo-dark-small",
		OnClick = function()
			Prat:ToggleOptionsWindow()
		end,
		OnTooltipShow = function(tooltip)
			tooltip:AddLine(Prat.Version)
		end,
	})
end)
