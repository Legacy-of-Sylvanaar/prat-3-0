local _, private = ...

local pairs, ipairs = pairs, ipairs
local tinsert, tremove, tconcat = table.insert, table.remove, table.concat

function private.BuildLink(linktype, data, text, color, link_start, link_end)
	return "|cff" .. (color or "ffffff") .. "|H" .. linktype .. ":" .. data .. "|h" .. (link_start or "[") .. text .. (link_end or "]") .. "|h|r"
end

function private.FormatLink(linkType, linkDisplayText, ...)
	local linkFormatTable = { ("|H%s"):format(linkType), ... }
	local returnLink = tconcat(linkFormatTable, ":")
	if linkDisplayText then
		return returnLink .. ("|h%s|h"):format(linkDisplayText)
	end
	return returnLink .. "|h"
end

do
	local LinkRegistry = {}
	private.UseLinkHandlers = LinkUtil and LinkUtil.RegisterLinkHandler ~= nil and LinkUtil.IsLinkHandlerRegistered ~= nil

	local function GetLegacyLinkFrame()
		for _, frame in pairs(private.HookedFrames) do
			if frame:IsMouseOver() and frame:IsVisible() then
				return frame
			end
		end
	end

	local function DispatchLink(linkType, link, frame, ...)
		for _, entry in ipairs(LinkRegistry) do
			if entry.linkid == linkType then
				if not private.UseLinkHandlers then
					frame = GetLegacyLinkFrame()
				end
				-- Prat handlers return false to stop further processing.
				if entry.linkfunc(entry.handler, link, frame, ...) == false then
					return true
				end
			end
		end
		return false
	end

	local function HandleLink(link, _, linkData, contextData)
		-- SetItemRef handles modified clicks after LinkUtil.ProcessLink.
		if not IsModifiedClick() and DispatchLink(linkData.type, link, contextData and contextData.frame) then
			return LinkProcessorResponse.Handled
		end
		return LinkProcessorResponse.Unhandled
	end

	-- linktype = { linkid, linkfunc, handler }
	function private.RegisterLinkType(linktype, who)
		if linktype and linktype.linkid and linktype.linkfunc then
			-- Blizzard keeps handlers for the UI session, even when a module is disabled.
			if private.UseLinkHandlers and not LinkUtil.IsLinkHandlerRegistered(linktype.linkid) then
				LinkUtil.RegisterLinkHandler(linktype.linkid, HandleLink)
			end
			linktype.owner = who

			tinsert(LinkRegistry, linktype)

			return #LinkRegistry
		end
	end

	function private.UnregisterAllLinkTypes(who)
		for i = #LinkRegistry, 1, -1 do
			if LinkRegistry[i].owner == who then
				private.UnregisterLinkType(i)
			end
		end
	end

	function private.UnregisterLinkType(idx)
		tremove(LinkRegistry, idx)
	end

	function private.SetHyperlinkHook(hooks, tooltip, link, ...)
		if DispatchLink(link:match("^[^:]+"), link, nil, ...) then
			return false
		end
		return hooks.SetHyperlink(tooltip, link, ...)
	end
end
