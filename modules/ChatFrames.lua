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

local NUM_CHAT_WINDOWS = NUM_CHAT_WINDOWS or Constants.ChatFrameConstants.MaxChatWindows

Prat:AddModuleToLoad(function()
	local module = Prat:NewModule("Frames", "AceHook-3.0")
	local PL = module.PL

	-- We have to set the insets here before blizzard has a chance to move them
	for i = 1, NUM_CHAT_WINDOWS do
		local f = _G["ChatFrame" .. i]
		f:SetClampRectInsets(0, 0, 0, 0)
	end

	Prat:SetModuleDefaults(module.name, {
		profile = {
			on = true,
			minchatwidth = 160,
			minchatwidthdefault = 160,
			maxchatwidth = 800,
			maxchatwidthdefault = 800,
			minchatheight = 120,
			minchatheightdefault = 120,
			maxchatheight = 600,
			maxchatheightdefault = 600,
			mainchatonload = true,
			removeclamp = true,
			framealphastatic = false,
			defaultframealpha = 0.25,
			framemetrics = {
				['*'] = {
					width = 430,
					height = 120,
				}
			}
		}
	})

	do
		local frameoption = {
			name = function(info)
				return PL[info[#info] .. "_name"]
			end,
			desc = function(info)
				return PL[info[#info] .. "_desc"]
			end,
			type = "range",
			min = 25,
			max = 1024,
			step = 1
		}

		Prat:SetModuleOptions(module.name, {
			name = PL["Frames"],
			desc = PL["Chat window frame parameter options"],
			type = "group",
			args = {
				minchatwidth = frameoption,
				maxchatwidth = frameoption,
				minchatheight = frameoption,
				maxchatheight = frameoption,
				removeclamp = {
					type = "toggle",
					order = 110,
					name = PL["removeclamp_name"],
					desc = PL["removeclamp_desc"],
				},
				framealphastatic = {
					type = "toggle",
					order = 130,
					name = PL.framealphastatic_name,
					desc = PL.framealphastatic_desc,
				},
				defaultframealpha = {
					name = PL["defaultframealpha_name"],
					desc = PL["defaultframealpha_desc"],
					type = "range",
					order = 140,
					min = 0.0,
					max = 1,
					step = 0.01,
				},
			}
		})
	end


	--[[------------------------------------------------
		Module Event Functions
	------------------------------------------------]] --

	Prat:SetModuleInit(module, function()
		module:GetDefaults()
	end)

	local function UseCustomFade()
		local prof = module.db.profile
		return Prat.IsForever and not prof.framealphastatic and prof.defaultframealpha ~= DEFAULT_CHATFRAME_ALPHA
	end

	function module:OnModuleEnable()
		if Prat.IsForever then
			self:SecureHook("FCF_FadeInChatFrame", "FadeBackground")
			self:SecureHook("FCF_FadeOutChatFrame", "FadeBackground")
			Prat.RegisterChatEvent(self, Prat.Events.FRAMES_UPDATED)
		else
			CHAT_FRAME_BUTTON_FRAME_MIN_ALPHA = 0
		end
		self:ConfigureAllChatFrames(true)

		self:SecureHook("FCF_DockFrame")
		self:SecureHook("FCF_UnDockFrame")
		self:SecureHook("FloatingChatFrame_UpdateBackgroundAnchors")

		self:SecureHook("FCF_SetWindowAlpha")
		self:SecureHook("FCF_SetWindowColor")

		local prevClamp = ChatFrame1.SetClampRectInsets
		self:SecureHook(ChatFrame1, "SetClampRectInsets", function(frame)
			-- If in combat, SetClampRectInsets is protected... This should likely never happen, but to be safe.
			if InCombatLockdown() then
				return
			end
			if self.db.profile.on and self.db.profile.removeclamp then
				prevClamp(frame, 0, 0, 0, 0)
			end
		end)
	end

	function module:OnModuleDisable()
		if not Prat.IsForever then
			CHAT_FRAME_BUTTON_FRAME_MIN_ALPHA = 0.2
		end
		self:ConfigureAllChatFrames(false)
	end

	function module:GetDescription()
		return PL["Chat window frame parameter options"]
	end

	function module:FloatingChatFrame_UpdateBackgroundAnchors(frame)
		if self.db.profile.removeclamp then
			frame:SetClampRectInsets(0, 0, 0, 0)
		end
		Prat.Frames[frame:GetName()] = frame
		local m = Prat:GetModule("Font")
		if m then
			m:ConfigureAllChatFrames()
		end

	end
	function module:FCF_DockFrame(frame)
		if self.db.profile.removeclamp then
			frame:SetClampRectInsets(0, 0, 0, 0)
		end
		Prat.Frames[frame:GetName()] = frame
		local m = Prat:GetModule("Font")
		if m then
			m:ConfigureAllChatFrames()
		end
	end

	function module:FCF_UnDockFrame(frame)
		if self.db.profile.removeclamp then
			frame:SetClampRectInsets(0, 0, 0, 0)
		end
		Prat.Frames[frame:GetName()] = frame
		local m = Prat:GetModule("Font")
		if m then
			m:ConfigureAllChatFrames()
		end
	end

	--[[------------------------------------------------
		Core Functions
	------------------------------------------------]] --
	-- set parameters for each chatframe
	function module:ConfigureAllChatFrames(enabled)
		-- Forever fades chat before activating gamepad bindings (#418). Keep Blizzard's
		-- alpha globals secure even if the player switches to gamepad later.
		if not Prat.IsForever then
			DEFAULT_CHATFRAME_ALPHA = enabled and self.db.profile.defaultframealpha or 0.25
		end

		for _, v in pairs(Prat.Frames) do
			self:SetParameters(v, enabled)
		end
	end

	function module:RecreateBackgroundTextures(frame)
		if frame.PratTextures then
			return
		end
		frame.PratTextures = {}
		for _, name in ipairs(CHAT_FRAME_TEXTURES) do
			local texture = _G[frame:GetName() .. name]
			local layer, sublevel = texture:GetDrawLayer()

			local newTexture = texture:GetParent():CreateTexture(nil, layer, nil, sublevel)
			for i = 1, texture:GetNumPoints() do
				newTexture:SetPoint(texture:GetPoint(i))
			end

			newTexture:SetTexture(texture:GetTexture())
			newTexture:SetTexCoord(texture:GetTexCoord())

			newTexture:SetSize(texture:GetSize())

			table.insert(frame.PratTextures, newTexture)
			texture:Hide()
		end
	end

	local function GetBackgroundAlpha(frame, minimum, savedAlpha)
		local alpha = frame.oldAlpha or savedAlpha or select(6, FCF_GetChatWindowInfo(frame:GetID())) or DEFAULT_CHATFRAME_ALPHA
		return frame.hasBeenFaded and math.max(alpha, minimum) or alpha
	end

	function module:HidePratTextures(frame)
		if frame.PratTextures and frame.PratTextures[1]:IsShown() then
			if frame.PratTextures.fade then
				frame.PratTextures.fade:Hide()
			end
			-- Blizzard skips hidden textures during fades. Restore the current native alpha.
			local alpha = Prat.IsForever and GetBackgroundAlpha(frame, DEFAULT_CHATFRAME_ALPHA)
			for _, name in ipairs(CHAT_FRAME_TEXTURES) do
				local texture = _G[frame:GetName() .. name]
				if alpha then
					texture:SetAlpha(alpha)
				end
				texture:Show()
			end
			for _, texture in ipairs(frame.PratTextures) do
				texture:Hide()
			end
		end
	end

	-- Animate only our textures. UIFrameFade would write to Blizzard's shared fade list.
	local function SetBackgroundAlpha(textures, alpha)
		for _, texture in ipairs(textures) do
			texture:SetAlpha(alpha)
		end
	end

	local function UpdateFade(fade, elapsed)
		fade.elapsed = fade.elapsed + elapsed
		local progress = math.min(fade.elapsed / fade.duration, 1)
		SetBackgroundAlpha(fade.textures, fade.from + (fade.to - fade.from) * progress)
		if progress == 1 then
			fade:Hide()
		end
	end

	local function UpdateBackgroundAlpha(frame, duration, savedAlpha)
		local textures = frame.PratTextures
		local alpha = savedAlpha
		if UseCustomFade() then
			alpha = GetBackgroundAlpha(frame, module.db.profile.defaultframealpha, savedAlpha)
		end
		local fade = textures.fade
		local current = textures[1]:GetAlpha()
		if not duration or duration == 0 or current == alpha then
			if fade then
				fade:Hide()
			end
			SetBackgroundAlpha(textures, alpha)
			return
		end

		if not fade then
			fade = CreateFrame("Frame")
			fade.textures = textures
			fade:SetScript("OnUpdate", UpdateFade)
			textures.fade = fade
		end
		fade.from, fade.to = current, alpha
		fade.elapsed, fade.duration = 0, duration
		fade:Show()
	end

	function module:FadeBackground(frame)
		if UseCustomFade() and frame.PratTextures and frame.PratTextures[1]:IsShown() then
			local duration = frame.hasBeenFaded and CHAT_FRAME_FADE_TIME or CHAT_FRAME_FADE_OUT_TIME
			UpdateBackgroundAlpha(frame, duration)
		end
	end

	function module:Prat_FramesUpdated(_, _, frame)
		if UseCustomFade() then
			self:RestorePratTextures(frame)
		end
	end

	function module:RestorePratTextures(frame)
		if not frame.PratTextures then
			self:RecreateBackgroundTextures(frame)
		end

		for _, name in ipairs(CHAT_FRAME_TEXTURES) do
			local texture = _G[frame:GetName() .. name]
			texture:Hide()
		end
		local _, _, r, g, b, a = FCF_GetChatWindowInfo(frame:GetID())
		for _, texture in ipairs(frame.PratTextures) do
			texture:Show()
			texture:SetVertexColor(r, g, b)
		end
		UpdateBackgroundAlpha(frame, nil, a)
	end

	-- get the defaults for chat frame1 max/min width/height for use when disabling the module
	function module:GetDefaults()
		local cf = _G["ChatFrame1"]
		local prof = self.db.profile

		local minwidthdefault, minheightdefault, maxwidthdefault, maxheightdefault
		if cf.GetResizeBounds then
			minwidthdefault, minheightdefault, maxwidthdefault, maxheightdefault = cf:GetResizeBounds()
		else
			minwidthdefault, minheightdefault = cf:GetMinResize()
			maxwidthdefault, maxheightdefault = cf:GetMaxResize()
		end

		prof.minchatwidthdefault = minwidthdefault
		prof.maxchatwidthdefault = maxwidthdefault
		prof.minchatheightdefault = minheightdefault
		prof.maxchatheightdefault = maxheightdefault

		prof.initialized = true
	end

	function module:FCF_SetWindowColor(frame, r, g, b)
		if frame.PratTextures then
			for _, texture in ipairs(frame.PratTextures) do
				texture:SetVertexColor(r, g, b)
			end
		end
	end

	function module:FCF_SetWindowAlpha(frame)
		if frame.PratTextures then
			local _, _, _, _, _, a = FCF_GetChatWindowInfo(frame:GetID())
			UpdateBackgroundAlpha(frame, nil, a)
		end
	end
	-- set the max/min width/height for a chatframe
	function module:SetParameters(cf, enabled)
		local prof = self.db.profile

		local minWidth, minHeight, maxWidth, maxHeight
		if enabled then
			if prof.framealphastatic or UseCustomFade() then
				self:RestorePratTextures(cf)
			else
				self:HidePratTextures(cf)
			end

			minWidth, minHeight = prof.minchatwidth, prof.minchatheight
			maxWidth, maxHeight = prof.maxchatwidth, prof.maxchatheight

			if prof.removeclamp then
				cf:SetClampedToScreen(false)
				cf:SetClampRectInsets(0, 0, 0, 0)
				EventRegistry:RegisterCallback("EditMode.Enter", function()
					cf:SetClampedToScreen(true)
					EventRegistry:UnregisterCallback("EditMode.Enter", cf)
				end, cf)
			end

			if cf.ScrollBar then
				cf.ScrollBar:SetAlpha(0)
			end
		else
			self:HidePratTextures(cf)
			minWidth, minHeight = prof.minchatwidthdefault, prof.minchatheightdefault
			maxWidth, maxHeight = prof.maxchatwidthdefault, prof.maxchatheightdefault
		end

		if cf.SetResizeBounds then
			cf:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
		else
			cf:SetMinResize(minWidth, minHeight)
			cf:SetMaxResize(maxWidth, maxHeight)
		end
	end

	function module:OnValueChanged()
		self:ConfigureAllChatFrames(true)
	end

	return
end) -- Prat:AddModuleToLoad
