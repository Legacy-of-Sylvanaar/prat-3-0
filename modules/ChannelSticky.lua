---------------------------------------------------------------------------------
--
-- Prat - A framework for World of Warcraft chat mods
--
-- Copyright (C) 2006-2018  Prat Development Team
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

local issecretvalue = issecretvalue or function() return false end

Prat:AddModuleToLoad(function()
	local module = Prat:NewModule("ChannelSticky", "AceEvent-3.0", "AceTimer-3.0", "AceHook-3.0")
	local PL = module.PL

	-- chat channel list
	local chatList = {
		"SAY",
		"WHISPER",
		"YELL",
		"PARTY",
		"GUILD",
		"OFFICER",
		"RAID",
		"RAID_WARNING",
		"INSTANCE_CHAT",
		"CHANNEL",
		"EMOTE",
		"BN_WHISPER",
		"BN_CONVERSATION",
	}

	Prat:SetModuleDefaults(module, {
		profile = {
			on = true,
			say = true,
			whisper = true,
			yell = true,
			party = true,
			guild = true,
			officer = true,
			raid = true,
			raid_warning = true,
			instance_chat = true,
			channel = true,
			emote = true,
			perframe = false,
			smartgroup = true,
			bn_whisper = true,
			bn_conversation = true,
		}
	})

	local chatTypePlugins = { ctype = {} }
	local stickyOverrides = {}

	Prat:SetModuleOptions(module, {
		name = PL["ChannelSticky"],
		desc = PL["Chat channel sticky options."],
		type = "group",
		plugins = chatTypePlugins,
		args = {
			smartgroup = {
				name = PL["smartgroup_name"],
				desc = PL["smartgroup_desc"],
				type = "toggle",
			}
		}
	})

	function module:OnModuleEnable()
		self:BuildChannelList()

		self:RegisterEvent("UPDATE_CHAT_COLOR")

		local prof = self.db.profile

		for _, channel in ipairs(chatList) do
			self:Stickum(channel, prof[channel:lower()])
		end

		if prof.smartgroup then
			self:RegisterSmartGroup(true)
		end
	end

	function module:OnModuleDisable()
		for info, override in pairs(stickyOverrides) do
			local sticky = info.sticky
			if not issecretvalue(sticky) and sticky == override.applied then
				info.sticky = override.original
			end
			stickyOverrides[info] = nil
		end

		-- Unregister events
		self:UnregisterAllEvents()
		self:RegisterSmartGroup(false)
	end

	--[[------------------------------------------------
		Core Functions
	------------------------------------------------]] --
	function module:GetDescription()
		return PL["Chat channel sticky options."]
	end

	-- Rebuild options menu is chat colors change
	function module:UPDATE_CHAT_COLOR()
		self:ScheduleTimer("BuildChannelList", 1)
	end

	function module:ChatEdit_SendTextRetail(this)
		local chatType = this:GetAttribute("chatType")
		if not issecretvalue(chatType) and chatType == "SMARTGROUP" then
			this:SetAttribute("chatType", self:SmartGroupChatType())
		end
	end

	function module:ChatEdit_SendText(this)
		if self.groupsay then
			this:SetAttribute("chatType", "SMARTGROUP")
			self.groupsay = nil
		end
	end

	function module:Stickum(channel, stickied)
		local cti = ChatTypeInfo[channel:upper()]
		if not cti then
			return
		end

		-- Blizzard reads sticky before clearing the edit box. Avoid tainting unchanged values.
		local sticky = cti.sticky
		local desired = stickied and 1 or 0
		if issecretvalue(sticky) or sticky == desired then
			return
		end

		local override = stickyOverrides[cti]
		if not override or sticky ~= override.applied then
			override = { original = sticky }
			stickyOverrides[cti] = override
		end
		cti.sticky = desired
		override.applied = desired
		if desired == override.original then
			stickyOverrides[cti] = nil
		end
	end

	--[[------------------------------------------------
		Menu Builder Functions
	------------------------------------------------]] --
	local CLR = Prat.CLR
	local function StkyChatType(text, type)
		return CLR:Colorize(module:GetChatCLR(type), text)
	end

	function module:BuildChannelList()
		local o = chatTypePlugins["ctype"]

		for _, va in ipairs(chatList) do
			local val = va:lower()
			local chan
			if va == "INSTANCE_CHAT" then
				chan = _G["INSTANCE_CHAT"]
			elseif va ~= "CHANNEL" then
				chan = _G["CHAT_MSG_" .. va]
			else
				chan = PL["Channel"]
			end

			o[val] = o[val] or {
				type = "toggle",
			}

			o[val].name = (PL["Sticky %s"]):format(StkyChatType(chan:gsub(" ", ""), va))
			o[val].desc = (PL["Toggles sticky on and off for %s."]):format(chan)
		end
	end

	function module:OnValueChanged(info, b)
		local o = info[#info]

		if o == "smartgroup" then
			self:RegisterSmartGroup(b)
		elseif o == "perframe" then
			self:StickyFrameChan(b)
		else
			self:Stickum(o, b)
		end
	end

	function module:GetChatCLR(name)
		local info = ChatTypeInfo[name]
		if not info then
			return CLR.COLOR_NONE
		end
		return CLR:GetHexColor(info)
	end

	function module:RegisterSmartGroup(on)
		if on then
			if self.smart_group then
				return
			end
			Prat.RegisterChatEvent(self, Prat.Events.OUTBOUND)
			if ChatFrame1EditBox and ChatFrame1EditBox.OnPreSendText then
				EventRegistry:RegisterCallback("ChatFrame.OnEditBoxPreSendText", self.ChatEdit_SendTextRetail, self)
				self.preSendRegistered = true
			else
				self:SecureHook("ChatEdit_SendText")
			end

			self.smart_group = true

			SLASH_SMARTGROUP1 = "/smart"
			SLASH_SMARTGROUP2 = "/smrt"
			ChatTypeInfo["SMARTGROUP"] = { r = 0.5, g = 0.9, b = 0.9, sticky = 1 }
			CHAT_SMARTGROUP_SEND = "SmartGroup:\32"
			CHAT_SMARTGROUP_GET = "SmartGroup: %1\32"
		elseif self.smart_group then
			if self.preSendRegistered then
				EventRegistry:UnregisterCallback("ChatFrame.OnEditBoxPreSendText", self)
				self.preSendRegistered = nil
			end
			Prat.UnregisterAllChatEvents(self)
			self:UnhookAll()

			self.smart_group = false
			self.groupsay = nil

			SLASH_SMARTGROUP1 = nil
			SLASH_SMARTGROUP2 = nil
			ChatTypeInfo["SMARTGROUP"] = nil
			CHAT_SMARTGROUP_SEND = nil
			CHAT_SMARTGROUP_GET = nil
		end
	end

	function module:SmartGroupChatType()
		if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
			local _, instanceType = IsInInstance()

			if instanceType == "arena" then
				return "PARTY"
			else
				return "INSTANCE_CHAT"
			end
		elseif IsInRaid() then
			return "RAID"
		elseif IsInGroup() then
			return "PARTY"
		else
			return "SAY"
		end
	end

	function module:Prat_OutboundChat(_, m)
		if not issecretvalue(m.CTYPE) and m.CTYPE == "SMARTGROUP" then
			self.groupsay = true
			m.CTYPE = self:SmartGroupChatType()
		end
	end

	return
end)
