local _, private = ...

local issecretvalue = issecretvalue or function() return false end

-- Let Blizzard handle both readable and restricted whispers so Prat never
-- seeds the shared reply list from addon code (#423).
if private.IsModernAPI then
	tinsert(private.EnableTasks, function()
		-- Blizzard suppresses inline whispers in popout-only mode.
		if GetCVar("whisperMode") == "popout" then
			return
		end

		-- A shown listener avoids tab flashing. Its parent keeps it invisible.
		local parent = CreateFrame("Frame", nil, UIParent)
		parent:Hide()
		local frame = CreateFrame("ScrollingMessageFrame", nil, parent, "PratWhisperListenerTemplate")
		frame:UnregisterAllEvents()
		for _, method in ipairs({ "OnEvent", "ConfigEventHandler", "SystemEventHandler", "MessageEventHandler", "AddMessage" }) do
			if not issecurevariable(frame, method) or not frame[method] or frame[method] ~= ChatFrameMixin[method] then
				return
			end
		end

		frame:Show()
		frame:RegisterEvent("CHAT_MSG_WHISPER")
		frame:RegisterEvent("CHAT_MSG_BN_WHISPER")
		private.nativeWhisperReplies = true
	end)
end

-- Custom hacks
local function GetChatTarget(chatGroup, arg2, arg8)
	local chatTarget
	if chatGroup == "CHANNEL" then
		chatTarget = tostring(arg8)
	elseif chatGroup == "WHISPER" or chatGroup == "BN_WHISPER" then
		chatTarget = arg2
		if (not issecretvalue(arg2)) and strsub(arg2, 1, 2) ~= "|K" then
			chatTarget = strupper(arg2)
		end
	end

	return chatTarget
end

-- MessageEventHandler
function private.MessageEventHandler(self, event, ...)
	if strsub(event, 1, 8) ~= "CHAT_MSG" then
		return
	end
	local arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14, _, arg16, arg17, discordInfo = ...
	if (arg16) then
		-- hiding sender in letterbox: do NOT even show in chat window (only shows in cinematic frame)
		return true
	end

	local type = strsub(event, 10)
	local info = ChatTypeInfo[type]

	local isFromDiscord = discordInfo and not issecretvalue(discordInfo.userID) and discordInfo.userID and discordInfo.userID ~= 0

	--If it was a GM whisper, dispatch it to the GMChat addon.
	if arg6 == "GM" and type == "WHISPER" then
		return
	end

	local shouldDiscardMessage
	shouldDiscardMessage, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14
		= ChatFrameUtil.ProcessMessageEventFilters(self, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14)

	if shouldDiscardMessage then
		return true
	end

	-- The client already decorated the ping sender, including any role text.
	if type == "PING" then
		local prefix = string.format(ChatFrameUtil.GetOutMessageFormatKey(type), arg2)
		self:AddMessage(prefix .. arg1, info.r, info.g, info.b, info.id)
		return true
	end

	local coloredName = private.GetDecoratedSenderName(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14, discordInfo)

	local channelLength = strlen(arg4)

	if type == "VOICE_TEXT" and not GetCVarBool("speechToText") then
		return
	elseif ((type == "COMMUNITIES_CHANNEL") or ((strsub(type, 1, 7) == "CHANNEL") and (type ~= "CHANNEL_LIST"))) then
		local newInfoType = "CHANNEL" .. arg8
		if newInfoType then
			info = ChatTypeInfo[newInfoType]
		end
	end

	local chatGroup = ChatFrameUtil.GetChatCategory(type)
	local chatTarget = GetChatTarget(chatGroup, arg2, arg8)

	if (type == "SYSTEM" or type == "SKILL" or type == "CURRENCY" or type == "MONEY" or
		type == "OPENING" or type == "TRADESKILLS" or type == "PET_INFO" or type == "TARGETICONS" or type == "BN_WHISPER_PLAYER_OFFLINE" or type == "COLLECTED_APPEARANCE") then
		self:AddMessage(arg1, info.r, info.g, info.b, info.id)
	elseif (type == "LOOT") then
		self:AddMessage(arg1, info.r, info.g, info.b, info.id)
	elseif (strsub(type, 1, 7) == "COMBAT_") then
		self:AddMessage(arg1, info.r, info.g, info.b, info.id)
	elseif (strsub(type, 1, 6) == "SPELL_") then
		self:AddMessage(arg1, info.r, info.g, info.b, info.id)
	elseif (strsub(type, 1, 10) == "BG_SYSTEM_") then
		self:AddMessage(arg1, info.r, info.g, info.b, info.id)
	elseif (strsub(type, 1, 11) == "ACHIEVEMENT") then
		self:AddMessage(arg1:format(private.GetPlayerLink(arg2, ("[%s]"):format(coloredName))), info.r, info.g, info.b, info.id)
	elseif (strsub(type, 1, 18) == "GUILD_ACHIEVEMENT") then
		local message = arg1:format(private.GetPlayerLink(arg2, ("[%s]"):format(coloredName)))
		self:AddMessage(message, info.r, info.g, info.b, info.id)
	elseif (type == "IGNORED") then
		self:AddMessage(string.format(CHAT_IGNORED, arg2), info.r, info.g, info.b, info.id)
	elseif (type == "FILTERED") then
		self:AddMessage(string.format(CHAT_FILTERED, arg2), info.r, info.g, info.b, info.id)
	elseif (type == "RESTRICTED") then
		self:AddMessage(CHAT_RESTRICTED_TRIAL, info.r, info.g, info.b, info.id)
	elseif (type == "CHANNEL_LIST") then
		if (channelLength > 0) then
			self:AddMessage(string.format(ChatFrameUtil.GetOutMessageFormatKey(type) .. arg1, tonumber(arg8), arg4), info.r, info.g, info.b, info.id)
		else
			self:AddMessage(arg1, info.r, info.g, info.b, info.id)
		end
	elseif type == "CHANNEL_NOTICE_USER" or type == "CHANNEL_NOTICE" then
		-- SplitChatMessage has already formatted the notice without allocating history IDs.
		if private.nativeWhisperReplies then
			info = private.SplitMessage.INFO
			self:AddMessage(private.SplitMessage.MESSAGE, info.r, info.g, info.b, info.id)
			return true
		end
		return
	elseif (type == "BN_INLINE_TOAST_ALERT") then
		return
	elseif (type == "BN_INLINE_TOAST_BROADCAST") then
		if (arg1 ~= "") then
			arg1 = C_StringUtil.RemoveContiguousSpaces(arg1)
			local linkDisplayText = ("[%s]"):format(arg2)
			local playerLink = private.GetBNPlayerLink(arg2, linkDisplayText, arg13, arg11, ChatFrameUtil.GetChatCategory(type), 0)
			self:AddMessage(string.format(BN_INLINE_TOAST_BROADCAST, playerLink, arg1), info.r, info.g, info.b, info.id)
		end
	elseif (type == "BN_INLINE_TOAST_BROADCAST_INFORM") then
		if (arg1 ~= "") then
			self:AddMessage(BN_INLINE_TOAST_BROADCAST_INFORM, info.r, info.g, info.b, info.id)
		end
	else
		local playerName, lineID, bnetIDAccount = arg2, arg11, arg13

		local function MessageFormatter(msg)
			-- Add AFK/DND flags
			local pflag = ChatFrameUtil.GetPFlag(arg6, arg7, arg8)

			if (type == "WHISPER_INFORM" and GMChatFrame_IsGM and GMChatFrame_IsGM(arg2)) then
				return
			end

			local showLink = 1
			if (strsub(type, 1, 7) == "MONSTER" or strsub(type, 1, 9) == "RAID_BOSS") then
				showLink = nil
			else
				msg = C_StringUtil.EscapeLuaFormatString(msg)
			end

			-- Search for icon links and replace them with texture links.
			msg = C_ChatInfo.ReplaceIconAndGroupExpressions(msg, arg17, not ChatFrameUtil.CanChatGroupPerformExpressionExpansion(chatGroup)) -- If arg17 is true, don't convert to raid icons

			--Remove groups of many spaces
			msg = C_StringUtil.RemoveContiguousSpaces(msg, 4)

			local playerLink
			local playerLinkDisplayText = coloredName
			local relevantDefaultLanguage = self.defaultLanguage
			if ((type == "SAY") or (type == "YELL")) then
				relevantDefaultLanguage = self.alternativeDefaultLanguage
			end
			local usingDifferentLanguage = (arg3 ~= "") and (arg3 ~= relevantDefaultLanguage)
			local usingEmote = (type == "EMOTE") or (type == "TEXT_EMOTE")

			if (usingDifferentLanguage or not usingEmote) then
				playerLinkDisplayText = ("[%s]"):format(coloredName)
			end

			local isCommunityType = type == "COMMUNITIES_CHANNEL"
			if (isCommunityType) then
				local isBattleNetCommunity = bnetIDAccount ~= nil
				local messageInfo, clubId, streamId = C_Club.GetInfoFromLastCommunityChatLine()
				if (messageInfo ~= nil) then
					if (isBattleNetCommunity) then
						playerLink = private.GetBNPlayerCommunityLink(playerName, playerLinkDisplayText, bnetIDAccount, clubId, streamId, messageInfo.messageId.epoch, messageInfo.messageId.position)
					else
						playerLink = private.GetPlayerCommunityLink(playerName, playerLinkDisplayText, clubId, streamId, messageInfo.messageId.epoch, messageInfo.messageId.position)
					end
				else
					playerLink = playerLinkDisplayText
				end
			else
				if (type == "BN_WHISPER" or type == "BN_WHISPER_INFORM") then
					playerLink = private.GetBNPlayerLink(playerName, playerLinkDisplayText, bnetIDAccount, lineID, chatGroup, chatTarget)
				elseif ( (type == "GUILD_DISCORD" or type == "GUILD") and isFromDiscord ) then
					playerLink = private.GetDiscordUserLink(playerLinkDisplayText, bnetIDAccount, discordInfo.userID, lineID, chatGroup, chatTarget)
				else
					playerLink = private.GetPlayerLink(playerName, playerLinkDisplayText, lineID, chatGroup, chatTarget)
				end
			end

			local message = msg
			-- isMobile
			if arg14 then
				message = ChatFrameUtil.GetMobileEmbeddedTexture(info.r, info.g, info.b) .. message
			end

			if isFromDiscord and not issecretvalue(discordInfo.fromDiscord) then
				message = ChatFrameUtil.FormatDiscordMessage(discordInfo, message)
			end

			local outMsg
			if (usingDifferentLanguage) then
				local languageHeader = "[" .. arg3 .. "] "
				if showLink then
					outMsg = string.format(ChatFrameUtil.GetOutMessageFormatKey(type) .. languageHeader .. message, pflag .. playerLink)
				else
					outMsg = string.format(ChatFrameUtil.GetOutMessageFormatKey(type) .. languageHeader .. message, pflag .. arg2)
				end
			else
				if not showLink then
					if (type == "TEXT_EMOTE") then
						outMsg = message
					else
						outMsg = string.format(ChatFrameUtil.GetOutMessageFormatKey(type) .. message, pflag .. arg2, arg2)
					end
				else
					if (type == "EMOTE") then
						outMsg = string.format(ChatFrameUtil.GetOutMessageFormatKey(type) .. message, pflag .. playerLink)
					elseif (type == "TEXT_EMOTE") then
						outMsg = message
					elseif (type == "GUILD_ITEM_LOOTED") then
						outMsg = string.gsub(message, "$s", private.GetPlayerLink(arg2, playerLinkDisplayText))
					elseif (type == "GUILD_DISCORD" and isFromDiscord) then
						outMsg = string.format(ChatFrameUtil.GetOutMessageFormatKey(type) .. message, pflag .. " " .. playerLink)
					else
						outMsg = string.format(ChatFrameUtil.GetOutMessageFormatKey(type) .. message, pflag .. playerLink)
					end
				end
			end

			-- Add Channel
			if (channelLength > 0) then
				outMsg = "|Hchannel:channel:" .. arg8 .. "|h[" .. private.ResolvePrefixedChannelName(arg4) .. "]|h " .. outMsg
			end

			return outMsg
		end

		local isChatLineCensored = C_ChatInfo.IsChatLineCensored(lineID)
		local msg = isChatLineCensored and arg1 or MessageFormatter(arg1)
		local accessID = 0
		local typeID = 0

		-- The message formatter is captured so that the original message can be reformatted when a censored message
		-- is approved to be shown.
		local eventArgs = SafePack(...)
		self:AddMessage(msg, info.r, info.g, info.b, info.id, accessID, typeID, event, eventArgs, MessageFormatter)
	end

	-- The native frame also plays the whisper alert unless inline whispers are suppressed.
	if (type == "WHISPER" or type == "BN_WHISPER") and
		not (private.nativeWhisperReplies and GetCVar("whisperMode") ~= "popout") then
		if private.IsModernAPI and ChatFrameUtil.SetLastTellTarget and not issecretvalue(arg2) and arg2 and arg2 ~= "" then
			-- Blizzard may compare against a previously secret target. Keep alerts working if it fails.
			pcall(ChatFrameUtil.SetLastTellTarget, arg2, type)
		end

		if (not self.tellTimer or (GetTime() > self.tellTimer)) then
			PlaySound(SOUNDKIT.TELL_MESSAGE)
		end
		self.tellTimer = GetTime() + ChatFrameConstants.WhisperSoundAlertCooldown

		-- We don't flash the app icon for front end chat for now.
		if FlashClientIcon then
			FlashClientIcon()
		end
	end

	ChatFrameUtil.FlashTabIfNotShown(self, info, type, chatGroup, chatTarget)

	return true
end
