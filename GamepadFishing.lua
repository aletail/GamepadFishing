-- Gamepad Fishing
-- Controller fishing for WoW Forever. Two buttons, nothing else:
--   Pole button:    equip your fishing pole; press again to put your weapons back.
--   Fishing button: press to cast, press again to reel in.
--
-- The fishing button only belongs to Gamepad Fishing while your pole is in your
-- hands and you're out of combat. The rest of the time it does whatever it
-- normally does on your gamepad bar.
--
-- Reeling in uses the game's own "Interact with Target" with soft targeting,
-- which picks up your bobber without the mouse.

local ADDON = ...
local DF = {}
_G.GamepadFishing = DF

local DEFAULTS = {
	poleKey = nil,    -- pole on/off button
	castKey = nil,    -- cast / reel in button
	autoLoot = true,    -- auto loot while the pole is equipped
	loudSplash = true,  -- sound effects up, music and ambience off while the pole is equipped
	combatSwap = true,  -- put your weapons back when combat starts
}

-- Per character (weapons and poles are per character).
local CHAR_DEFAULTS = {
	mh = nil,     -- main hand link to put back
	oh = nil,     -- off hand link to put back
	pole = nil,   -- itemID of the pole you last used (preferred next time)
	saved = nil,  -- game settings Gamepad Fishing changed while fishing, to restore
}

local DB, CDB
local MH, OH = 16, 17
local LABEL = { poleKey = "Pole on/off", castKey = "Cast / reel in" }

local function Print(msg)
	print("|cff33ccffGamepad Fishing:|r " .. msg)
end

local function notSecret(v)
	return not (issecretvalue and issecretvalue(v))
end

local function SpellName(id)
	if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
	if GetSpellInfo then return (GetSpellInfo(id)) end
end
local FISHING = SpellName(7620) or SpellName(131474) or "Fishing"

---------------------------------------------------------------------------
-- Bags and items
---------------------------------------------------------------------------
local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local NumSlots   = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local SlotLink   = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
local NumFree    = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
local BAGS = NUM_BAG_SLOTS or 4

local function ItemID(link)
	return link and (GetInstant(link)) or nil
end

local function IsPole(link)
	if not link then return false end
	local _, _, _, _, _, classID, subclassID = GetInstant(link)
	return classID == 2 and subclassID == 20  -- weapon / fishing pole
end

local function PoleEquipped()
	return IsPole(GetInventoryItemLink("player", MH))
end

local function FindInBags(test)
	for bag = 0, BAGS do
		for slot = 1, (NumSlots(bag) or 0) do
			local link = SlotLink(bag, slot)
			if link and test(link) then return link end
		end
	end
end

local function FreeBagSlots()
	local n = 0
	for bag = 0, BAGS do
		local free, bagType = NumFree(bag)
		if free and (bagType == 0 or bagType == nil) then n = n + free end
	end
	return n
end

local function FindPole()
	if CDB.pole then
		local link = FindInBags(function(l) return ItemID(l) == CDB.pole end)
		if link then return link end
	end
	return FindInBags(IsPole)
end

-- The exact item you had (same enchant), else one with the same item ID.
local function FindSaved(link)
	if not link then return nil end
	local id = ItemID(link)
	return FindInBags(function(l) return l == link end)
		or FindInBags(function(l) return ItemID(l) == id end)
end

---------------------------------------------------------------------------
-- Game settings used while fishing (put back when the pole comes off)
---------------------------------------------------------------------------
local function EnterFishingSettings()
	if CDB.saved then return end
	local want = { SoftTargetInteract = "3" }  -- lets Interact find your bobber
	if DB.autoLoot then want.autoLootDefault = "1" end
	if DB.loudSplash then
		want.Sound_SFXVolume = "1"
		want.Sound_MusicVolume = "0"
		want.Sound_AmbienceVolume = "0"
	end
	CDB.saved = {}
	for k, v in pairs(want) do
		local cur = GetCVar(k)
		if cur ~= nil and tonumber(cur) ~= tonumber(v) then
			CDB.saved[k] = cur
			SetCVar(k, v)
		end
	end
end

local function LeaveFishingSettings()
	if not CDB.saved then return end
	for k, v in pairs(CDB.saved) do SetCVar(k, v) end
	CDB.saved = nil
end

-- A setting changed while you're fishing: apply it now.
function DF.RefreshFishingSettings()
	if PoleEquipped() then
		LeaveFishingSettings()
		EnterFishingSettings()
	end
end

-- Settings panel refreshers (filled in when the panel is built).
local refreshers = {}
local function RefreshPanel()
	for _, f in ipairs(refreshers) do f() end
end

---------------------------------------------------------------------------
-- Pole on/off
---------------------------------------------------------------------------
local pendingOH  -- off hand to equip once the main hand is back

function DF.TogglePole()
	if PoleEquipped() then
		local mh, oh = FindSaved(CDB.mh), FindSaved(CDB.oh)
		if not (mh or oh) then
			if CDB.mh or CDB.oh then
				Print("Couldn't find your weapons in your bags.")
			else
				Print("No weapons to put back (the pole was equipped without Gamepad Fishing).")
			end
			return
		end
		if mh then
			pendingOH = oh
			EquipItemByName(mh, MH)
		else
			EquipItemByName(oh, OH)
		end
	else
		local pole = FindPole()
		if not pole then
			Print("No fishing pole in your bags.")
			return
		end
		local oh = GetInventoryItemLink("player", OH)
		if oh and FreeBagSlots() < 1 then
			Print("Free a bag slot first: your off hand needs somewhere to go.")
			return
		end
		CDB.mh = GetInventoryItemLink("player", MH)
		CDB.oh = oh
		CDB.pole = ItemID(pole)
		EquipItemByName(pole, MH)
	end
end

-- Invisible button the pole key clicks.
local poleBtn = CreateFrame("Button", "GamepadFishingPole", UIParent)
poleBtn:SetSize(1, 1)
poleBtn:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
poleBtn:SetAlpha(0)
poleBtn:EnableMouse(false)
poleBtn:RegisterForClicks("AnyDown")
poleBtn:SetScript("OnClick", function() DF.TogglePole() end)

---------------------------------------------------------------------------
-- Cast button. Secure (casting needs it); fires once per press, on key down
-- or key up to match your "cast on key down" setting.
---------------------------------------------------------------------------
local castBtn = CreateFrame("Button", "GamepadFishingCast", UIParent, "SecureActionButtonTemplate, SecureHandlerBaseTemplate")
castBtn:SetSize(1, 1)
castBtn:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
castBtn:SetAlpha(0)
castBtn:EnableMouse(false)
castBtn:RegisterForClicks("AnyDown", "AnyUp")
castBtn:SetAttribute("type", "spell")
castBtn:SetAttribute("spell", FISHING)
castBtn:SetAttribute("pressphase", true)
castBtn:WrapScript(castBtn, "OnClick", [[
	if down ~= nil and down ~= self:GetAttribute("pressphase") then return false end
]])

local function ApplyPhase()
	if InCombatLockdown() then return end
	castBtn:SetAttribute("pressphase", GetCVarBool("ActionButtonUseKeyDown") and true or false)
end

---------------------------------------------------------------------------
-- Keys. Top-priority bindings owned by Gamepad Fishing:
--   pole key: always the pole on/off
--   cast key: only while the pole is equipped and you're out of combat;
--             "cast" normally, "Interact with Target" while your line is out
---------------------------------------------------------------------------
local keyOwner = CreateFrame("Frame")
local reeling = false
local inCombat = false

function DF.ApplyKeys()
	if InCombatLockdown() or not DB then return end
	ClearOverrideBindings(keyOwner)
	if DB.poleKey then
		SetOverrideBindingClick(keyOwner, true, DB.poleKey, "GamepadFishingPole", "LeftButton")
	end
	if DB.castKey and not inCombat and PoleEquipped() then
		if reeling then
			SetOverrideBinding(keyOwner, true, DB.castKey, "INTERACTTARGET")
		else
			SetOverrideBindingClick(keyOwner, true, DB.castKey, "GamepadFishingCast", "LeftButton")
		end
	end
end

function DF.SetKey(which, key)
	if InCombatLockdown() then Print("Can't change keys in combat."); return end
	local other = (which == "poleKey") and "castKey" or "poleKey"
	if key and DB[other] == key then
		Print(GetBindingText(key) .. " is already your " .. LABEL[other] .. " button.")
		return
	end
	DB[which] = key
	Print(LABEL[which] .. ": " .. (key and GetBindingText(key) or "not set"))
	DF.ApplyKeys()
	RefreshPanel()
end

-- Waits for one key or controller press (only while asked to).
local catcher = CreateFrame("Frame", nil, UIParent)
catcher:SetFrameStrata("DIALOG")
catcher:Hide()

local IGNORE = {
	LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
	LMETA = true, RMETA = true, UNKNOWN = true,
}

local function StopCatch()
	catcher:SetScript("OnKeyDown", nil)
	if catcher.HasScript and catcher:HasScript("OnGamePadButtonDown") then
		catcher:SetScript("OnGamePadButtonDown", nil)
	end
	catcher:EnableKeyboard(false)
	if catcher.SetPropagateKeyboardInput then catcher:SetPropagateKeyboardInput(true) end
	if catcher.EnableGamePadButton then catcher:EnableGamePadButton(false) end
	catcher.which = nil
	catcher:Hide()
end

local function Catch(_, key)
	if not catcher.which then return end
	if IGNORE[key] or key == GetCVar("GamePadEmulateShift") or key == GetCVar("GamePadEmulateCtrl")
		or key == GetCVar("GamePadEmulateAlt") then
		return
	end
	local which = catcher.which
	StopCatch()
	if key == "ESCAPE" then RefreshPanel(); return end
	local combo = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
		.. (IsShiftKeyDown() and "SHIFT-" or "") .. key
	DF.SetKey(which, combo)
end

function DF.StartCatch(which)
	if InCombatLockdown() then Print("Can't change keys in combat."); return end
	catcher.which = which
	catcher:Show()
	catcher:SetScript("OnKeyDown", Catch)
	catcher:EnableKeyboard(true)
	if catcher.SetPropagateKeyboardInput then catcher:SetPropagateKeyboardInput(false) end
	if catcher.HasScript and catcher:HasScript("OnGamePadButtonDown") then
		catcher:SetScript("OnGamePadButtonDown", Catch)
		if catcher.EnableGamePadButton then catcher:EnableGamePadButton(true) end
	end
	RefreshPanel()
end

DF.StopCatch = StopCatch

function DF.IsCatching(which)
	return catcher.which == which
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local function OnEquipmentChanged()
	if PoleEquipped() then
		EnterFishingSettings()
	else
		LeaveFishingSettings()
		reeling = false
		CDB.mh = nil
		if pendingOH then
			local oh = pendingOH
			pendingOH = nil
			C_Timer.After(0.2, function() EquipItemByName(oh, OH) end)
		else
			CDB.oh = nil
		end
	end
	DF.ApplyKeys()
end

local function IsFishingChannel()
	local name = UnitChannelInfo("player")
	return notSecret(name) and name == FISHING
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("CVAR_UPDATE")
ev:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
ev:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")

ev:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON then return end
		GamepadFishingDB = GamepadFishingDB or {}
		GamepadFishingCharDB = GamepadFishingCharDB or {}
		DB, CDB = GamepadFishingDB, GamepadFishingCharDB
		for k, v in pairs(DEFAULTS) do if DB[k] == nil then DB[k] = v end end
		for k, v in pairs(CHAR_DEFAULTS) do if CDB[k] == nil then CDB[k] = v end end
		ev:UnregisterEvent("ADDON_LOADED")

	elseif not DB then
		return

	elseif event == "PLAYER_ENTERING_WORLD" then
		inCombat = InCombatLockdown()
		reeling = IsFishingChannel()
		ApplyPhase()
		-- Settings left over from a crash or a /reload while fishing.
		if PoleEquipped() then EnterFishingSettings() else LeaveFishingSettings() end
		DF.ApplyKeys()

	elseif event == "PLAYER_EQUIPMENT_CHANGED" then
		if arg1 == MH or arg1 == OH then OnEquipmentChanged() end

	elseif event == "PLAYER_REGEN_DISABLED" then
		-- Fires just before combat locks bindings: hand the cast button back now.
		inCombat = true
		DF.ApplyKeys()
		if DB.combatSwap and PoleEquipped() and (CDB.mh or CDB.oh) then
			DF.TogglePole()
		end

	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat = false
		ApplyPhase()
		DF.ApplyKeys()

	elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
		if IsFishingChannel() then
			reeling = true
			DF.ApplyKeys()
		end

	elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		if reeling then
			reeling = false
			DF.ApplyKeys()
		end

	elseif event == "CVAR_UPDATE" then
		ApplyPhase()
	end
end)

---------------------------------------------------------------------------
-- /gfish
---------------------------------------------------------------------------
local function KeyText(k)
	return k and GetBindingText(k) or "not set"
end

-- /gfish debug: everything useful for a bug report, in a box you can copy.
local debugFrame
local function ShowDebug()
	local version, build, _, iface = GetBuildInfo()
	local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	local lines = {
		"Gamepad Fishing " .. tostring(meta and meta(ADDON, "Version")),
		"Client: " .. tostring(version) .. " (" .. tostring(build) .. "), interface " .. tostring(iface),
		"Fishing spell: " .. tostring(FISHING),
		"Pole key: " .. tostring(DB.poleKey) .. "   Cast key: " .. tostring(DB.castKey),
		"Pole equipped: " .. tostring(PoleEquipped()) .. "   Reeling: " .. tostring(reeling)
			.. "   In combat: " .. tostring(inCombat),
		"Main hand: " .. tostring(GetInventoryItemLink("player", MH)),
		"Off hand: " .. tostring(GetInventoryItemLink("player", OH)),
		"Saved weapons: " .. tostring(CDB.mh) .. " / " .. tostring(CDB.oh),
		"Pole in bags: " .. tostring(FindPole()) .. "   Free bag slots: " .. FreeBagSlots(),
		"SoftTargetInteract: " .. tostring(GetCVar("SoftTargetInteract"))
			.. "   autoLootDefault: " .. tostring(GetCVar("autoLootDefault"))
			.. "   ActionButtonUseKeyDown: " .. tostring(GetCVar("ActionButtonUseKeyDown")),
		"Auto loot: " .. tostring(DB.autoLoot) .. "   Louder splash: " .. tostring(DB.loudSplash)
			.. "   Weapons back in combat: " .. tostring(DB.combatSwap),
		"Volumes: sfx " .. tostring(GetCVar("Sound_SFXVolume")) .. "  music " .. tostring(GetCVar("Sound_MusicVolume"))
			.. "  ambience " .. tostring(GetCVar("Sound_AmbienceVolume")),
		"Settings to restore: " .. (CDB.saved and next(CDB.saved) and "yes" or "none"),
		"Cast key binding now: " .. tostring(DB.castKey and GetBindingAction(DB.castKey, true)),
	}
	if not debugFrame then
		local f = CreateFrame("Frame", "GamepadFishingDebug", UIParent, "BackdropTemplate")
		f:SetSize(560, 260)
		f:SetPoint("CENTER")
		f:SetFrameStrata("DIALOG")
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
		f:EnableMouse(true)
		local eb = CreateFrame("EditBox", nil, f)
		eb:SetMultiLine(true)
		eb:SetFontObject(ChatFontNormal)
		eb:SetPoint("TOPLEFT", 16, -16)
		eb:SetPoint("BOTTOMRIGHT", -16, 40)
		eb:SetAutoFocus(true)
		eb:SetScript("OnEscapePressed", function() f:Hide() end)
		local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		close:SetSize(90, 24)
		close:SetPoint("BOTTOM", 0, 12)
		close:SetText(CLOSE or "Close")
		close:SetScript("OnClick", function() f:Hide() end)
		f.eb = eb
		debugFrame = f
	end
	debugFrame.eb:SetText(table.concat(lines, "\n"))
	debugFrame:Show()
	debugFrame.eb:SetFocus()
	debugFrame.eb:HighlightText()
end

---------------------------------------------------------------------------
-- Settings panel (Options > AddOns > Gamepad Fishing)
---------------------------------------------------------------------------
local category

local function BuildSettings()
	local panel = CreateFrame("Frame")
	panel:Hide()  -- the Settings window shows it
	panel.name = "Gamepad Fishing"

	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("Gamepad Fishing")

	local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
	sub:SetText("One button for your pole, one to cast and reel in. Buttons can't be changed in combat.")

	local y = -70

	local function KeyPicker(which, label, tip)
		local l = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		l:SetPoint("TOPLEFT", 20, y - 6)
		l:SetText(label)
		local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
		b:SetSize(220, 24)
		b:SetPoint("TOPLEFT", 140, y - 2)
		local clear = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
		clear:SetSize(70, 24)
		clear:SetPoint("LEFT", b, "RIGHT", 6, 0)
		clear:SetText("Clear")
		local function Refresh()
			if DF.IsCatching(which) then
				b:SetText("|cffffd100Press a key or button...|r")
			else
				b:SetText(KeyText(DB[which]))
			end
		end
		b:SetScript("OnClick", function() DF.StartCatch(which) end)
		clear:SetScript("OnClick", function() DF.SetKey(which, nil) end)
		refreshers[#refreshers + 1] = Refresh
		local d = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		d:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -10)
		d:SetText(tip)
		y = y - 56
	end

	local function Check(label, tip, key, onChange)
		local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
		cb:SetPoint("TOPLEFT", 16, y)
		local t = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		t:SetPoint("LEFT", cb, "RIGHT", 4, 0)
		t:SetText(label)
		local d = cb:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -2)
		d:SetText(tip)
		cb:SetScript("OnClick", function(s)
			DB[key] = s:GetChecked() and true or false
			if onChange then onChange() end
		end)
		refreshers[#refreshers + 1] = function() cb:SetChecked(DB[key]) end
		y = y - 40
	end

	KeyPicker("poleKey", "Pole button:",
		"Equips your fishing pole. Press again to put your weapons back.")
	KeyPicker("castKey", "Fishing button:",
		"Casts, then reels in. Only used while your pole is equipped and you're out of combat.")

	Check("Auto loot while fishing",
		"Turns on auto loot while your pole is equipped, so catches go straight to your bags.",
		"autoLoot", DF.RefreshFishingSettings)
	Check("Louder bobber splash",
		"Sound effects up, music and ambience off while your pole is equipped. Your volumes come back after.",
		"loudSplash", DF.RefreshFishingSettings)
	Check("Put my weapons back when combat starts",
		"If something attacks you while you're fishing, your weapons go back on automatically.",
		"combatSwap")

	local help = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	help:SetPoint("TOPLEFT", 16, y - 16)
	help:SetWidth(580)
	help:SetJustifyH("LEFT")
	help:SetText("Slash commands: /gfish (this page), /gfish pole, /gfish cast, /gfish debug")

	local warn = panel:CreateFontString(nil, "ARTWORK", "GameFontRedSmall")
	warn:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -10)
	warn:SetWidth(580)
	warn:SetJustifyH("LEFT")
	refreshers[#refreshers + 1] = function()
		warn:SetText(GetCVar("SoftTargetInteract") == nil
			and "This client has no soft-target interact, so reeling in with a button won't work." or "")
	end

	panel:SetScript("OnShow", RefreshPanel)
	panel:SetScript("OnHide", function() DF.StopCatch() end)

	category = Settings.RegisterCanvasLayoutCategory(panel, "Gamepad Fishing")
	Settings.RegisterAddOnCategory(category)
end

local function OpenSettings()
	if category then Settings.OpenToCategory(category:GetID()) end
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_GAMEPADFISHING1 = "/gamepadfishing"
SLASH_GAMEPADFISHING2 = "/gfish"
SlashCmdList.GAMEPADFISHING = function(msg)
	local cmd = (msg or ""):lower():match("^%s*(%S*)")
	if cmd == "pole" or cmd == "cast" then
		local which = cmd .. "Key"
		if InCombatLockdown() then Print("Can't change keys in combat."); return end
		Print("Press the key or controller button for " .. LABEL[which] .. ". (Esc cancels.)")
		DF.StartCatch(which)
	elseif cmd == "debug" then
		ShowDebug()
	else
		OpenSettings()
	end
end

-- The panel needs the saved settings, so build it once they're loaded.
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
	BuildSettings()
	if GetCVar("SoftTargetInteract") == nil then
		Print("|cffff6060This client has no soft-target interact, so reeling in with a button won't work.|r")
	end
end)
