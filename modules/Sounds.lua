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
	local module = Prat:NewModule("Sounds", "AceEvent-3.0")
	local PL = module.PL

	Prat:SetModuleDefaults(module.name, {
		profile = {
			on = false,
			["incoming"] = {
				["GUILD"] = "Kachink",
				["OFFICER"] = "popup",
				["PARTY"] = "Text1",
				["RAID"] = "Text1",
				["WHISPER"] = "Heart",
				["BN_WHISPER"] = "Heart",
				["GROUP_LEAD"] = "Text2",
			},
			["outgoing"] = {
				["GUILD"] = "None",
				["OFFICER"] = "None",
				["PARTY"] = "None",
				["RAID"] = "None",
				["WHISPER"] = "None",
				["BN_WHISPER"] = "None",
				["GROUP_LEAD"] = "None",
			},
			["customlist"] = GetLocale() == "zhTW" and {}
				or { ["*"] = "None" },
		}
	})

	local media, SOUND

	--[[------------------------------------------------
		Module Event Functions
	------------------------------------------------]] --
	-- things to do when the module is enabled
	function module:OnModuleEnable()
		media = Prat.Media
		SOUND = media.MediaType.SOUND
		self:BuildSoundList()
		self:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE", "RefreshOptions")
		self:RefreshOptions()

		-- Remove older options
		for cname, _ in pairs(self.db.profile.customlist) do
			if type(cname) == "number" then
				-- bad data
				self.db.profile.customlist[cname] = nil
			end
		end

		Prat.RegisterChatEvent(self, Prat.Events.POST_ADDMESSAGE)

		media.RegisterCallback(self, "LibSharedMedia_Registered", "SharedMedia_Registered")
		media.RegisterCallback(self, "LibSharedMedia_SetGlobal", "SharedMedia_Registered")

		MuteSoundFile(567421)
	end

	-- things to do when the module is disabled
	function module:OnModuleDisable()
		self:UnregisterAllEvents()
		Prat.UnregisterAllChatEvents(self)
		media.UnregisterAllCallbacks(self)
		UnmuteSoundFile(567421)
	end

	local soundslist = {}

	function module:GetDescription()
		return PL["A module to play sounds on certain chat messages."]
	end

	function module:BuildSoundList()
		if not media then
			return
		end

		for i, _ in ipairs(soundslist) do
			soundslist[i] = nil
		end

		for k, _ in pairs(media.MediaTable[SOUND]) do
			soundslist[k] = k
		end
	end

	function module:SharedMedia_Registered(mediatype)
		if mediatype == SOUND then
			self:BuildSoundList()
		end
	end

	do
		local optionGroup_mt = {
			__index = {
				type = "select",
				get = "GetChanOptValue",
				set = "SetChanOptValue",
				dialogControl = 'LSM30_Sound',
				values = AceGUIWidgetLSMlists.sound,
			}
		}

		local function newOptionGroup(text, incoming)
			local t = setmetatable({}, optionGroup_mt)
			t.name = PL[text .. "_name"]
			t.desc = (PL[text .. "_desc"]):format(incoming and PL["incoming"] or PL["outgoing"])
			return t
		end

		local customchans = {}

		function module:RefreshOptions()
			local o = customchans
			local t = Prat.GetChannelTable()
			for _, n in pairs(t) do
				if type(n) == "string" then
					if not o[n] then
						o[n] = setmetatable({ name = n, desc = n }, optionGroup_mt)
					end
				end
			end
		end

		Prat:SetModuleOptions(module.name, {
			name = PL["Sounds"],
			desc = PL["A module to play sounds on certain chat messages."],
			type = "group",
			childGroups = "tab",
			args = {
				customlist = {
					type = "group",
					order = 40,
					name = PL["Custom Channels"],
					desc = PL["Custom Channels"],
					args = customchans
				},
				incoming = {
					type = "group",
					name = PL["Incoming Sounds"],
					desc = PL["Sound selection for incoming chat messages"],
					order = 20,
					args = {
						party = newOptionGroup("party", true),
						raid = newOptionGroup("raid", true),
						guild = newOptionGroup("guild", true),
						officer = newOptionGroup("officer", true),
						whisper = newOptionGroup("whisper", true),
						bn_whisper = newOptionGroup("bn_whisper", true),
						group_lead = newOptionGroup("group_lead", true),
					},
				},
				outgoing = {
					type = "group",
					name = PL["Outgoing Sounds"],
					desc = PL["Sound selection for outgoing (from you) chat messages"],
					order = 30,
					args = {
						party = newOptionGroup("party"),
						raid = newOptionGroup("raid"),
						guild = newOptionGroup("guild"),
						officer = newOptionGroup("officer"),
						whisper = newOptionGroup("whisper"),
						bn_whisper = newOptionGroup("bn_whisper"),
						group_lead = newOptionGroup("group_lead", true),
					},
				},
			},
		})
	end

	function module:GetChanOptValue(info)
		return self.db.profile[info[#info - 1]][info[#info]:upper()]
	end

	function module:SetChanOptValue(info, val)
		Prat:PlaySound(val)
		self.db.profile[info[#info - 1]][info[#info]:upper()] = val
	end

	function module:GetCChanOptValue(info)
		return self.db.profile.customlist[info[#info]]
	end

	function module:SetCChanOptValue(info, val)
		self.db.profile.customlist[info[#info]] = val
	end




	--[[------------------------------------------------
		Core Functions
	------------------------------------------------]] --
	local function IsPlayerSender(message)
		local guid = message.GUID
		if not issecretvalue(guid) and guid and guid ~= "" then
			local playerGUID = UnitGUID("player")
			if not issecretvalue(playerGUID) and playerGUID then
				return guid == playerGUID
			end
		end

		local sender = message.PLAYERLINKRAW
		if issecretvalue(sender) or not sender or sender == "" then
			return false
		end

		-- Forever chat uses the full name, including the surname.
		if Prat.IsForever then
			return sender == GetUnitName("player")
		end
		return sender:match("^([^-]+)") == UnitName("player")
	end

	function module:Prat_PostAddMessage(_, message, _, event)
		if message.LINE_ID and message.LINE_ID == self.lastevent and self.lasteventtype == event then
			return
		end

		local msgtype = string.sub(event, 10)
		local sndprof = IsPlayerSender(message) and self.db.profile.outgoing or self.db.profile.incoming

		if msgtype == "CHANNEL" or msgtype == "COMMUNITIES_CHANNEL" then
			local chan = string.lower(message.ORG.CHANNEL)
			for cname, value in pairs(self.db.profile.customlist) do
				if strlen(cname) > 0 and chan == cname:lower() then
					self:PlaySound(value)
				end
			end
		else
			if msgtype == "WHISPER_INFORM" then
				msgtype = "WHISPER"
				sndprof = self.db.profile.outgoing
			elseif msgtype == "WHISPER" then
				sndprof = self.db.profile.incoming
			end
			if msgtype == "BN_WHISPER_INFORM" then
				msgtype = "BN_WHISPER"
				sndprof = self.db.profile.outgoing
			elseif msgtype == "BN_WHISPER" then
				sndprof = self.db.profile.incoming
			end

			if msgtype == "PARTY_LEADER" or msgtype == "RAID_LEADER" or
				msgtype == "PARTY_GUIDE" or msgtype == "INSTANCE_CHAT_LEADER" then
				msgtype = "GROUP_LEAD"
			end

			if msgtype == "INSTANCE_CHAT" then
				msgtype = IsInRaid() and "RAID" or "PARTY"
			end

			if msgtype == "RAID_WARNING" then
				msgtype = "GROUP_LEAD"
			end

			if msgtype == "GUILD_ACHIEVEMENT" or msgtype == "GUILD_ITEM_LOOTED" then
				msgtype = "GUILD"
			end

			self:PlaySound(sndprof[msgtype], event, message.LINE_ID)
		end
	end

	function module:PlaySound(sound, event, eventId)
		self.lasteventtype = event
		self.lastevent = eventId
		Prat:PlaySound(sound)
	end
end)
