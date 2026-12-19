---------------------------------------------------------------------------------
--
-- Prat - A framework for World of Warcraft chat modules
--
-- Copyright (C) 2006-2018  Prat Development Team
--
-- This program is free software; you can redistribute it and/or
-- moduleify it under the terms of the GNU General Public License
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

Prat:AddModuleToLoad(function()
	local module = Prat:NewModule("ChannelColorMemory", "AceEvent-3.0")
	local PL = module.PL

	Prat:SetModuleDefaults(module.name, {
		profile = {
			on = true,
			colors = {},
		}
	})

	Prat:SetModuleOptions(module.name, {
		name = PL["ChannelColorMemory"],
		desc = PL["Remembers the colors of each channel name."],
		type = "group",
		args = {
			info = {
				name = "This module remembers what color you give to a channel with a particular name, so that if you rejoin the channel, no matter what number it is, it will always have the same color.",
				type = "description",
			}
		}
	})

	function module:OnModuleEnable()
		self:RegisterEvent("UPDATE_CHAT_COLOR")
		self:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE")
		self.zoneChanIdx = {}

		for k, v in pairs(self.db.profile.colors) do
			if k ~= k:lower() then
				self.db.profile.colors[k:lower()] = v
			end
		end
		self:RestoreAllChatColors()
	end

	function module:GetDescription()
		return PL["Remembers the colors of each channel name."]
	end

	function module:IndexServerChannels()
		self.zoneChanIdx = {}
		for _, v in pairs(Prat.HookedFrames) do
			local t = { GetChatWindowChannels(v:GetID()) }
			for i = 1, #t, 2 do
				local chan, num = t[i], t[i + 1]
				if tonumber(num) and tonumber(num) > 0 then
					self.zoneChanIdx[tostring(num)] = tostring(chan)
				end
			end
		end
	end

	function module:RestoreAllChatColors()
		self.zoneChanIdx = {}
		for _, v in pairs(Prat.HookedFrames) do
			local t = { GetChatWindowChannels(v:GetID()) }
			for i = 1, #t, 2 do
				local chan, num = t[i], t[i + 1]
				if tonumber(num) and tonumber(num) > 0 then
					self.zoneChanIdx[tostring(num)] = tostring(chan)
				end
				if chan and chan:len() > 0 then
					local color = self.db.profile.colors[chan:lower()]
					if color then
						-- GetChatWindowChannels returns a zone ID, which is zero for custom channels.
						local number = Prat.GetChannelName(chan)
						if number and number > 0 then
							ChangeChatColor("CHANNEL" .. number, color.r, color.g, color.b)
						end
					end
				end
			end
		end
	end

	local function getServerChan(name)
		local t = { EnumerateServerChannels() }
		for _, channame in pairs(t) do
			if channame:lower() == name:lower() then
				return channame
			end
		end
	end

	function module:UPDATE_CHAT_COLOR(_, ChatType, cr, cg, cb)
		if ChatType then
			local number = ChatType:match("CHANNEL(%d+)")
			if number then
				local _, name = Prat.GetChannelName(number)
				if name then
					local zoneSuffix
					name, zoneSuffix = name:match(PL["(%w+)%s?(.*)"])
					if zoneSuffix and zoneSuffix:len() > 0 then
						name = getServerChan(name)
					end

					if not name then
						return
					end

					local color = self.db.profile.colors[name:lower()]
					if not color then
						self.db.profile.colors[name:lower()] = { r = cr, g = cg, b = cb }
					else
						color.r = cr
						color.g = cg
						color.b = cb
					end
				end
			end
		end
	end

	function module:CHAT_MSG_CHANNEL_NOTICE(_, NoticeType, _, _, _, _, _, ServChanID, number, cname)
		if issecretvalue and issecretvalue(NoticeType) then
			return
		end

		if NoticeType ~= "YOU_JOINED" and NoticeType ~= "YOU_LEFT" then
			return
		end

		if tonumber(ServChanID) > 0 then
			cname = self.zoneChanIdx[tostring(ServChanID)]
			if not cname then
				self:IndexServerChannels()
				cname = self.zoneChanIdx[tostring(ServChanID)]
			end
		end

		number = tonumber(number)
		if not number or number <= 0 or not cname then
			return
		end

		local key = cname:lower()
		local color = self.db.profile.colors[key]
		if NoticeType == "YOU_JOINED" then
			if color then
				ChangeChatColor("CHANNEL" .. number, color.r, color.g, color.b)
			end
		elseif not color then
			color = ChatTypeInfo["CHANNEL" .. number]
			if color then
				self.db.profile.colors[key] = { r = color.r, g = color.g, b = color.b }
			end
		end
	end
end)
