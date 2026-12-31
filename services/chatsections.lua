local _, private = ...

local Chat_GetChatCategory = Chat_GetChatCategory or ChatFrameUtil.GetChatCategory
local ChatFrame_GetMentorChannelStatus = ChatFrame_GetMentorChannelStatus or ChatFrameUtil.GetMentorChannelStatus
local ChatFrame_GetMobileEmbeddedTexture = ChatFrame_GetMobileEmbeddedTexture or ChatFrameUtil.GetMobileEmbeddedTexture
local MAX_WOW_CHAT_CHANNELS = MAX_WOW_CHAT_CHANNELS or Constants.ChatFrameConstants.MaxChatChannels

local issecretvalue = issecretvalue or function() return false end
local canaccesstable = canaccesstable or function() return true end

local string = string
local setmetatable = setmetatable
local pairs, ipairs = pairs, ipairs
local tinsert, tremove, wipe = table.insert, table.remove, table.wipe
local tostring = tostring
local strsub, strlower, strupper, strlen = string.sub, string.lower, string.upper, string.len
local next = next

local RunMessageEventFilters
if ChatFrameUtil.ProcessMessageEventFilters then
	RunMessageEventFilters = ChatFrameUtil.ProcessMessageEventFilters
else
	RunMessageEventFilters = function(frame, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14, arg15, arg16, arg17)
		local filter = false
		local chatFilters = ChatFrame_GetMessageEventFilters(event)
		if chatFilters then
			local newarg1, newarg2, newarg3, newarg4, newarg5, newarg6, newarg7, newarg8, newarg9, newarg10, newarg11, newarg12, newarg13, newarg14
			for _, filterFunc in next, chatFilters do
				filter, newarg1, newarg2, newarg3, newarg4, newarg5, newarg6, newarg7, newarg8, newarg9, newarg10, newarg11, newarg12, newarg13, newarg14 = filterFunc(frame, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14)
				if filter then
					return true
				elseif newarg1 then
					arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14 = newarg1, newarg2, newarg3, newarg4, newarg5, newarg6, newarg7, newarg8, newarg9, newarg10, newarg11, newarg12, newarg13, newarg14
				end
			end
		end

		return filter, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14, arg15, arg16, arg17
	end
end

-- This is the structure of the chat message once it is split
-- section delimiters are uppercase inside and lower case outside
local SplitMessageSrc = {
	-- todo, incidicate which module uses which field, and remove unused fields
	PRE = "",
	nN = "",
	CHANLINK = "",
	NN = "",
	cC = "",
	CHANNELNUM = "",
	CC = "",
	CHANNEL = "",
	Cc = "",
	TYPEPREFIX = "",
	Nn = "",
	fF = "",
	FLAG = "",
	Ff = "",
	pP = "",
	lL = "", -- link start
	PLAYERLINK = "",
	PLAYERLINKRAW = "",
	PLAYERLINKDATA = "",
	LL = "", -- link text start
	PLAYER = "",
	NONPLAYER = "",
	sS = "",
	SERVER = "",
	Ss = "",
	Ll = "", -- link text end
	Pp = "",
	TYPEPOSTFIX = "",
	mM = "",
	gG = "",
	LANGUAGE = "",
	Gg = "",
	MOBILE = "",
	MESSAGE = "",
	Mm = "",
	POST = "",
}

local SplitMessageIdx = {
	"PRE",
	"nN",
	"CHANLINK",
	"NN",
	"cC",
	"CHANNELNUM",
	"CC",
	"CHANNEL",
	"Cc",
	"TYPEPREFIX",
	"Nn",
	"fF",
	"FLAG",
	"Ff",
	"PINGPREFIX",
	"pP",
	"TIMERUNNER",
	"lL",
	"PLAYERLINK",
	"PLAYERLINKDATA",
	"LL",
	"PLAYER",
	"NONPLAYER",
	"sS",
	"SERVER",
	"Ss",
	"Ll",
	"Pp",
	"PINGSUFFIX",
	"TYPEPOSTFIX",
	"mM",
	"gG",
	"LANGUAGE",
	"Gg",
	"MOBILE",
	"MESSAGE",
	"Mm",
	"POST",
}

private.SplitMessage = {}
local SplitMessageOrg = {}

private.SplitMessageOut = {
	MESSAGE = "",
	TYPE = "",
	TARGET = "",
	CHANNEL = "",
	LANGUAGE = "",
}

setmetatable(SplitMessageOrg, {
	__index = SplitMessageSrc
})

setmetatable(private.SplitMessage, {
	__index = SplitMessageOrg
})

local function GetMessageItemIdx(itemname)
	for i, v in ipairs(SplitMessageIdx) do
		if v == itemname then
			return i
		end
	end

	return 0
end

local function ClearChatSections(message)
	wipe(message)
end

local function safestr(s)
	return s or ""
end

function private.BuildChatText(message)
	local out = ''
	for _, v in ipairs(SplitMessageIdx) do
		if message[v] then
			out = out .. message[v]
		end
	end
	return out
end

function private.RegisterMessageItem(itemname, anchorvar, relativepos)
	--[[ RegisterMessageItem:

	API to allow other modules to inject new items into the components
	making up a chat message. Primarily intended to help resolve
	conflicts between modules.

	 - itemname = name of the variable to be injected

	 - aftervar = the position in the chat message after which the item will be displayed

	 - relativepos = "before" or "after"
	Leave aftervar blank to position the item at the beginning of the list.

	If you would like to change the item's position in the chat message,
	call :RegisterMessageItem() again with a different value for aftervar.

	Example:
	--------

	The mod Prat_ExampleMod counts the number of times people
	say the word "Example" and you would like to display the count
	for a player before their name in a chat message. Default chat
	message structure contains:

		... cC CHANNEL Cc .. pP PLAYER Pp ...

	This means that the module should use the following:

		RegisterMessageItem('NUMEXAMPLES', 'Cc')

	Which would then alter the structure of chat messages to be:

		.. CHANNEL Cc .. NUMEXAMPLES .. pP PLAYER ...

	]]

	local pos = 1

	if SplitMessageSrc[itemname] then
		local oldpos = GetMessageItemIdx(itemname)
		if oldpos ~= 0 then
			tremove(SplitMessageIdx, oldpos)
		end
	end

	if anchorvar then
		pos = GetMessageItemIdx(anchorvar) + (relativepos == "before" and 0 or 1)
	end

	tinsert(SplitMessageIdx, pos, itemname)
	SplitMessageSrc[itemname] = ""
end

local function MaskPingMarkup(markup)
	return string.rep(" ", #markup)
end

-- Forever's roster cache uses the full name. The ping GUID can be missing
-- or resolve to just the first name, even when both names are displayed.
local function ForeverPingName(visible)
	local words = "([%a\128-\255]+ [%a\128-\255]+)"
	local name = visible:match("%[" .. words .. "%]") or visible:match("^%s*" .. words .. "%s*$")
	if name then
		return name
	end

	-- For role-decorated senders, match the complete name from the group.
	local raid = IsInRaid()
	for i = 0, raid and GetNumGroupMembers() or GetNumSubgroupMembers() do
		local unit = i == 0 and "player" or (raid and "raid" or "party") .. i
		local member = GetUnitName(unit)
		if not issecretvalue(member) and member and member:find(" ", 1, true) and visible:find(member, 1, true) then
			return member
		end
	end
end

-- Pings share one event for leaders and members. Compare against the
-- current leader so a change of leadership applies to the next ping.
local function IsPingFromLeader(guid, fullName)
	local raid = IsInRaid()
	for i = 0, raid and GetNumGroupMembers() or GetNumSubgroupMembers() do
		local unit = i == 0 and "player" or (raid and "raid" or "party") .. i
		local leader = UnitIsGroupLeader(unit)
		if not issecretvalue(leader) and leader then
			if guid and guid ~= "" and guid ~= "0000000000000000" then
				local leaderGUID = UnitGUID(unit)
				if not issecretvalue(leaderGUID) and leaderGUID then
					return guid == leaderGUID
				end
			end

			local name = GetUnitName(unit, not private.IsForever)
			return not issecretvalue(name) and name == fullName
		end
	end
	return false
end

-- Ping senders can include localized role text. Only put the actual name
-- in the player link and leave the surrounding text outside its brackets.
local function SplitPingSender(s, sender, guid)
	if issecretvalue(sender) or issecretvalue(guid) or not sender or sender == "" then
		return
	end

	-- A readable group ping still gets its channel tag if the name lookup fails.
	if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
		s.PINGCHANNEL = "INSTANCE_CHAT"
	elseif IsInRaid() then
		s.PINGCHANNEL = "RAID"
	elseif IsInGroup() then
		s.PINGCHANNEL = "PARTY"
	else
		return
	end

	local target, server = sender:match("|Hplayer:([^:|%-]+)%-?([^:|]*)")
	sender = sender:gsub("|Hplayer:[^|]+|h(.-)|h", "%1")
	-- Mask icon names and color codes without changing byte offsets.
	local visible = sender:gsub("|A.-|a", MaskPingMarkup):gsub("|T.-|t", MaskPingMarkup)
	visible = visible:gsub("|c%x%x%x%x%x%x%x%x", MaskPingMarkup):gsub("|r", MaskPingMarkup)
	local name, realm
	if private.IsForever then
		name = ForeverPingName(visible)
	end
	if not name and guid and guid ~= "" and guid ~= "0000000000000000" then
		name, realm = select(6, GetPlayerInfoByGUID(guid))
	end
	if issecretvalue(name) or issecretvalue(realm) then
		return
	end
	if not name or name == "" then
		-- A player link or plain name can still be colored from the roster cache.
		name, realm = target, server
		if not name then
			name, realm = sender:match("^([%a\128-\255]+)%-([%a\128-\255]+)$")
		end
		name = name or sender:match("^[%a\128-\255]+$")
		if not name then
			return
		end
	end

	local fullName = name
	if not private.IsForever and realm and realm ~= "" then
		fullName = name .. "-" .. realm
	end
	local first, last = visible:find(fullName, 1, true)
	if not first then
		first, last = visible:find(name, 1, true)
	end
	if not first or visible:sub(1, first - 1):find("[%a\128-\255]$") or visible:sub(last + 1):find("^[%a\128-\255]") then
		return
	end
	if first > 1 and sender:sub(first - 1, first - 1) == "[" and sender:sub(last + 1, last + 1) == "]" then
		first, last = first - 1, last + 1
	end
	s.PINGPREFIX = sender:sub(1, first - 1)
	s.PINGSUFFIX = sender:sub(last + 1)
	if IsPingFromLeader(guid, fullName) then
		s.PINGCHANNEL = s.PINGCHANNEL .. "_LEADER"
	end
	return fullName
end

function private.SplitChatMessage(frame, event, ...)
	local arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14, _, arg16, arg17, discordInfo = ...
	local isSecret = issecretvalue(arg1)

	if (strsub((event or ""), 1, 8) == "CHAT_MSG") then
		local type = strsub(event, 10)

		if (arg16) then
			-- hiding sender in letterbox: do NOT even show in chat window (only shows in cinematic frame)
			return true
		end

		-- Empty CHAT_MSG_SYSTEM hack
		if type == "SYSTEM" and not isSecret and arg1 == "" then
			return true
		end

		local info
		local isFromDiscord = discordInfo and not issecretvalue(discordInfo.userID) and discordInfo.userID and discordInfo.userID ~= 0

		local coloredName
		if type ~= "PING" then
			coloredName = private.GetDecoratedSenderName(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14, discordInfo)
		end
		local channelLength = arg4 and strlen(arg4) or 0
		local infoType = type
		if ((type == "COMMUNITIES_CHANNEL") or ((strsub(type, 1, 7) == "CHANNEL") and (type ~= "CHANNEL_LIST") and ((not isSecret and arg1 ~= "INVITE") or (type ~= "CHANNEL_NOTICE_USER")))) then
			local found = 0
			for index, value in pairs(frame.channelList) do
				if (channelLength > strlen(value)) then
					-- arg9 is the channel name without the number in front...
					if (((arg7 > 0) and (frame.zoneChannelList[index] == arg7)) or (strupper(value) == strupper(arg9))) then
						found = 1
						infoType = "CHANNEL" .. arg8
						info = ChatTypeInfo[infoType]
						break
					end
				end
			end
			if ((found == 0) or not info) then
				return true
			end
		end

		ClearChatSections(SplitMessageOrg)
		ClearChatSections(private.SplitMessage)

		local s = SplitMessageOrg

		s.LINE_ID = arg11
		s.INFOTYPE = infoType
		info = ChatTypeInfo[infoType]
		-- blizzard bug, arg2 (player name) can have an extra space
		if not isSecret and not issecretvalue(arg2) and arg2 then
			arg2 = arg2:trim()
		end

		s.GUID = arg12

		s.ARGS = {
			...
		}

		local kill, newarg1, newarg2, newarg3, newarg4, newarg5, newarg6, newarg7, newarg8, newarg9, _, newarg11, newarg12, newarg13, newarg14 = RunMessageEventFilters(frame, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12, arg13, arg14)
		if kill then
			return true
		end
		if newarg1 ~= nil then
			arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, _, arg11, arg12, arg13, arg14 = newarg1, newarg2, newarg3, newarg4, newarg5, newarg6, newarg7, newarg8, newarg9, _, newarg11, newarg12, newarg13, newarg14
		end

		s.CHATTYPE = type
		s.EVENT = event
		local chatGroup = Chat_GetChatCategory(type)
		s.CHATGROUP = chatGroup

		local chatTarget
		if (chatGroup == "CHANNEL" or chatGroup == "BN_CONVERSATION") then
			chatTarget = issecretvalue(arg8) and arg8 or tostring(arg8)
		elseif (chatGroup == "WHISPER" or chatGroup == "BN_WHISPER") then
			if (not issecretvalue(arg2)) and strsub(arg2, 1, 2) ~= "|K" then
				chatTarget = strupper(arg2)
			else
				chatTarget = arg2
			end
		end

		s.CHATTARGET = chatTarget
		s.MESSAGE = isSecret and arg1 or safestr(arg1):gsub("^%s*(.-)%s*$", "%1") -- trim spaces

		if
			not issecretvalue(s.CHATGROUP) and not issecretvalue(s.CHATTARGET)
			and not issecretvalue(frame.chatType) and not issecretvalue(frame.chatTarget)
			and FCFManager_ShouldSuppressMessage(frame, s.CHATGROUP, s.CHATTARGET)
		then
			s.DONOTPROCESS = true
		end

		if not issecretvalue(arg2) and (chatGroup == "WHISPER" or chatGroup == "BN_WHISPER") then
			if frame.privateMessageList and not issecretvalue(frame.privateMessageList) and canaccesstable(frame.privateMessageList) and not frame.privateMessageList[strlower(arg2)] then
				s.DONOTPROCESS = true
			elseif frame.excludePrivateMessageList and not issecretvalue(frame.excludePrivateMessageList) and canaccesstable(frame.excludePrivateMessageList) and frame.excludePrivateMessageList[strlower(arg2)] then
				s.DONOTPROCESS = true
			end
		elseif not issecretvalue(arg8) and chatGroup == "BN_CONVERSATION" then
			if frame.bnConversationList and not issecretvalue(frame.bnConversationList) and canaccesstable(frame.bnConversationList) and not frame.bnConversationList[arg8] then
				s.DONOTPROCESS = true
			elseif frame.excludeBNConversationList and not issecretvalue(frame.excludeBNConversationList) and canaccesstable(frame.excludeBNConversationList) and frame.excludeBNConversationList[arg8] then
				s.DONOTPROCESS = true
			end
		end

		if type == "PING" then
			local sender = not isSecret and SplitPingSender(s, arg2, arg12)
			if not sender then
				s.NONPLAYER = arg2
			end
			arg2 = sender or ""
		end

		local chatget = _G["CHAT_" .. (s.PINGCHANNEL or type) .. "_GET"]
		if chatget then
			local chatlink = chatget:match("|H(channel:[^|]-)|h[^|]-|h")

			if chatlink then
				s.CHANLINK = chatlink
				s.nN = "|H"
				s.NN = "|h"
				s.Nn = "|h"

				chatget = chatget:gsub("|Hchannel:[^|]-|h([^|]-)|h", "%1")
			end

			s.TYPEPREFIX, s.TYPEPOSTFIX = string.match(chatget, "(.*)%%s(.*)")
		end

		s.TYPEPOSTFIX = safestr(s.TYPEPOSTFIX)
		s.TYPEPREFIX = safestr(s.TYPEPREFIX)

		arg2 = isSecret and arg2 or safestr(arg2)
		if type == "SYSTEM" or type == "LOOT" then -- luacheck: ignore 542
			-- These messages already contain their complete display text.
		elseif type == "MONSTER_EMOTE" then
			-- The emote is already a format string, including the sender placeholder.
			local ok, text = pcall(string.format, s.MESSAGE, arg2, arg2)
			if ok then
				s.MESSAGE = text
			elseif not issecretvalue(s.MESSAGE) and not issecretvalue(arg2) then
				-- A chat filter may have introduced a literal percent sign.
				s.MESSAGE = s.MESSAGE:gsub("%%s", function() return arg2 end)
			end
		elseif (strsub(type, 1, 7) == "MONSTER" or type == "RAID_BOSS_EMOTE" or type == "CHANNEL_NOTICE" or type == "CHANNEL_NOTICE_USER") then
			s.NONPLAYER = arg2
		elseif (type == "GUILD_DISCORD" or type == "GUILD") and isFromDiscord and coloredName then
			-- Discord display names can contain markup characters. Only IDs belong in the link target.
			s.PLAYER = private.GetDiscordUserLink(("[%s]"):format(coloredName), arg13, discordInfo.userID, arg11, chatGroup, chatTarget)
		elseif isSecret and coloredName then
			local isCommunityType = type == "COMMUNITIES_CHANNEL"
			if strsub(type, 1, 11) == 'ACHIEVEMENT' or strsub(type, 1, 18) == 'GUILD_ACHIEVEMENT' then
				s.PLAYER = string.format("|Hplayer:%s|h%s|h", arg2, ("[%s]"):format(coloredName))
			elseif isCommunityType then
				local isBattleNetCommunity = arg13 ~= nil and (issecretvalue(arg13) or arg13 ~= 0)
				local messageInfo, clubId, streamId, _ = C_Club.GetInfoFromLastCommunityChatLine()
				if messageInfo ~= nil then
					if isBattleNetCommunity then
						s.PLAYER = private.GetBNPlayerCommunityLink(arg2, ("[%s]"):format(coloredName), arg13, clubId, streamId, messageInfo.messageId.epoch, messageInfo.messageId.position)
					else
						s.PLAYER = private.GetPlayerCommunityLink(arg2, ("[%s]"):format(coloredName), clubId, streamId, messageInfo.messageId.epoch, messageInfo.messageId.position)
					end
				else
					s.PLAYER = ("[%s]"):format(coloredName)
				end
			elseif type == "BN_WHISPER" or type == "BN_WHISPER_INFORM" then
				s.PLAYER = private.GetBNPlayerLink(arg2, ("[%s]"):format(coloredName), arg13, arg11, chatGroup, chatTarget)
			else
				s.PLAYER = private.GetPlayerLink(arg2, ("[%s]"):format(coloredName), arg11, chatGroup, chatTarget)
			end
		elseif not isSecret and strlen(arg2) > 0 then
			if type == "EMOTE" then
				s.lL = "|Hplayer:"
				s.PLAYERLINK = arg2
				s.LL = "|h"
				s.PLAYER = Ambiguate(arg2, "none"):match("([^%-]+)%-?(.*)")
				s.Ll = "|h"
			elseif type ~= "TEXT_EMOTE" then
				s.PLAYERLINK = arg2
				s.PLAYERLINKRAW = arg2

				--ambiguate guild chat names
				if (type == "GUILD") then
					arg2 = Ambiguate(arg2, "guild")
				else
					arg2 = Ambiguate(arg2, "none")
				end

				local plr, svr = arg2:match("([^%-]+)%-?(.*)")

				s.pP = "["
				s.lL = "|Hplayer:"

				s.LL = "|h"
				s.PLAYER = plr

				if svr and strlen(svr) > 0 then
					s.sS = "-"
					s.SERVER = svr
				end
				s.Ll = "|h"
				s.Pp = "]"

				local isCommunityType = type == "COMMUNITIES_CHANNEL"
				if not isCommunityType then
					if (type ~= "BN_WHISPER" and type ~= "BN_WHISPER_INFORM" and type ~= "BN_CONVERSATION") or arg2 == UnitName("player") --[[or presenceID]] then
						s.PLAYERLINKDATA = ":" .. safestr(arg11) .. ":" .. chatGroup .. (chatTarget and (":" .. chatTarget) or "")
					else
						s.lL = "|HBNplayer:"
						local battleTag, _
						if C_BattleNet and C_BattleNet.GetAccountInfoByID then
							battleTag = C_BattleNet.GetAccountInfoByID(arg13).battleTag
						else
							_, _, battleTag = BNGetFriendInfoByID(arg13)
						end
						s.PLAYERLINKDATA = ":" .. safestr(arg13) .. ":" .. safestr(arg11) .. ":" .. chatGroup .. ":" .. chatTarget .. (battleTag and (":" .. battleTag) or "")
						s.PRESENCE_ID = arg13
					end
				end
			end
		end

		-- If we are handling notices, format them like bliz
		if (type == "CHANNEL_NOTICE_USER") then
			s.NOTICE = arg1
			if issecretvalue(arg1) then
				s.MESSAGE = arg1
			else
				local globalstring = _G["CHAT_" .. arg1 .. "_NOTICE_BN"]
				local chatnotice
				if globalstring then
					chatnotice = globalstring:gsub("|Hchannel:CHANNEL[^|]-|h[^|]-|h", ""):trim()
				else
					globalstring = _G["CHAT_" .. arg1 .. "_NOTICE"]
					chatnotice = globalstring:gsub("|Hchannel:[^|]-|h[^|]-|h", ""):trim()
				end

				if strlen(arg5) > 0 then
					-- TWO users in this notice (E.G. x kicked y)
					if GetLocale() == "koKR" then
						s.MESSAGE = chatnotice:format("", "", arg2, arg5)
					else
						s.MESSAGE = chatnotice:format(arg2, arg5)
					end
				elseif (arg1 == "INVITE") then
					s.MESSAGE = chatnotice:format(arg4, arg2)
				else
					s.MESSAGE = chatnotice:format(arg2)
				end
			end
		elseif type == "CHANNEL_NOTICE" then
			local globalstring
			s.NOTICE = arg1
			if issecretvalue(arg1) then
				s.MESSAGE = arg1
			else
				if (arg1 == "TRIAL_RESTRICTED") then
					globalstring = CHAT_TRIAL_RESTRICTED_NOTICE_TRIAL
				else
					globalstring = _G["CHAT_" .. arg1 .. "_NOTICE_BN"]
					if (not globalstring) then
						globalstring = _G["CHAT_" .. arg1 .. "_NOTICE"]
						if not globalstring then
							error(("Missing global string for %q"):format("CHAT_" .. arg1 .. "_NOTICE"))
							return
						end
					end
				end
				s.MESSAGE = format(globalstring, arg8, private.ResolvePrefixedChannelName(arg4))
			end
		end

		arg6 = safestr(arg6)
		if strlen(arg6) > 0 then
			s.fF = ""

			if arg6 == "GM" or arg6 == "DEV" then
				-- Add Blizzard Icon if this was sent by a GM/DEV
				s.FLAG = "|TInterface\\ChatFrame\\UI-ChatIcon-Blizz:12:20:0:0:32:16:4:28:0:16|t "
			elseif arg6 == "GUIDE" and ChatFrame_GetMentorChannelStatus(Enum.PlayerMentorshipStatus.Mentor, C_ChatInfo.GetChannelRulesetForChannelID(arg7)) == Enum.PlayerMentorshipStatus.Mentor then
				-- Add guide text if the sender is a guide in the newcomer chat
				s.FLAG = NPEV2_CHAT_USER_TAG_GUIDE .. " "
			elseif arg6 == "NEWCOMER" then
				if ChatFrame_GetMentorChannelStatus(Enum.PlayerMentorshipStatus.Newcomer, C_ChatInfo.GetChannelRulesetForChannelID(arg7)) == Enum.PlayerMentorshipStatus.Newcomer then
					-- Add murloc icon for messages from new players in the newcomer chat
					s.FLAG = NPEV2_CHAT_USER_TAG_NEWCOMER
				end
			elseif arg6 == "DISCORD" then
				-- Add Discord Icon if  this was sent by DISCORD
				s.FLAG = CreateAtlasMarkup("UI-ChatIcon-Discord") .. " "
			else
				s.FLAG = _G["CHAT_FLAG_" .. arg6] or ""
			end

			s.Ff = ""
		end

		if not isSecret and arg12 and C_ChatInfo.IsTimerunningPlayer and C_ChatInfo.IsTimerunningPlayer(arg12) then
			s.TIMERUNNER = CreateAtlasMarkup("timerunning-glues-icon", 12, 12)
		else
			s.TIMERUNNER = ""
		end

		if arg14 then
			s.MOBILE = ChatFrame_GetMobileEmbeddedTexture(info.r, info.g, info.b)
		end

		arg3 = safestr(arg3)
		if ((strlen(arg3) > 0) and (arg3 ~= "Universal") and (arg3 ~= frame.defaultLanguage)) then
			s.gG = "["
			s.LANGUAGE = arg3
			s.Gg = "] "
		else
			s.LANGUAGE_NOSHOW = arg3
		end

		arg9 = safestr(arg9)
		if strlen(arg9) > 0 or chatGroup == "BN_CONVERSATION" then
			if strlen(safestr(arg8)) > 0 and arg8 > 0 then
				s.CC = ". "

				s.nN = "|H"
				s.NN = "|h"
				s.Nn = "|h"

				if chatGroup == "BN_CONVERSATION" then
					s.CHANLINK = "channel:BN_CONVERSATION:" .. arg8
				else
					s.CHANNELNUM = tostring(arg8)
					s.CHANLINK = "channel:channel:" .. tostring(arg8)
				end
			end

			if chatGroup == "BN_CONVERSATION" then
				s.cC = "["
				s.Cc = "] "
				s.CHANNELNUM = tostring(MAX_WOW_CHAT_CHANNELS + arg8)
				s.CHANNEL = CHAT_BN_CONVERSATION_SEND:match("%[%%d%. (.*)%]")
			elseif arg7 > 0 then
				s.cC = "["
				s.Cc = "] "
				s.CHANNEL = string.match(arg9, "(.*)%s%-%s.*")

				if s.CHANNEL:len() == 0 then
					s.CHANNEL = arg9
				end

				s.CHANNEL = safestr(s.CHANNEL)
			elseif chatGroup == "COMMUNITIES_CHANNEL" then
				s.cC = "["
				s.Cc = "] "
				local _chanName = private.ResolveChannelName(arg4)
				if issecretvalue(_chanName) then
					s.CHANNEL = _chanName
				else
					s.CHANNEL = private.ResolvePrefixedChannelName(arg4):match("%d%.%s+(.+)")
				end
			else
				if strlen(arg9) > 0 then
					s.CHANNEL = arg9
					s.cC = "["
					s.Cc = "] "
				end
			end
		end

		-- 2.4
		-- Search for icon links and replace them with texture links.
		local term

		if not isSecret then
			for tag in string.gmatch(arg1, "%b{}") do
				term = strlower(string.gsub(tag, "[{}]", ""))
				if (not arg17 and ICON_TAG_LIST[term] and ICON_LIST[ICON_TAG_LIST[term]]) then
					s.MESSAGE = string.gsub(s.MESSAGE, tag, ICON_LIST[ICON_TAG_LIST[term]] .. "0|t")
				elseif (GROUP_TAG_LIST[term]) then
					local groupIndex = GROUP_TAG_LIST[term]
					local groupList = "["
					for i = 1, GetNumGroupMembers() do
						local name, _, subgroup, _, _, classFileName = GetRaidRosterInfo(i)
						if (name and subgroup == groupIndex) then
							local t = RAID_CLASS_COLORS[classFileName]
							name = string.format("\124cff%.2x%.2x%.2x%s\124r", t.r * 255, t.g * 255, t.b * 255, name)
							groupList = groupList .. (groupList == "[" and "" or PLAYER_LIST_DELIMITER) .. name
						end
					end
					groupList = groupList .. "]"
					s.MESSAGE = string.gsub(s.MESSAGE, tag, groupList)
				end
			end
		end

		if not isSecret and (type == "SYSTEM" or strsub(type, 1, 11) == "ACHIEVEMENT" or strsub(type, 1, 11) == "TARGETICONS" or strsub(type, 1, 18) == "GUILD_ACHIEVEMENT") then
			if strsub(type, 1, 11) == "ACHIEVEMENT" or strsub(type, 1, 18) == "GUILD_ACHIEVEMENT" then
				s.MESSAGE = s.MESSAGE:format("")
			end

			local pl, p, rest = string.match(s.MESSAGE, "|Hplayer:(.-)|h%[(.-)%]|h(.+)")
			if pl and p then
				local plr, svr = pl:match("([^%-]+)%-?(.*)")
				s.pP = "["
				s.lL = "|Hplayer:"
				s.PLAYERLINK = pl
				s.PLAYERLINKRAW = pl
				s.LL = "|h"
				s.PLAYER = plr
				s.Ll = "|h"
				s.Pp = "]"
				s.MESSAGE = rest

				if svr and strlen(svr) > 0 then
					s.sS = "-"
					s.SERVER = svr
				end

				if arg11 then
					s.PLAYERLINKDATA = ":" .. safestr(arg11)
				end
			end
		end

		-- HistoryKeeper shares its next ID across all chat types. Allocating even
		-- a readable line from addon code can taint a later native whisper (#423).
		if not private.nativeWhisperReplies and not isSecret and not issecretvalue(chatTarget) then
			s.ACCESSID = ChatHistory_GetAccessID(chatGroup, chatTarget)
			if not issecretvalue(arg12) and not issecretvalue(arg13) then
				s.TYPEID = ChatHistory_GetAccessID(type, chatTarget, arg12 or arg13)
			end
		end

		private.SplitMessage.ORG = SplitMessageOrg

		s.INFO = info

		return private.SplitMessage, info
	end
end



