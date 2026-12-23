local _, private = ...

local issecretvalue = issecretvalue or function() return false end

function private.GetCommunityAndStreamFromChannel(communityChannel)
	local clubId, streamId = communityChannel:match("(%d+)%:(%d+)")
	return tonumber(clubId), tonumber(streamId)
end

function private.GetCommunityAndStreamName(clubId, streamId)
	local streamInfo = C_Club.GetStreamInfo(clubId, streamId)

	if streamInfo and (streamInfo.streamType == Enum.ClubStreamType.Guild or streamInfo.streamType == Enum.ClubStreamType.Officer) then
		return streamInfo.name
	end

	local streamName = streamInfo and streamInfo.name or ""

	local clubInfo = C_Club.GetClubInfo(clubId)
	if streamInfo and streamInfo.streamType == Enum.ClubStreamType.General then
		if not clubInfo then
			return ""
		end
		local _name = clubInfo.shortName or clubInfo.name
		if not issecretvalue(_name) then
			_name = ChatFrameUtil.TruncateToMaxLength(_name, ChatFrameConstants.TruncatedCommunityNameWithoutChannelLength)
		end
		return _name
	else
		if not clubInfo then
			return ""
		end
		local _name = clubInfo.shortName or clubInfo.name
		if not issecretvalue(_name) then
			_name = ChatFrameUtil.TruncateToMaxLength(_name, ChatFrameConstants.TruncatedCommunityNameLength)
		end
		return _name .. " - " .. streamName
	end
end

function private.ResolveChannelName(communityChannel)
	local clubId, streamId = private.GetCommunityAndStreamFromChannel(communityChannel)
	if not clubId or not streamId then
		return communityChannel
	end

	return private.GetCommunityAndStreamName(clubId, streamId)
end

function private.ResolvePrefixedChannelName(communityChannelArg)
	local prefix, communityChannel = communityChannelArg:match("(%d+. )(.*)")
	return prefix .. private.ResolveChannelName(communityChannel)
end

function private.GetDecoratedSenderName(event, ...)
	local _, senderName, _, _, _, _, _, channelIndex, _, _, _, senderGUID, _, _, discordInfo = ...
	local chatType = string.sub(event, 10)

	if string.find(chatType, "^WHISPER") then
		chatType = "WHISPER"
	end

	if string.find(chatType, "^CHANNEL") then
		chatType = "CHANNEL" .. channelIndex
	end

	local chatTypeInfo = ChatTypeInfo[chatType]
	local decoratedPlayerName = senderName

	-- Ambiguate guild chat names
	if chatType == "GUILD" then
		decoratedPlayerName = Ambiguate(decoratedPlayerName, "guild")
	else
		decoratedPlayerName = Ambiguate(decoratedPlayerName, "none")
	end

	if (discordInfo and not issecretvalue(discordInfo.userID) and discordInfo.userID ~= 0) then
		local shouldShowGlobalName = discordInfo.type == Enum.DiscordDisplayNameType.GlobalName
		if discordInfo.globalName and shouldShowGlobalName then
			-- Names of user from Discord have a fixed color
			return ChatFrameUtil.DiscordNameColorize(discordInfo.globalName)
		end
		senderGUID = discordInfo.lastOnlineGUID
		decoratedPlayerName = discordInfo.lastOnlineName
	end

	-- Add timerunning icon when necessary based on player guid
	if senderGUID and not issecretvalue(senderGUID) and C_ChatInfo.IsTimerunningPlayer(senderGUID) then
		decoratedPlayerName = TimerunningUtil.AddSmallIcon(decoratedPlayerName)
	end

	if senderGUID and chatTypeInfo and GetPlayerInfoByGUID ~= nil then
		local _, englishClass = GetPlayerInfoByGUID(senderGUID)
		if englishClass then
			local classColor = private.GetClassColor(englishClass)

			if classColor then
				decoratedPlayerName = classColor:WrapTextInColorCode(decoratedPlayerName)
			end
		end
	end

	if ChatFrameUtil.ProcessSenderNameFilters then
		decoratedPlayerName = ChatFrameUtil.ProcessSenderNameFilters(event, decoratedPlayerName, ...)
	end
	if decoratedPlayerName then
		if not issecretvalue(decoratedPlayerName) and decoratedPlayerName == "" then
			return decoratedPlayerName
		end
		return decoratedPlayerName
	end
end

local function SanitizeCommunityData(clubId, streamId, epoch, position)
	if type(clubId) == "number" then
		clubId = ("%.f"):format(clubId)
	end
	if type(streamId) == "number" then
		streamId = ("%.f"):format(streamId)
	end
	epoch = ("%.f"):format(epoch)
	position = ("%.f"):format(position)

	return clubId, streamId, epoch, position
end

function private.GetBNPlayerCommunityLink(playerName, linkDisplayText, bnetIDAccount, clubId, streamId, epoch, position)
	clubId, streamId, epoch, position = SanitizeCommunityData(clubId, streamId, epoch, position)
	return string.format("|HBNplayerCommunity:%s:%s:%s:%s:%s:%s|h%s|h", playerName, bnetIDAccount, clubId, streamId, epoch, position, linkDisplayText)
end

function private.GetPlayerCommunityLink(playerName, linkDisplayText, clubId, streamId, epoch, position)
	clubId, streamId, epoch, position = SanitizeCommunityData(clubId, streamId, epoch, position)
	return string.format("|HBNplayerCommunity:%s:%s:%s:%s:%s|h%s|h", playerName, clubId, streamId, epoch, position, linkDisplayText)
end

function private.GetPlayerLink(characterName, linkDisplayText, lineID, chatType, chatTarget)
	return string.format("|Hplayer:%s:%s:%s:%s|h%s|h", characterName, lineID or 0, chatType or 0, chatTarget or "", linkDisplayText)
end

function private.GetBNPlayerLink(name, linkDisplayText, bnetIDAccount, lineID, chatType, chatTarget)
	return string.format("|HBNplayer:%s:%s:%s:%s:%s|h%s|h", name, bnetIDAccount, lineID, chatType, chatTarget, linkDisplayText)
end

function private.GetDiscordUserLink(linkDisplayText, bnetIDAccount, discordUserID, lineID, chatGroup, chatTarget)
	return string.format("|Hdiscorduser:%s:%s:%s:%s:%s|h%s|h", bnetIDAccount, discordUserID, type(lineID) == "number" and lineID or 0, chatGroup, chatTarget or "", linkDisplayText)
end

-- Left alone, AceTab replaces the OnTabPressed script of the chat edit boxes, which makes Blizzard's own slash command
-- completion run as addon code. The completed text is then tainted, and protected commands like /guildinvite get blocked.
-- Blizzard calls ChatEdit_CustomTabPressed through securecall for exactly this purpose, so go through that instead.
-- Must be called before AceTab:RegisterTabCompletion.
local tabCompleteFrames = {}
local tabCompleteHooked = false
function private.PrepareTabCompletion(AceTab)
	if not ChatEdit_CustomTabPressed then
		return
	end

	for i = 1, NUM_CHAT_WINDOWS or Constants.ChatFrameConstants.MaxChatWindows do
		local editBox = _G["ChatFrame" .. i .. "EditBox"]
		if editBox and not editBox.hookedByAceTab3 then
			-- The same setup AceTab does, minus replacing the script
			editBox.hookedByAceTab3 = true
			editBox.at3curMatch = 0
			editBox.at3matches = {}
			tabCompleteFrames[editBox] = true
		end
	end

	if tabCompleteHooked then
		return
	end
	tabCompleteHooked = true

	local origCustomTabPressed = ChatEdit_CustomTabPressed
	function ChatEdit_CustomTabPressed(editBox, ...)
		if not tabCompleteFrames[editBox] then
			return origCustomTabPressed(editBox, ...)
		end

		local text = editBox:GetText()
		if text:sub(1, 1) == "/" then
			-- Never insert into a slash command, as that would taint it too. Blizzard only completes the command itself and
			-- drops anything typed after it, so once there is an argument, leave the text alone.
			return origCustomTabPressed(editBox, ...) or text:find("%s") ~= nil
		end

		if not AceTab:OnTabPressed(editBox) then
			return true
		end
		return origCustomTabPressed(editBox, ...)
	end
end
