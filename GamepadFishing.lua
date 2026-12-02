-- Gamepad Fishing
-- Controller fishing for WoW Forever. Two buttons, nothing else:
--   Pole button:    equip your fishing pole; press again to put your weapons back.
--   Fishing button: press to cast, press again to reel in.
--   Lure button:    puts the best lure in your bags on your pole.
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
	lureKey = nil,    -- apply lure button
	barIcons = true,    -- show the buttons' icons on the gamepad bar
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
local LABEL = { poleKey = "Pole on/off", castKey = "Cast / reel in", lureKey = "Apply lure" }
local KEYS = { "poleKey", "castKey", "lureKey" }

local function Print(msg)
	print("|cff33ccffGamepad Fishing:|r " .. msg)
end

-- "SHIFT-PAD1" -> "LT + A" when your triggers act as modifiers.
local function KeyText(k)
	if not k then return "not set" end
	local base = k:match("([^%-]+)$") or k
	local parts = {}
	for _, m in ipairs({ "ALT", "CTRL", "SHIFT" }) do
		if k:find(m .. "-", 1, true) then
			local name = ({ ALT = "Alt", CTRL = "Ctrl", SHIFT = "Shift" })[m]
			local pad = GetCVar("GamePadEmulate" .. name)
			parts[#parts + 1] = (pad and pad ~= "" and pad ~= "none") and GetBindingText(pad) or GetBindingText(m)
		end
	end
	parts[#parts + 1] = GetBindingText(base)
	return table.concat(parts, " + ")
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

---------------------------------------------------------------------------
-- Lure button. Secure macro "/use <lure>" then "/use 16" (your pole).
-- Picks the strongest lure in your bags; updated out of combat.
---------------------------------------------------------------------------
-- itemID = fishing bonus
local LURES = {
	[6529] = 25,   -- Shiny Bauble
	[6530] = 50,   -- Nightcrawlers
	[6811] = 50,   -- Aquadynamic Fish Lens
	[6532] = 75,   -- Bright Baubles
	[7307] = 75,   -- Flesh Eating Worm
	[6533] = 100,  -- Aquadynamic Fish Attractor
}

local function BestLure()
	local bestID, bestBonus
	for bag = 0, BAGS do
		for slot = 1, (NumSlots(bag) or 0) do
			local id = ItemID(SlotLink(bag, slot))
			local bonus = id and LURES[id]
			if bonus and (not bestBonus or bonus > bestBonus) then bestID, bestBonus = id, bonus end
		end
	end
	return bestID
end

local lureBtn = CreateFrame("Button", "GamepadFishingLure", UIParent, "SecureActionButtonTemplate, SecureHandlerBaseTemplate")
lureBtn:SetSize(1, 1)
lureBtn:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
lureBtn:SetAlpha(0)
lureBtn:EnableMouse(false)
lureBtn:RegisterForClicks("AnyDown", "AnyUp")
lureBtn:SetAttribute("pressphase", true)
lureBtn:WrapScript(lureBtn, "OnClick", [[
	if down ~= nil and down ~= self:GetAttribute("pressphase") then return false end
]])
lureBtn:HookScript("OnClick", function(_, _, down)
	if down ~= GetCVarBool("ActionButtonUseKeyDown") then return end
	if not lureBtn:GetAttribute("type") then Print("No lure in your bags.") end
end)

local currentLure
function DF.UpdateLure()
	if InCombatLockdown() then return end
	currentLure = BestLure()
	if currentLure then
		lureBtn:SetAttribute("type", "macro")
		lureBtn:SetAttribute("macrotext", "/use item:" .. currentLure .. "\n/use " .. MH)
	else
		lureBtn:SetAttribute("type", nil)
		lureBtn:SetAttribute("macrotext", nil)
	end
end

local function ApplyPhase()
	if InCombatLockdown() then return end
	local phase = GetCVarBool("ActionButtonUseKeyDown") and true or false
	castBtn:SetAttribute("pressphase", phase)
	lureBtn:SetAttribute("pressphase", phase)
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
	if not DB then return end
	if InCombatLockdown() then
		if DF.UpdateIcons then DF.UpdateIcons() end
		return
	end
	ClearOverrideBindings(keyOwner)
	if DB.poleKey then
		SetOverrideBindingClick(keyOwner, true, DB.poleKey, "GamepadFishingPole", "LeftButton")
	end
	local fishing = not inCombat and PoleEquipped()
	if DB.lureKey and fishing then
		SetOverrideBindingClick(keyOwner, true, DB.lureKey, "GamepadFishingLure", "LeftButton")
	end
	if DB.castKey and fishing then
		if reeling then
			SetOverrideBinding(keyOwner, true, DB.castKey, "INTERACTTARGET")
		else
			SetOverrideBindingClick(keyOwner, true, DB.castKey, "GamepadFishingCast", "LeftButton")
		end
	end
	if DF.UpdateIcons then DF.UpdateIcons() end
end

function DF.SetKey(which, key)
	if InCombatLockdown() then Print("Can't change keys in combat."); return end
	for _, other in ipairs(KEYS) do
		if key and other ~= which and DB[other] == key then
			Print(KeyText(key) .. " is already your " .. LABEL[other] .. " button.")
			RefreshPanel()
			return
		end
	end
	DB[which] = key
	Print(LABEL[which] .. ": " .. KeyText(key))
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
-- Icons on Forever's gamepad bar. The d-pad and face buttons are
-- "...TopBarActionButton1-8" in two groups of four: d-pad on the left, face
-- buttons on the right. Gamepad Fishing draws its icon over the bar button for
-- each of its keys, only while that key does something and only while you
-- hold the key's modifier (so "LT + A" shows on A while LT is held).
---------------------------------------------------------------------------
local SIDE = {
	PADDUP = { "dpad", "top" }, PADDDOWN = { "dpad", "bottom" },
	PADDLEFT = { "dpad", "left" }, PADDRIGHT = { "dpad", "right" },
	PAD4 = { "face", "top" }, PAD1 = { "face", "bottom" },
	PAD3 = { "face", "left" }, PAD2 = { "face", "right" },
}

local barCache = {}

local function BarButtonSized(f)
	if not (f and f.IsVisible and f:IsVisible()) then return false end
	local w, h = f:GetSize()
	return w and h and w >= 8 and h >= 8 and w <= 100 and h <= 100
end

local function ScanBar()
	wipe(barCache)
	local groups = {}
	local f = EnumerateFrames()
	while f do
		pcall(function()
			local name = f:GetName()
			local n = name and name:match("^GamepadMainActionBarFrame.*TopBarActionButton(%d+)$")
			if n and BarButtonSized(f) then
				local g = math.floor((tonumber(n) - 1) / 4) + 1
				groups[g] = groups[g] or {}
				local x, y = f:GetCenter()
				if x and y then table.insert(groups[g], { f = f, x = x, y = y }) end
			end
		end)
		f = EnumerateFrames(f)
	end
	local list = {}
	for _, g in pairs(groups) do
		if #g >= 2 then
			local sx = 0
			for _, b in ipairs(g) do sx = sx + b.x end
			g.x = sx / #g
			list[#list + 1] = g
		end
	end
	if #list < 2 then return end
	table.sort(list, function(a, b) return a.x < b.x end)
	local named = { dpad = list[1], face = list[#list] }
	for base, where in pairs(SIDE) do
		local best
		for _, b in ipairs(named[where[1]]) do
			local side = where[2]
			if not best
				or (side == "top" and b.y > best.y) or (side == "bottom" and b.y < best.y)
				or (side == "left" and b.x < best.x) or (side == "right" and b.x > best.x) then
				best = b
			end
		end
		barCache[base] = best and best.f
	end
end

local function BarButtonFor(base)
	if not SIDE[base] then return nil end
	local f = barCache[base]
	if not BarButtonSized(f) then
		ScanBar()
		f = barCache[base]
	end
	return BarButtonSized(f) and f or nil
end

local function CurrentMods()
	return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
		.. (IsShiftKeyDown() and "SHIFT-" or "")
end

local overlays = {}

local function Overlay(which)
	local o = overlays[which]
	if o then return o end
	o = CreateFrame("Frame", nil, UIParent)
	o:EnableMouse(false)
	o:Hide()
	o.icon = o:CreateTexture(nil, "OVERLAY")
	o.icon:SetAllPoints()
	o.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	overlays[which] = o
	return o
end

local function ItemIcon(idOrLink)
	if not idOrLink then return nil end
	local _, _, _, _, icon = GetInstant(idOrLink)
	return icon
end

-- What each key shows right now (nil = the key isn't doing anything).
local function IconFor(which)
	local fishing = PoleEquipped()
	if which == "poleKey" then
		if fishing then
			return ItemIcon(CDB.mh) or ItemIcon(CDB.oh) or "Interface\\Icons\\INV_Sword_04"
		end
		return ItemIcon(CDB.pole) or ItemIcon(FindPole()) or "Interface\\Icons\\INV_Fishingpole_02"
	end
	if not fishing or inCombat then return nil end
	if which == "castKey" then
		return reeling and "Interface\\Icons\\INV_Misc_Fish_02" or "Interface\\Icons\\Trade_Fishing"
	end
	if which == "lureKey" then
		return currentLure and ItemIcon(currentLure) or nil
	end
end

function DF.UpdateIcons()
	if not DB then return end
	local mods = CurrentMods()
	for _, which in ipairs(KEYS) do
		local o = Overlay(which)
		local key = DB[which]
		local base = key and (key:match("([^%-]+)$") or key)
		local keyMods = key and key:sub(1, #key - #base) or ""
		local icon = DB.barIcons and key and keyMods == mods and IconFor(which)
		local f = icon and BarButtonFor(base)
		if f then
			o:ClearAllPoints()
			o:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
			o:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
			o:SetFrameStrata(f:GetFrameStrata())
			o:SetFrameLevel(f:GetFrameLevel() + 5)
			o.icon:SetTexture(icon)
			o:Show()
		else
			o:Hide()
		end
	end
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
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("MODIFIER_STATE_CHANGED")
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
		DF.UpdateLure()
		DF.ApplyKeys()
		-- The gamepad bar finishes setting up a moment after login.
		C_Timer.After(2, DF.UpdateIcons)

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
		DF.UpdateLure()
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

	elseif event == "BAG_UPDATE_DELAYED" then
		DF.UpdateLure()
		DF.UpdateIcons()

	elseif event == "MODIFIER_STATE_CHANGED" then
		DF.UpdateIcons()

	elseif event == "CVAR_UPDATE" then
		ApplyPhase()
	end
end)

---------------------------------------------------------------------------
-- /gfish
---------------------------------------------------------------------------

-- /gfish debug: everything useful for a bug report, in a box you can copy.
local debugFrame
local function ShowDebug()
	local version, build, _, iface = GetBuildInfo()
	local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	local lines = {
		"Gamepad Fishing " .. tostring(meta and meta(ADDON, "Version")),
		"Client: " .. tostring(version) .. " (" .. tostring(build) .. "), interface " .. tostring(iface),
		"Fishing spell: " .. tostring(FISHING),
		"Pole key: " .. tostring(DB.poleKey) .. "   Cast key: " .. tostring(DB.castKey)
			.. "   Lure key: " .. tostring(DB.lureKey),
		"Lure in bags: " .. tostring(currentLure) .. "   Lure button: " .. tostring(lureBtn:GetAttribute("macrotext")):gsub("\n", " | "),
		"Bar buttons: " .. (function()
			local out = {}
			for _, which in ipairs(KEYS) do
				local k = DB[which]
				local base = k and (k:match("([^%-]+)$") or k)
				local f = base and BarButtonFor(base)
				out[#out + 1] = which .. "=" .. (f and (f:GetName() or "?") or "none")
					.. (overlays[which] and overlays[which]:IsShown() and " (icon shown)" or "")
			end
			return table.concat(out, ", ")
		end)(),
		"Trigger modifiers: shift=" .. tostring(GetCVar("GamePadEmulateShift")) .. " ctrl="
			.. tostring(GetCVar("GamePadEmulateCtrl")) .. " alt=" .. tostring(GetCVar("GamePadEmulateAlt")),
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
	KeyPicker("lureKey", "Lure button:",
		"Puts the best lure in your bags on your pole. Only used while your pole is equipped.")

	Check("Auto loot while fishing",
		"Turns on auto loot while your pole is equipped, so catches go straight to your bags.",
		"autoLoot", DF.RefreshFishingSettings)
	Check("Louder bobber splash",
		"Sound effects up, music and ambience off while your pole is equipped. Your volumes come back after.",
		"loudSplash", DF.RefreshFishingSettings)
	Check("Put my weapons back when combat starts",
		"If something attacks you while you're fishing, your weapons go back on automatically.",
		"combatSwap")
	Check("Show icons on the gamepad bar",
		"Shows each button's icon on your d-pad or face buttons while it does something. Hold the trigger to see trigger combos.",
		"barIcons", function() DF.UpdateIcons() end)

	local help = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	help:SetPoint("TOPLEFT", 16, y - 16)
	help:SetWidth(580)
	help:SetJustifyH("LEFT")
	help:SetText("Hold a trigger while picking a button to use a combo like LT + A.\n\n"
		.. "Slash commands: /gfish (this page), /gfish pole, /gfish cast, /gfish lure, /gfish debug")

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
	if cmd == "pole" or cmd == "cast" or cmd == "lure" then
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
