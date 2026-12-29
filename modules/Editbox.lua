local _, private = ...
local ChatEdit_ChooseBoxForSend = ChatEdit_ChooseBoxForSend or ChatFrameUtil.ChooseBoxForSend
local ChatEdit_DeactivateChat = ChatEdit_DeactivateChat or ChatFrameUtil.DeactivateChat
local ChatEdit_GetActiveWindow = ChatEdit_GetActiveWindow or ChatFrameUtil.GetActiveWindow

Prat:AddModuleToLoad(function()
	local module = Prat:NewModule("Editbox", "AceHook-3.0")
	local PL = module.PL

	local Media = Prat.Media
	local backgrounds, borders, fonts = {}, {}, {}
	local originalFonts = {}

	local VALID_ATTACH_POINTS = {
		TOP = PL["Top"],
		BOTTOM = PL["Bottom"],
		FREE = PL["Free-floating"],
		LOCK = PL["Free-floating, Locked"]
	}

	function module:UpdateFont(editBox)
		if not editBox then
			for _, frameName in ipairs(CHAT_FRAMES) do
				local frame = _G[frameName .. "EditBox"]
				if frame then
					self:UpdateFont(frame)
				end
			end
			return
		end

		local font = Media:Fetch("font", self.db.profile.font)
		originalFonts[editBox] = originalFonts[editBox] or { editBox:GetFont() }
		local _, _, flags = editBox:GetFont()
		editBox:SetFont(font, self.db.profile.fontSize, flags)
		local header = _G[editBox:GetName() .. "Header"]
		if header then
			originalFonts[header] = originalFonts[header] or { header:GetFont() }
			local _, _, headerFlags = header:GetFont()
			header:SetFont(font, self.db.profile.fontSize, headerFlags)
		end
	end

	function module:UpdateBorderHook(editBox)
		local object, method = editBox, "UpdateHeader"
		if not editBox.UpdateHeader then
			object, method = "ChatEdit_UpdateHeader", nil
			if not ChatEdit_UpdateHeader then
				return
			end
		end
		if self.db.profile.colorByChannel then
			if not self:IsHooked(object, method) then
				if method then
					self:SecureHook(object, method, "SetBorderByChannel")
				else
					self:SecureHook(object, "SetBorderByChannel", true)
				end
			end
		elseif self:IsHooked(object, method) then
			self:Unhook(object, method)
		end
	end

	Prat:SetModuleOptions(module, {
		name = PL["Editbox"],
		desc = PL["Editbox options."],
		type = "group",
		args = {
			background = {
				type = "select",
				name = PL["Background texture"],
				desc = PL["Background texture"],
				values = backgrounds,
				get = function()
					return module.db.profile.background
				end,
				set = function(_, v)
					module.db.profile.background = v
					module:SetBackdrop()
				end
			},
			border = {
				type = "select",
				name = PL["Border texture"],
				desc = PL["Border texture"],
				values = borders,
				get = function()
					return module.db.profile.border
				end,
				set = function(_, v)
					module.db.profile.border = v
					module:SetBackdrop()
				end
			},
			backgroundColor = {
				type = "color",
				name = PL["Background color"],
				desc = PL["Background color"],
				hasAlpha = true,
				get = function()
					local c = module.db.profile.backgroundColor
					return c.r, c.g, c.b, c.a
				end,
				set = function(_, r, g, b, a)
					local c = module.db.profile.backgroundColor
					c.r, c.g, c.b, c.a = r, g, b, a
					module:SetBackdrop()
				end
			},
			borderColor = {
				type = "color",
				name = PL["Border color"],
				desc = PL["Border color"],
				hasAlpha = true,
				get = function()
					local c = module.db.profile.borderColor
					return c.r, c.g, c.b, c.a
				end,
				set = function(_, r, g, b, a)
					local c = module.db.profile.borderColor
					c.r, c.g, c.b, c.a = r, g, b, a
					module:SetBackdrop()
				end
			},
			inset = {
				type = "range",
				name = PL["Background Inset"],
				desc = PL["Background Inset"],
				min = 1,
				max = 64,
				step = 1,
				bigStep = 1,
				get = function()
					return module.db.profile.inset
				end,
				set = function(_, v)
					module.db.profile.inset = v
					module:SetBackdrop()
				end
			},
			tileSize = {
				type = "range",
				name = PL["Tile Size"],
				desc = PL["Tile Size"],
				min = 1,
				max = 64,
				step = 1,
				bigStep = 1,
				get = function()
					return module.db.profile.tileSize
				end,
				set = function(_, v)
					module.db.profile.tileSize = v
					module:SetBackdrop()
				end
			},
			edgeSize = {
				type = "range",
				name = PL["Edge Size"],
				desc = PL["Edge Size"],
				min = 1,
				max = 64,
				step = 1,
				bigStep = 1,
				get = function()
					return module.db.profile.edgeSize
				end,
				set = function(_, v)
					module.db.profile.edgeSize = v
					module:SetBackdrop()
				end
			},
			attach = {
				type = "select",
				name = PL["Attach to..."],
				desc = PL["Attach edit box to..."],
				get = function()
					return module.db.profile.attach
				end,
				values = VALID_ATTACH_POINTS,
				set = function(_, v)
					module.db.profile.attach = v
					module:SetAttach()
				end
			},
			colorByChannel = {
				type = "toggle",
				name = PL["Color border by channel"],
				desc = PL["Sets the frame's border color to the color of your currently active channel"],
				get = function()
					return module.db.profile.colorByChannel
				end,
				set = function(_, v)
					module.db.profile.colorByChannel = v
					for _, frameName in ipairs(CHAT_FRAMES) do
						module:UpdateBorderHook(_G[frameName .. "EditBox"])
					end
					module:SetBackdrop()
				end
			},
			useAltKey = {
				type = "toggle",
				name = PL["Use Alt key for cursor movement"],
				desc = PL["Requires the Alt key to be held down to move the cursor in chat"],
				get = function()
					return module.db.profile.useAltKey
				end,
				set = function(_, v)
					module.db.profile.useAltKey = v
					for _, frameName in ipairs(CHAT_FRAMES) do
						module:UpdateArrowKeys(_G[frameName .. "EditBox"])
					end
				end,
			},
			font = {
				type = "select",
				name = PL["Font"],
				desc = PL["Select the font to use for the edit box"],
				values = fonts,
				get = function()
					return module.db.profile.font
				end,
				set = function(_, v)
					module.db.profile.font = v
					module:UpdateFont()
				end
			},
			fontSize = {
				type = "range",
				name = PL["Font Size"],
				desc = PL["Set the edit box font size"],
				min = 6,
				max = 32,
				step = 1,
				get = function()
					return module.db.profile.fontSize
				end,
				set = function(_, v)
					module.db.profile.fontSize = v
					module:UpdateFont()
					module:UpdateHeight()
				end
			},
		},
	})

	Prat:SetModuleDefaults(module.name, {
		profile = {
			on = true,
			background = "Blizzard Tooltip",
			border = "Blizzard Tooltip",
			backgroundColor = { r = 0, g = 0, b = 0, a = 1 },
			borderColor = { r = 1, g = 1, b = 1, a = 1 },
			inset = 3,
			edgeSize = 12,
			tileSize = 16,
			height = 22,
			attach = "BOTTOM",
			colorByChannel = true,
			useAltKey = false,
			fontSize = select(2, ChatFrame1EditBox:GetFont()) or 12,
			font = (function()
				for _, frameName in ipairs(CHAT_FRAMES) do
					local ff = _G[frameName .. "EditBox"]
					local f = ff:GetFont()
					for k, v in pairs(Media:HashTable("font")) do
						if v == f then
							return k
						end
					end
				end
			end)()
		}
	})

	function module:LibSharedMedia_Registered()
		for _, v in pairs(Media:List("background")) do
			backgrounds[v] = v
		end
		for _, v in pairs(Media:List("border")) do
			borders[v] = v
		end
		for _, v in pairs(Media:List("font")) do
			fonts[v] = v
		end
	end

	local function MakePratEditbox(self, i)
		if not self.frames[i] then
			local parent = _G["ChatFrame" .. i .. "EditBox"]

			local frame = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate")
			frame:SetFrameStrata("DIALOG")
			frame:SetFrameLevel(parent:GetFrameLevel() - 1)
			frame:SetAllPoints(parent)
			frame:Hide()
			parent.pratFrame = frame
			self.frames[i] = frame

			parent.lDrag = CreateFrame("Frame", nil, parent)
			parent.lDrag:SetWidth(15)
			parent.lDrag:SetPoint("TOPLEFT", parent, "TOPLEFT")
			parent.lDrag:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT")
			parent.lDrag.left = true

			parent.rDrag = CreateFrame("Frame", nil, parent)
			parent.rDrag:SetWidth(15)
			parent.rDrag:SetPoint("TOPRIGHT", parent, "TOPRIGHT")
			parent.rDrag:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT")

			-- Backdrop hack
			if frame.SetupTextureCoordinates and issecretvalue then
				local setupTextureCoordinates = frame.SetupTextureCoordinates
				frame.SetupTextureCoordinates = function(f)
					if issecretvalue(f:GetWidth()) or issecretvalue(f:GetHeight()) or issecretvalue(f:GetEffectiveScale()) then
						return
					end
					return setupTextureCoordinates(f)
				end
			end
		end
	end

	local function ChatFrame_OnShow(chatFrame)
		if not Prat.IsGamepadUIEnabled() and GetCVar("chatStyle") ~= "classic" then
			ChatEdit_DeactivateChat(chatFrame.editBox)
			chatFrame.editBox:Hide()
		end
	end

	local function UpdateInputMode()
		if not module:IsEnabled() then
			return
		end

		local gamepad = Prat.IsGamepadUIEnabled()
		local active = ChatEdit_GetActiveWindow()
		for _, frameName in ipairs(CHAT_FRAMES) do
			local editBox = _G[frameName .. "EditBox"]
			if gamepad then
				editBox:EnableMouse(true)
			elseif editBox ~= active then
				module:ChatEdit_DeactivateChat(editBox)
			end
		end

		-- Restore the idle IM navigation target (#410) without rewriting
		-- LAST_ACTIVE_CHAT_EDIT_BOX, which Blizzard reads on the next Enter (#421).
		if gamepad and not active and GetCVar("chatStyle") == "im" then
			local editBox = ChatEdit_ChooseBoxForSend()
			if editBox and not editBox.disableActivate and not editBox:HasFocus() then
				editBox:Show()
				editBox:Deactivate()
			end
		end
	end

	Prat:SetModuleInit(module, function(self)
		Media.RegisterCallback(module, "LibSharedMedia_Registered")
		if InputUtil and InputUtil.RegisterInterfaceTransitionCallback then
			InputUtil.RegisterInterfaceTransitionCallback(UpdateInputMode)
		end
		self.frames = {}

		self:LibSharedMedia_Registered()

		for _, frameName in ipairs(CHAT_FRAMES) do
			MakePratEditbox(self, _G[frameName]:GetID())
		end
	end)

	local function AdvanceHistoryIndex(self, key)
		if key == "DOWN" then
			self.history_index = self.history_index - 1

			if self.history_index < 1 then
				self.history_index = #self.history_lines
			end
		elseif key == "UP" then
			self.history_index = self.history_index + 1

			if self.history_index > #self.history_lines then
				self.history_index = 1
			end
		end
	end

	local function OnArrowPressed(self, key)
		if module.db.profile.useAltKey or IsAltKeyDown() then
			return
		end
		-- We cannot call SetText while in lockdown
		if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
			return
		end
		if #self.history_lines == 0 then
			return
		end
		if key ~= "DOWN" and key ~= "UP" then
			return
		end

		-- Older saved histories can still contain commands reserved for Alt+Arrow.
		for _ = 1, #self.history_lines do
			AdvanceHistoryIndex(self, key)
			local line = self.history_lines[self.history_index]
			if not private.NeedsNativeHistory(line) then
				self:SetText(line)
				return
			end
		end
	end

	function module:UpdateArrowKeys(editBox)
		editBox:SetAltArrowKeyMode(self.db.profile.useAltKey)
		if self.db.profile.useAltKey then
			if self:IsHooked(editBox, "OnArrowPressed") then
				self:Unhook(editBox, "OnArrowPressed")
			end
		else
			editBox.history_lines = editBox.history_lines or {}
			editBox.history_index = editBox.history_index or 0
			if not self:IsHooked(editBox, "OnArrowPressed") then
				self:SecureHookScript(editBox, "OnArrowPressed", OnArrowPressed)
			end
		end
	end

	function module:ConfigureFrame(chatFrame)
		local i = chatFrame:GetID()
		local f = _G["ChatFrame" .. i .. "EditBox"]
		_G["ChatFrame" .. i .. "EditBoxLeft"]:Hide()
		_G["ChatFrame" .. i .. "EditBoxRight"]:Hide()
		_G["ChatFrame" .. i .. "EditBoxMid"]:Hide()
		if f.focusLeft then
			f.focusLeft:SetAlpha(0)
		end
		if f.focusRight then
			f.focusRight:SetAlpha(0)
		end
		if f.focusMid then
			f.focusMid:SetAlpha(0)
		end
		if not Prat.IsGamepadUIEnabled() then
			f:Hide()
			self:ChatEdit_DeactivateChat(f)
		end

		MakePratEditbox(self, i)
		self.frames[i]:Show()

		self:UpdateFont(f)

		self:UpdateArrowKeys(f)
		self:UpdateBorderHook(f)

		-- In IM chat style Blizzard's ChatFrameUtil.SetLastActiveWindow (tab switch, whisper pop-out,
		-- FCF_Close, editbox OnHide fallback) calls editBox:Deactivate() directly instead of going through
		-- ChatFrameUtil.DeactivateChat. The mixin leaves the box shown at alpha 0.35 with the header hidden,
		-- so our DeactivateChat hook never runs and an empty box is left on screen. Hook the per-frame
		-- Deactivate method so keyboard mode hides it and gamepad mode keeps the navigation target.
		if f.Deactivate and not self:IsHooked(f, "Deactivate") then
			self:SecureHook(f, "Deactivate", "ChatEdit_DeactivateChat")
		end

		if not self:IsHooked(chatFrame, "OnShow") then
			self:SecureHookScript(chatFrame, "OnShow", function()
				C_Timer.After(0, function()
					if self:IsEnabled() then
						ChatFrame_OnShow(chatFrame)
					end
				end)
			end)
		end
	end

	function module:UpdateLayout()
		self:SetBackdrop()
		self:UpdateHeight()
		self:SetAttach(nil, self.db.profile.editX, self.db.profile.editY, self.db.profile.editW)
	end

	function module:Prat_FramesUpdated(_, _, chatFrame)
		self:ConfigureFrame(chatFrame)
		self:UpdateLayout()
	end

	function module:OnModuleEnable()
		self:LibSharedMedia_Registered()

		for _, frameName in ipairs(CHAT_FRAMES) do
			self:ConfigureFrame(_G[frameName])
		end

		if ChatFrameUtil then
			if ChatFrameUtil.DeactivateChat then
				self:SecureHook(ChatFrameUtil, "DeactivateChat", "ChatEdit_DeactivateChat")
			end
			if ChatFrameUtil.ActivateChat then
				self:SecureHook(ChatFrameUtil, "ActivateChat", "ChatEdit_ActivateChat")
			end
			if ChatFrameUtil.OpenChat then
				self:SecureHook(ChatFrameUtil, "OpenChat", "ChatFrame_OpenChat")
			end
		else
			self:SecureHook("ChatFrame_OpenChat")
		end
		self:UpdateLayout()

		Prat.RegisterChatEvent(self, Prat.Events.FRAMES_UPDATED)
	end

	function module:ChatFrame_OpenChat(_, chatFrame)
		if not self.db.profile.useAltKey then
			local frame = ChatEdit_ChooseBoxForSend(chatFrame)
			frame.history_index = 0
		end
	end

	function module:OnModuleDisable()
		self:UnhookAll()
		self:SetAttach("BOTTOM") -- clear move/resize handlers
		for _, frameName in ipairs(CHAT_FRAMES) do
			local f = _G[frameName .. "EditBox"]
			_G[frameName .. "EditBoxLeft"]:Show()
			_G[frameName .. "EditBoxRight"]:Show()
			_G[frameName .. "EditBoxMid"]:Show()
			if f.focusLeft then
				f.focusLeft:SetAlpha(1)
			end
			if f.focusRight then
				f.focusRight:SetAlpha(1)
			end
			if f.focusMid then
				f.focusMid:SetAlpha(1)
			end
			f:SetAltArrowKeyMode(true)
			f:SetAlpha(1)
			f:EnableMouse(true)
			f.pratFrame:Hide()
			-- restore Blizz size/position
			f:ClearAllPoints()
			f:SetHeight(32)
			f:SetPoint("TOPLEFT", f.chatFrame, "BOTTOMLEFT", -5, -2)
			if Prat.IsClassic then
				f:SetPoint("TOPRIGHT", f.chatFrame, "BOTTOMRIGHT", 5, -2)
			elseif f.chatFrame.ScrollBar then
				f:SetPoint("RIGHT", f.chatFrame.ScrollBar, "RIGHT", 5, 0)
			else
				f:SetPoint("TOPRIGHT", f.chatFrame, "BOTTOMRIGHT", 5, -2)
			end
		end
		for frame, font in pairs(originalFonts) do
			frame:SetFont(unpack(font))
			originalFonts[frame] = nil
		end
	end

	function module:GetDescription()
		return PL["Editbox options."]
	end

	function module:ChatEdit_ActivateChat(frame)
		if not frame then
			return
		end
		frame:SetAlpha(1)
		frame:EnableMouse(true)
	end

	function module:ChatEdit_DeactivateChat(frame)
		if not frame or Prat.IsGamepadUIEnabled() then
			return
		end
		frame:SetAlpha(0)
		frame:EnableMouse(false)
	end

	function module:SetBackdrop()
		for _, frame in pairs(self.frames) do
			frame:SetBackdrop({
				bgFile = Media:Fetch("background", self.db.profile.background),
				edgeFile = Media:Fetch("border", self.db.profile.border),
				tile = true,
				tileSize = self.db.profile.tileSize,
				edgeSize = self.db.profile.edgeSize,
				insets = {
					left = self.db.profile.inset,
					right = self.db.profile.inset,
					top = self.db.profile.inset,
					bottom = self.db.profile.inset
				}
			})
			local c = self.db.profile.backgroundColor
			frame:SetBackdropColor(c.r, c.g, c.b, c.a)

			local c2 = self.db.profile.borderColor
			frame:SetBackdropBorderColor(c2.r, c2.g, c2.b, c2.a)
		end
		if self.db.profile.colorByChannel then
			self:SetBorderByChannel()
		end
	end

	function module:SetBorderByChannel()
		for index, frame in pairs(self.frames) do
			local f = _G["ChatFrame" .. index .. "EditBox"]
			local attr = f:GetAttribute("chatType")
			if issecretvalue and issecretvalue(attr) then
				attr = nil
			elseif attr == "CHANNEL" then
				local chan = f:GetAttribute("channelTarget")
				if (issecretvalue and issecretvalue(chan)) or not chan or chan == 0 then
					attr = nil
				else
					attr = "CHANNEL" .. chan
				end
			end
			if attr and ChatTypeInfo[attr] then
				local r, g, b = GetMessageTypeColor(attr)
				frame:SetBackdropBorderColor(r, g, b, 1)
			else
				local c = self.db.profile.borderColor
				frame:SetBackdropBorderColor(c.r, c.g, c.b, c.a)
			end
		end
	end

	do
		local function startMoving(self)
			self:StartMoving()
		end

		local function stopMoving(self)
			self:StopMovingOrSizing()
			module.db.profile.editX = self:GetLeft()
			module.db.profile.editY = self:GetTop()
			module.db.profile.editW = self:GetRight() - self:GetLeft()
		end

		local cfHeight
		local function constrainHeight(self)
			self:GetParent():SetHeight(cfHeight)
		end

		local function startDragging(self)
			cfHeight = self:GetParent():GetHeight()
			self:GetParent():StartSizing(not self.left and "TOPRIGHT" or "TOPLEFT")
			self:SetScript("OnUpdate", constrainHeight)
		end

		local function stopDragging(self)
			local parent = self:GetParent()
			parent:StopMovingOrSizing()
			self:SetScript("OnUpdate", nil)
			module.db.profile.editX = parent:GetLeft()
			module.db.profile.editY = parent:GetTop()
			module.db.profile.editW = parent:GetWidth()
		end

		function module:SetAttach(val, x, y, w)
			val = val or self.db.profile.attach
			for _, frameName in ipairs(CHAT_FRAMES) do
				local frame = _G[frameName .. "EditBox"]
				local frameX, frameY, frameWidth = x, y, w
				if val == "FREE" or val == "LOCK" then
					frameX = frameX or self.db.profile.editX or frame:GetLeft() or 0
					frameY = frameY or self.db.profile.editY or frame:GetTop() or 0
					frameWidth = frameWidth or self.db.profile.editW or frame:GetWidth()
				end
				if not frameWidth or frameWidth < 10 then
					frameWidth = 100
				end
				frame:ClearAllPoints()
				if val ~= "FREE" then
					frame:SetMovable(false)
					frame:SetResizable(false)
					frame:SetScript("OnMouseDown", nil)
					frame:SetScript("OnMouseUp", nil)
					frame.lDrag:EnableMouse(false)
					frame.rDrag:EnableMouse(false)
					frame.lDrag:SetScript("OnMouseDown", nil)
					frame.rDrag:SetScript("OnMouseDown", nil)
					frame.lDrag:SetScript("OnMouseUp", nil)
					frame.rDrag:SetScript("OnMouseUp", nil)
				end

				local scrollbarWidth = frame.chatFrame.ScrollBar and frame.chatFrame.ScrollBar:GetWidth() or 0
				if val == "TOP" then
					frame:SetPoint("BOTTOMLEFT", frame.chatFrame, "TOPLEFT", 0, 3)
					frame:SetPoint("BOTTOMRIGHT", frame.chatFrame, "TOPRIGHT", scrollbarWidth, 3)
				elseif val == "BOTTOM" then
					frame:SetPoint("TOPLEFT", frame.chatFrame, "BOTTOMLEFT", 0, -8)
					frame:SetPoint("TOPRIGHT", frame.chatFrame, "BOTTOMRIGHT", scrollbarWidth, -8)
				elseif val == "FREE" then
					frame:EnableMouse(true)
					frame:SetMovable(true)
					frame:SetResizable(true)
					frame:SetScript("OnMouseDown", startMoving)
					frame:SetScript("OnMouseUp", stopMoving)
					frame:SetWidth(frameWidth)
					frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", frameX, frameY)
					local minWidth, minHeight = 40, 1
					if frame.SetResizeBounds then
						frame:SetResizeBounds(minWidth, minHeight)
					else
						frame:SetMinResize(minWidth, minHeight)
					end

					frame.lDrag:EnableMouse(true)
					frame.rDrag:EnableMouse(true)

					frame.lDrag:SetScript("OnMouseDown", startDragging)
					frame.rDrag:SetScript("OnMouseDown", startDragging)

					frame.lDrag:SetScript("OnMouseUp", stopDragging)
					frame.rDrag:SetScript("OnMouseUp", stopDragging)
				elseif val == "LOCK" then
					frame:SetWidth(frameWidth)
					frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", frameX, frameY)
				end
			end
		end
	end

	function module:UpdateHeight()
		for i in pairs(self.frames) do
			local ff = _G["ChatFrame" .. i .. "EditBox"]
			ff:SetHeight(math.max(module.db.profile.height, module.db.profile.fontSize + 8))
		end
	end
end)
