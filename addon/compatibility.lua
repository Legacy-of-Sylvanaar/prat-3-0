local _, private = ...

-- Blizzard also registers ordinary slash handlers that call protected APIs.
-- Leave those and secure commands to native Alt+Arrow history.
function private.NeedsNativeHistory(line)
	local command = line:match("^/%S+")
	if not command then
		return false
	end

	-- Saved lines may include a channel prefix and whisper target.
	local channel = hash_ChatTypeInfoList and hash_ChatTypeInfoList[strupper(command)]
	local info = channel and ChatTypeInfo[channel]
	if channel == "WHISPER" or channel == "SMART_WHISPER" then
		command = line:match("^/%S+%s+%S+%s+(/%S+)")
	elseif (info and not info.ignoreChatTypeProcessing) or command:match("^/%d+$") then
		command = line:match("^/%S+%s+(/%S+)")
	end
	if not command then
		return false
	end

	local handlers, key = _G.hash_SlashCmdList, strupper(command)
	return IsSecureCmd(command) or (handlers and handlers[key] and issecurevariable and issecurevariable(handlers, key))
end
