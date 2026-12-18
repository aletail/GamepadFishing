-- Gamepad Fishing
-- Controller fishing for WoW Forever. A few buttons, nothing else:
--   Pole button:    equip your fishing pole; press again to put your weapons back.
--   X button:       while your pole is equipped, press to cast, press again to reel in.
--   Lure button:    puts the best lure in your bags on your pole.
--
-- How the buttons work: for a d-pad or face button (on any trigger layer),
-- Gamepad Fishing puts a small macro into that slot of WoW Forever's gamepad
-- bar, the same way DpadHeal does. Forever keeps handling the controller, so
-- LT/RT layers and the bar's icons just work. The fishing and lure slots only
-- fish while your pole is equipped and you're out of combat; otherwise they
-- do whatever the slot held before.
--
-- Other buttons (bumpers, stick clicks, keyboard keys) get a plain binding.
--
-- Reeling in uses the game's own "Interact with Target" with soft targeting,
-- which picks up your bobber without the mouse.

local ADDON = ...
local DF = {}
_G.GamepadFishing = DF

local DEFAULTS = {
	loudSplash = true,  -- sound effects up, music and ambience off while the pole is equipped
	combatSwap = true,  -- put your weapons back when combat starts
	fishOnX = true,     -- X casts and reels in while the pole is equipped
	sfxLevel = 1,       -- louder splash: sound effects volume while fishing (0-1)
	musicLevel = 0,     -- louder splash: music volume while fishing
	ambienceLevel = 0,  -- louder splash: ambience volume while fishing
	lureChoose = true,  -- lure button: choose from a list when you carry more than one kind
}

-- Per character (bars, weapons and poles are per character).
local CHAR_DEFAULTS = {
	mh = nil,       -- main hand link to put back
	oh = nil,       -- off hand link to put back
	pole = nil,     -- itemID of the pole you last used (preferred next time)
	saved = nil,    -- game settings Gamepad Fishing changed while fishing, to restore
	buttons = {},   -- [which] = { slot = n, key = "PADDLEFT", layer = "LT", orig = {...} }
	                --        or { key = "PADRSHOULDER" } for a plain binding
}

local DB, CDB
local MH, OH = 16, 17
local KEYS = { "poleKey", "castKey", "lureKey" }
local LABEL = { poleKey = "Pole on/off", castKey = "Fishing (X)", lureKey = "Apply lure" }
local FISH_KEY = "PAD3"  -- X on Xbox, Square on PlayStation
local MACRO = { poleKey = "GF Pole", castKey = "GF Fish", lureKey = "GF Lure" }
local BUTTON = { poleKey = "GamepadFishingPole", castKey = "GamepadFishingCast", lureKey = "GamepadFishingLure" }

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
local function SpellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
	if GetSpellTexture then return GetSpellTexture(id) end
end
local FISHING = SpellName(7620) or SpellName(131474) or "Fishing"

local function Phase()
	return GetCVarBool("ActionButtonUseKeyDown") and true or false
end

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

local function ItemIcon(idOrLink)
	if not idOrLink then return nil end
	local _, _, _, _, icon = GetInstant(idOrLink)
	return icon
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
-- Soft targeting is left alone: WoW Forever's gamepad UI manages it (and
-- changing it there costs a long hitch).
local function EnterFishingSettings()
	if CDB.saved then return end
	local t0 = debugprofilestop()
	local want = {}
	if DB.loudSplash then
		want.Sound_SFXVolume = tostring(DB.sfxLevel)
		want.Sound_MusicVolume = tostring(DB.musicLevel)
		want.Sound_AmbienceVolume = tostring(DB.ambienceLevel)
	end
	CDB.saved = {}
	for k, v in pairs(want) do
		local cur = GetCVar(k)
		if cur ~= nil and tonumber(cur) ~= tonumber(v) then
			CDB.saved[k] = cur
			local t1 = debugprofilestop()
			SetCVar(k, v)
			if DF.LogTime then DF.LogTime(k, debugprofilestop() - t1) end
		end
	end
	if DF.LogTime then DF.LogTime("settings on", debugprofilestop() - t0) end
end

local function LeaveFishingSettings()
	if not CDB.saved then return end
	local t0 = debugprofilestop()
	for k, v in pairs(CDB.saved) do
		local t1 = debugprofilestop()
		SetCVar(k, v)
		if DF.LogTime then DF.LogTime(k, debugprofilestop() - t1) end
	end
	CDB.saved = nil
	if DF.LogTime then DF.LogTime("settings off", debugprofilestop() - t0) end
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
		local mh = GetInventoryItemLink("player", MH)
		if mh then CDB.mh, CDB.oh = mh, oh end  -- never forget weapons for an empty slot
		CDB.pole = ItemID(pole)
		EquipItemByName(pole, MH)
	end
end

-- Pressed by the pole slot's macro or the pole binding. Once per press.
local poleBtn = CreateFrame("Button", "GamepadFishingPole", UIParent)
poleBtn:SetSize(1, 1)
poleBtn:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
poleBtn:SetAlpha(0)
poleBtn:EnableMouse(false)
poleBtn:RegisterForClicks("AnyDown", "AnyUp")
poleBtn:SetScript("OnClick", function(_, _, down)
	if down ~= nil and down ~= Phase() then return end
	DF.TogglePole()
end)

---------------------------------------------------------------------------
-- Fishing and lure buttons (secure). Each has an "on" action (fish / apply
-- lure) and an "off" action (whatever its bar slot held before). "On" only
-- while your pole is equipped and you're out of combat.
---------------------------------------------------------------------------
local SWITCH = [[
	if down ~= nil and down ~= self:GetAttribute("pressphase") then return false end
	local side = (self:GetAttribute("fishing") and not PlayerInCombat()) and "on-" or "off-"
	self:SetAttribute("type", self:GetAttribute(side .. "type"))
	self:SetAttribute("spell", self:GetAttribute(side .. "spell"))
	self:SetAttribute("macro", self:GetAttribute(side .. "macro"))
	self:SetAttribute("item", self:GetAttribute(side .. "item"))
	self:SetAttribute("macrotext", self:GetAttribute(side .. "macrotext"))
]]

local function SecureButton(name)
	local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate, SecureHandlerBaseTemplate")
	b:SetSize(1, 1)
	b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
	b:SetAlpha(0)
	b:EnableMouse(false)
	b:RegisterForClicks("AnyDown", "AnyUp")
	b:SetAttribute("pressphase", true)
	b:WrapScript(b, "OnClick", SWITCH)
	return b
end

local castBtn = SecureButton("GamepadFishingCast")
castBtn:SetAttribute("on-type", "spell")
castBtn:SetAttribute("on-spell", FISHING)

local lureBtn = SecureButton("GamepadFishingLure")
-- The lure itself is applied by the slot macro's own /use lines (a macro
-- can't run another macro). This button only does the slot's original
-- action, and explains when there's no lure.
lureBtn:HookScript("OnClick", function(self, _, down)
	if down ~= nil and down ~= Phase() then return end
	if not self:GetAttribute("fishing") or InCombatLockdown() then return end
	if not DF.currentLure then
		Print("No lure in your bags.")
	elseif DF.ChoosingLure() then
		DF.OpenLurePicker()
	end
end)

local SECURE = { castKey = castBtn, lureKey = lureBtn }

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

-- Every kind of lure in your bags, strongest first.
local function LureList()
	local seen, list = {}, {}
	for bag = 0, BAGS do
		for slot = 1, (NumSlots(bag) or 0) do
			local id = ItemID(SlotLink(bag, slot))
			if id and LURES[id] and not seen[id] then
				seen[id] = true
				list[#list + 1] = { id = id, bonus = LURES[id] }
			end
		end
	end
	table.sort(list, function(a, b)
		if a.bonus ~= b.bonus then return a.bonus > b.bonus end
		return a.id < b.id
	end)
	return list
end

local currentLure
local lureList = {}
function DF.UpdateLure()
	currentLure = BestLure()
	DF.currentLure = currentLure
	lureList = LureList()
	if DF.RefreshLurePicker then DF.RefreshLurePicker() end
end

-- Choosing shows the list only when there's a choice to make.
local function ChoosingLure()
	return DB.lureChoose and #lureList > 1
end

-- Out of combat: tell the secure buttons whether you're fishing.
local function UpdateSecureState()
	if InCombatLockdown() then return end
	local fishing = PoleEquipped()
	local phase = Phase()
	for _, b in pairs(SECURE) do
		b:SetAttribute("fishing", fishing)
		b:SetAttribute("pressphase", phase)
	end
end


---------------------------------------------------------------------------
-- Lure picker: a small window listing your lures. While it's open the
-- d-pad picks, A applies and B closes (mouse clicks work too). Each lure is
-- a secure button that runs "/use <lure>" then "/use 16" itself.
---------------------------------------------------------------------------
DF.ChoosingLure = ChoosingLure

local picker = CreateFrame("Frame", "GamepadFishingLurePicker", UIParent, "BackdropTemplate")
picker:SetSize(280, 150)
picker:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 260)
picker:SetFrameStrata("DIALOG")
picker:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
picker:SetBackdropColor(0, 0, 0, 0.85)
picker:SetBackdropBorderColor(0.3, 0.7, 1, 1)
picker:Hide()

local pickerTitle = picker:CreateFontString(nil, "ARTWORK", "GameFontNormal")
pickerTitle:SetPoint("TOP", 0, -10)
pickerTitle:SetText("Choose a lure")

-- Layout, top to bottom: title, icons (with bonus under each), lure name, hint.
local pickerName = picker:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
pickerName:SetPoint("TOP", 0, -98)

local pickerHint = picker:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
pickerHint:SetPoint("BOTTOM", 0, 10)
pickerHint:SetText("D-pad: choose    " .. GetBindingText("PAD1") .. ": apply    " .. GetBindingText("PAD2") .. ": close")

local rows = {}
local selected = 1
local pickerOwner = CreateFrame("Frame")

local function CloseLurePicker()
	if InCombatLockdown() then return end
	ClearOverrideBindings(pickerOwner)
	picker:Hide()
end
DF.CloseLurePicker = CloseLurePicker

local function Row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", "GamepadFishingLureChoice" .. i, picker, "SecureActionButtonTemplate, SecureHandlerBaseTemplate")
	r:SetSize(40, 40)
	r:RegisterForClicks("AnyDown", "AnyUp")
	r:SetAttribute("type", "macro")
	r:SetAttribute("pressphase", true)
	r:WrapScript(r, "OnClick", [[
		if down ~= nil and down ~= self:GetAttribute("pressphase") then return false end
	]])
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetAllPoints()
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.count = r:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	r.count:SetPoint("BOTTOMRIGHT", -2, 2)
	r.bonus = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.bonus:SetPoint("TOP", r, "BOTTOM", 0, -4)
	r.ring = r:CreateTexture(nil, "OVERLAY")
	r.ring:SetPoint("TOPLEFT", -3, 3)
	r.ring:SetPoint("BOTTOMRIGHT", 3, -3)
	r.ring:SetColorTexture(0.3, 0.7, 1, 0.5)
	r.ring:SetDrawLayer("BACKGROUND")
	r:SetScript("OnEnter", function(self)
		selected = self.index
		DF.RefreshLurePicker()
	end)
	r:HookScript("OnClick", function(_, _, down)
		if down ~= nil and down ~= Phase() then return end
		C_Timer.After(0, CloseLurePicker)
	end)
	rows[i] = r
	return r
end

local function Select(i)
	if #lureList == 0 then return end
	selected = ((i - 1) % #lureList) + 1
	DF.RefreshLurePicker()
	-- A applies whatever is selected.
	if not InCombatLockdown() and picker:IsShown() then
		SetOverrideBindingClick(pickerOwner, true, "PAD1", "GamepadFishingLureChoice" .. selected, "LeftButton")
		SetOverrideBindingClick(pickerOwner, true, "ENTER", "GamepadFishingLureChoice" .. selected, "LeftButton")
	end
end

function DF.RefreshLurePicker()
	if not picker:IsShown() or InCombatLockdown() then return end
	if #lureList == 0 then CloseLurePicker(); return end
	if selected > #lureList then selected = 1 end
	local phase = Phase()
	local w = #lureList * 52 - 12
	picker:SetWidth(math.max(280, w + 40, pickerHint:GetStringWidth() + 30, pickerName:GetStringWidth() + 30))
	for i, r in ipairs(rows) do if i > #lureList then r:Hide() end end
	for i, l in ipairs(lureList) do
		local r = Row(i)
		r.index = i
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", picker, "TOP", -w / 2 + (i - 1) * 52, -34)
		r:SetAttribute("macrotext", "/use item:" .. l.id .. "\n/use " .. MH)
		r:SetAttribute("pressphase", phase)
		r.icon:SetTexture(ItemIcon(l.id))
		local n = (C_Item and C_Item.GetItemCount or GetItemCount)(l.id)
		r.count:SetText(n and n > 1 and n or "")
		r.bonus:SetText("+" .. l.bonus)
		r.ring:SetShown(i == selected)
		r:Show()
		if i == selected then
			local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(l.id))
				or (GetItemInfo and GetItemInfo(l.id))
			pickerName:SetText(name or ("item " .. l.id))
		end
	end
end

-- Insecure helper buttons the d-pad and B click while the window is open.
local nav = CreateFrame("Button", "GamepadFishingLureNav", UIParent)
nav:RegisterForClicks("AnyDown")
nav:SetScript("OnClick", function(_, button)
	if button == "Close" then CloseLurePicker(); return end
	Select(selected + ((button == "Prev") and -1 or 1))
end)

function DF.OpenLurePicker()
	if InCombatLockdown() or #lureList == 0 then return end
	selected = 1
	picker:Show()
	DF.RefreshLurePicker()
	ClearOverrideBindings(pickerOwner)
	for _, k in ipairs({ "PADDLEFT", "PADDUP", "LEFT", "UP" }) do
		SetOverrideBindingClick(pickerOwner, true, k, "GamepadFishingLureNav", "Prev")
	end
	for _, k in ipairs({ "PADDRIGHT", "PADDDOWN", "RIGHT", "DOWN" }) do
		SetOverrideBindingClick(pickerOwner, true, k, "GamepadFishingLureNav", "Next")
	end
	for _, k in ipairs({ "PAD2", "ESCAPE" }) do
		SetOverrideBindingClick(pickerOwner, true, k, "GamepadFishingLureNav", "Close")
	end
	Select(1)
end

---------------------------------------------------------------------------
-- Forever's gamepad bar. The d-pad and face buttons are
-- "...TopBarActionButton1-8" in two groups of four: d-pad on the left, face
-- buttons on the right. The bar changes what they hold for LT/RT layers.
---------------------------------------------------------------------------
local SIDE = {
	PADDUP = { "dpad", "top" }, PADDDOWN = { "dpad", "bottom" },
	PADDLEFT = { "dpad", "left" }, PADDRIGHT = { "dpad", "right" },
	PAD4 = { "face", "top" }, PAD1 = { "face", "bottom" },
	PAD3 = { "face", "left" }, PAD2 = { "face", "right" },
}

local barCache = {}  -- [base key] = the d-pad / face button frame
local barAll = {}    -- every action button on the gamepad bar (all layers it shows)

local function BarButtonSized(f)
	if not (f and f.IsVisible and f:IsVisible()) then return false end
	local w, h = f:GetSize()
	return w and h and w >= 8 and h >= 8 and w <= 100 and h <= 100
end

-- Walking every frame is slow, so it's done at most every few seconds
-- (or right away when you pick a button).
local lastScan, scanCount, scanMs = 0, 0, 0
local function ScanBar(force)
	if not force and GetTime() - lastScan < 5 then return end
	lastScan = GetTime()
	scanCount = scanCount + 1
	local t0 = debugprofilestop()
	wipe(barCache)
	wipe(barAll)
	local groups = {}
	local getName = UIParent.GetName
	local f = EnumerateFrames()
	while f do
		local ok, name = pcall(getName, f)
		if ok and name and name:find("^GamepadMainActionBarFrame") and name:find("ActionButton%d+$") then
			barAll[#barAll + 1] = f
			local n = name:match("TopBarActionButton(%d+)$")
			if n and BarButtonSized(f) then
				local g = math.floor((tonumber(n) - 1) / 4) + 1
				groups[g] = groups[g] or {}
				local x, y = f:GetCenter()
				if x and y then table.insert(groups[g], { f = f, x = x, y = y }) end
			end
		end
		f = EnumerateFrames(f)
	end
	scanMs = debugprofilestop() - t0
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

-- The action slot a bar button holds right now (changes with the layer).
local function FrameAction(f)
	local a = f and rawget(f, "action")
	if type(a) ~= "number" and f and f.GetAttribute then a = f:GetAttribute("action") end
	return (type(a) == "number" and a > 0) and a or nil
end

-- Which triggers are held right now ("LT", "RT", "LT+RT" or nil).
local function HeldLayer()
	local ok, layer = pcall(function()
		local dev = C_GamePad.GetActiveDeviceID()
		local state = dev and C_GamePad.GetDeviceMappedState(dev)
		if not state then return nil end
		local function Held(binding)
			local i = C_GamePad.ButtonBindingToIndex(binding)
			return i and state.buttons[i + 1] or false
		end
		local lt, rt = Held("PADLTRIGGER"), Held("PADRTRIGGER")
		if lt and rt then return "LT+RT" end
		return (lt and "LT") or (rt and "RT") or nil
	end)
	return ok and layer or nil
end

local function ButtonText(b)
	if not b then return "not set" end
	if b.slot and not b.key then
		local layer = b.layer and (b.layer:gsub("LT", GetBindingText("PADLTRIGGER")):gsub("RT", GetBindingText("PADRTRIGGER")) .. " layer, ") or ""
		return layer .. "bar slot " .. b.slot
	end
	if b.slot then
		if b.layer then
			local layer = b.layer:gsub("LT", GetBindingText("PADLTRIGGER")):gsub("RT", GetBindingText("PADRTRIGGER"))
			return layer .. " + " .. GetBindingText(b.key)
		end
		local f = BarButtonFor(b.key)
		local onLayer = f and FrameAction(f) and FrameAction(f) ~= b.slot
		return GetBindingText(b.key) .. (onLayer and " (trigger layer)" or "")
	end
	return GetBindingText(b.key)
end

---------------------------------------------------------------------------
-- Slot macros. Each holds "/click <our button>". The fishing and lure ones
-- show the fishing icon / lure while you're fishing and the original's icon
-- otherwise (#showtooltip [combat] ... covers fights).
---------------------------------------------------------------------------
local function Pickup(kind, idOrName)
	if kind == "spell" then
		((C_Spell and C_Spell.PickupSpell) or PickupSpell)(idOrName)
	elseif kind == "macro" then
		local i = GetMacroIndexByName(idOrName)
		if i and i > 0 then PickupMacro(i) end
	elseif kind == "item" then
		((C_Item and C_Item.PickupItem) or PickupItem)(idOrName)
	end
end

local function IsOurMacro(name)
	for _, m in pairs(MACRO) do if m == name then return true end end
	return false
end

local function ReadSlot(slot)
	if not HasAction(slot) then return { kind = "empty" } end
	local kind, id = GetActionInfo(slot)
	if kind == "spell" then return { kind = "spell", id = id } end
	if kind == "macro" then
		local name = GetActionText(slot)
		if IsOurMacro(name) then return { kind = "empty" } end
		return { kind = "macro", name = name }
	end
	if kind == "item" then return { kind = "item", id = id } end
	return { kind = kind or "unknown", id = id }
end

local function HoldsOurs(slot, which)
	return HasAction(slot) and GetActionInfo(slot) == "macro" and GetActionText(slot) == MACRO[which]
end

-- A name #showtooltip understands for what the slot held before.
local function OrigName(o)
	if not o then return nil end
	if o.kind == "spell" then return SpellName(o.id) end
	if o.kind == "item" then return "item:" .. tostring(o.id) end
	if o.kind == "macro" then
		local i = GetMacroIndexByName(o.name or "")
		local sid = i and i > 0 and GetMacroSpell and GetMacroSpell(i)
		return sid and SpellName(sid) or nil
	end
end

local function LinkName(link)
	return link and link:match("%[(.-)%]")
end

-- The pole slot uses the game's own /equip commands. Out of combat this
-- macro is rewritten whenever your gear or bags change.
local function PoleMacro(click)
	local lines = {}
	if PoleEquipped() then
		local mh, oh = LinkName(CDB.mh), LinkName(CDB.oh)
		if mh then lines[#lines + 1] = "/equipslot " .. MH .. " " .. mh end
		if oh then lines[#lines + 1] = "/equipslot " .. OH .. " " .. oh end
	else
		local pole = LinkName(FindPole())
		if pole then lines[#lines + 1] = "/equipslot " .. MH .. " " .. pole end
	end
	-- Nothing to equip: the button explains why.
	if #lines == 0 then return click end
	return table.concat(lines, "\n")
end

local function MacroText(which, b)
	local click = "/click " .. BUTTON[which] .. " LeftButton" .. (Phase() and " true" or "")
	if which == "poleKey" then return PoleMacro(click), nil end
	local orig = OrigName(b.orig)
	local fishingShow = (which == "castKey") and FISHING or (currentLure and ("item:" .. currentLure))
	local show
	if PoleEquipped() then
		if fishingShow and orig then
			show = "[combat] " .. orig .. "; " .. fishingShow
		elseif fishingShow then
			show = "[nocombat] " .. fishingShow
		else
			show = orig and ("[combat] " .. orig) or nil
		end
	else
		show = orig
	end
	local icon
	if not show and which == "lureKey" then
		-- Nothing for a tooltip to show: use a lure icon.
		icon = ItemIcon(currentLure or 6533) or "INV_Misc_Orb_03"
	end
	-- Lure: the slot macro applies it itself while you're fishing.
	if which == "lureKey" and PoleEquipped() and currentLure and not ChoosingLure() then
		click = "/use [nocombat] item:" .. currentLure .. "\n/use [nocombat] " .. MH .. "\n" .. click
	end
	return show and ("#showtooltip " .. show .. "\n" .. click) or click, icon
end

local function PoleIcon()
	if PoleEquipped() then
		return ItemIcon(CDB.mh) or ItemIcon(CDB.oh) or "INV_Sword_04"
	end
	return ItemIcon(CDB.pole) or ItemIcon(FindPole()) or "INV_Fishingpole_02"
end

local function EnsureMacro(which, b)
	local name = MACRO[which]
	local body, icon = MacroText(which, b)
	if which == "poleKey" then icon = PoleIcon() end
	icon = icon or "INV_MISC_QUESTIONMARK"
	local idx = GetMacroIndexByName(name)
	if idx and idx > 0 then
		local _, curIcon, curBody = GetMacroInfo(idx)
		if curBody ~= body or b.lastIcon ~= icon then
			EditMacro(idx, name, icon, body)
			b.lastIcon = icon
		end
		return idx
	end
	b.lastIcon = icon
	local _, numChar = GetNumMacros()
	if numChar >= (MAX_CHARACTER_MACROS or 30) then return nil end
	return CreateMacro(name, icon, body, true)
end

local function SetOffAttrs(which, o)
	local btn = SECURE[which]
	if not btn then return end
	local t, spell, macro, item
	if o and o.kind == "spell" then t, spell = "spell", o.id
	elseif o and o.kind == "macro" then t, macro = "macro", o.name
	elseif o and o.kind == "item" then t, item = "item", "item:" .. tostring(o.id) end
	btn:SetAttribute("off-type", t)
	btn:SetAttribute("off-spell", spell)
	btn:SetAttribute("off-macro", macro)
	btn:SetAttribute("off-item", item)
end

-- Put a slot back the way it was before Gamepad Fishing.
local function RestoreSlot(which)
	local b = CDB.buttons[which]
	if not (b and b.slot) or InCombatLockdown() then return end
	if HoldsOurs(b.slot, which) then
		local o = b.orig or { kind = "empty" }
		if GetCursorInfo() then ClearCursor() end
		if o.kind == "empty" then
			PickupAction(b.slot)
		else
			Pickup(o.kind, o.kind == "macro" and o.name or o.id)
			PlaceAction(b.slot)
		end
		ClearCursor()
	end
end

-- Make sure every slot button holds its macro with the right text and icon.
local syncPending = false
function DF.SyncSlots()
	if not CDB then return end
	if InCombatLockdown() then syncPending = true; return end
	if GetCursorInfo() then C_Timer.After(0.5, DF.SyncSlots); return end
	syncPending = false
	for _, which in ipairs(KEYS) do
		local b = CDB.buttons[which]
		if b and b.slot then
			if not HoldsOurs(b.slot, which) then
				b.orig = ReadSlot(b.slot)
				local idx = EnsureMacro(which, b)
				if idx then
					PickupMacro(idx)
					PlaceAction(b.slot)
					ClearCursor()
				else
					Print("Your character macro slots are full; free one so Gamepad Fishing can use the bar.")
				end
			else
				EnsureMacro(which, b)
			end
			SetOffAttrs(which, b.orig)
		else
			SetOffAttrs(which, nil)
			-- Not on the bar: don't leave our macro lying around.
			local idx = GetMacroIndexByName(MACRO[which])
			if idx and idx > 0 then DeleteMacro(idx) end
		end
	end
end

---------------------------------------------------------------------------
-- Bindings (top priority, owned by Gamepad Fishing):
--   plain-binding buttons (not on the gamepad bar)
--   while your line is out: the fishing button's key = Interact with Target
---------------------------------------------------------------------------
local keyOwner = CreateFrame("Frame")
local reeling = false
local inCombat = false
local softTarget = false  -- the game has picked something to interact with (NPC, object, bobber)
local triggersHeld = false  -- LT or RT held: X belongs to the gamepad bar's trigger layers

local function HasSoftInteract()
	local ok, exists = pcall(UnitExists, "softinteract")
	return ok and exists and true or false
end

function DF.ApplyKeys()
	if not CDB or InCombatLockdown() then return end
	ClearOverrideBindings(keyOwner)
	local fishing = not inCombat and PoleEquipped()
	for _, which in ipairs(KEYS) do
		local b = CDB.buttons[which]
		local fishingKey = (which == "castKey") and triggersHeld
		if b and not b.slot and not fishingKey and (which == "poleKey" or fishing) then
			SetOverrideBindingClick(keyOwner, true, b.key, BUTTON[which], "LeftButton")
		end
	end
	-- X interacts while your line is out, or whenever the game has picked
	-- something to interact with (an NPC, a mailbox, a chest...): it only
	-- casts when there's nothing to interact with.
	-- While LT or RT is held, leave X alone so trigger combos on X (LT + RT + X...)
	-- reach the gamepad bar.
	local cast = CDB.buttons.castKey
	if cast and fishing and not triggersHeld and (reeling or softTarget) then
		SetOverrideBinding(keyOwner, true, cast.key, "INTERACTTARGET")
	end
end

-- The fishing button is always X on the normal layer (when turned on).
local warnedX
local function AutoCast()
	if InCombatLockdown() then return end
	local cur = CDB.buttons.castKey
	if not DB.fishOnX then
		if cur then
			RestoreSlot("castKey")
			CDB.buttons.castKey = nil
		end
		return
	end
	if HeldLayer() then return end  -- read X's normal-layer slot only
	local f = BarButtonFor(FISH_KEY)
	local slot = f and FrameAction(f)
	-- Bar not readable right now (hidden, or not rescanned yet): keep what we have.
	if not slot and cur then return end
	local want = slot and { slot = slot, key = FISH_KEY } or { key = FISH_KEY }
	if slot then
		for _, other in ipairs(KEYS) do
			local b = CDB.buttons[other]
			if other ~= "castKey" and b and b.slot == slot then
				if not warnedX then
					warnedX = true
					Print("X is your " .. LABEL[other] .. " button, so it can't fish. Clear it or pick another button.")
				end
				if cur then RestoreSlot("castKey"); CDB.buttons.castKey = nil end
				return
			end
		end
	end
	if cur and cur.slot == want.slot and cur.key == want.key then return end
	if cur then RestoreSlot("castKey") end
	CDB.buttons.castKey = want
end

-- The weapons the pole button puts back: whatever you hold while not
-- fishing. Read only once a swap has settled (from Refresh), and never
-- overwritten with an empty main hand: right after a loading screen the
-- game can report empty slots before your gear has loaded.
local snapshotRetries = 0
local function SnapshotWeapons()
	if PoleEquipped() then return end
	local mh = GetInventoryItemLink("player", MH)
	if not mh then
		-- A weapon is there but its details haven't loaded yet: look again shortly.
		if GetInventoryItemID("player", MH) and snapshotRetries < 5 then
			snapshotRetries = snapshotRetries + 1
			C_Timer.After(2, SnapshotWeapons)
		end
		return
	end
	snapshotRetries = 0
	CDB.mh = mh
	CDB.oh = GetInventoryItemLink("player", OH)
end

-- Everything that depends on fishing / combat / bags.
local refreshMs = 0
function DF.Refresh()
	local t0 = debugprofilestop()
	SnapshotWeapons()
	AutoCast()
	UpdateSecureState()
	DF.SyncSlots()
	DF.ApplyKeys()
	refreshMs = debugprofilestop() - t0
	if refreshMs >= 1 and DF.LogTime then DF.LogTime("refresh", refreshMs) end
end

-- A pole swap fires a burst of gear and bag events: refresh once after it.
local refreshQueued = false
function DF.QueueRefresh()
	if refreshQueued then return end
	refreshQueued = true
	C_Timer.After(0.2, function()
		refreshQueued = false
		DF.Refresh()
	end)
end

---------------------------------------------------------------------------
-- Picking a button. The settings window stays open: while picking,
-- controller presses come here (not to the menu). A d-pad or face button,
-- with the triggers you hold, names a slot on Forever's gamepad bar, worked
-- out the way the bar itself does (Blizzard_GamepadActionBars:
-- ActionBindingUtil). Anything else: a plain binding.
---------------------------------------------------------------------------
local picking    -- which button is being picked
local pickStart  -- when picking started (presses right after are ignored)

-- Position of each button within a bar (Forever's page unit slot IDs):
-- d-pad left, up, right, down, then face left, up, right, down.
local BAR_POSITION = {
	PADDLEFT = 1, PADDUP = 2, PADDRIGHT = 3, PADDDOWN = 4,
	PAD3 = 5, PAD4 = 6, PAD2 = 7, PAD1 = 8,
}
-- No trigger: top bar; LT: left bar; RT: right bar; both: bottom bar.
local LAYER_OFFSET = { [""] = 0, LT = 8, RT = 16, ["LT+RT"] = 24 }

-- The action slot a button + layer uses on the bar's current page, or nil
-- and the reason.
local function BarSlotFor(key, layer)
	local pos = BAR_POSITION[key]
	if not pos then return nil end
	local id = LAYER_OFFSET[layer or ""] + pos
	if id >= 5 and id <= 8 then
		return nil, "WoW Forever keeps " .. GetBindingText(key) .. " for itself without a trigger. Hold LT and/or RT with it, or use the d-pad."
	end
	local page = 1
	local main = _G.GamepadMainActionBarFrame
	local tracker = main and main.PageUnit and main.PageUnit.PageTracker
	if tracker and type(tracker.currentPage) == "number" then page = tracker.currentPage end
	if page < 1 or page > 3 then
		return nil, "Switch your gamepad bar back to a normal page (1-3) first."
	end
	local ok, first = pcall(C_GamepadUI.GetFirstGamepadActionStorageSlotIndex)
	if not ok or type(first) ~= "number" then return nil, "Couldn't read the gamepad bar." end
	-- 28 storage slots per page: 32 positions minus the 4 reserved ones.
	return first + 28 * (page - 1) + (id - 1) - (id >= 5 and 4 or 0)
end
DF.BarSlotFor = BarSlotFor

local function Taken(which, test)
	for _, other in ipairs(KEYS) do
		local b = CDB.buttons[other]
		if other ~= which and b and test(b) then return other end
	end
end

-- After a pick (or cancel), the catcher keeps swallowing presses until the
-- button you pressed is released, or a moment passes: WoW Forever's menus
-- act on the release, so letting it through would click or close things.
local draining, drainKey, drainStart = false, nil, 0
local function FinishCatcher()
	draining, drainKey = false, nil
	DF.catcher:SetScript("OnKeyDown", nil)
	DF.catcher:SetScript("OnKeyUp", nil)
	DF.catcher:SetScript("OnGamePadButtonDown", nil)
	DF.catcher:SetScript("OnGamePadButtonUp", nil)
	DF.catcher:SetScript("OnUpdate", nil)
	DF.catcher:EnableKeyboard(false)
	if DF.catcher.EnableGamePadButton then DF.catcher:EnableGamePadButton(false) end
	if DF.catcher.SetPropagateKeyboardInput then DF.catcher:SetPropagateKeyboardInput(true) end
	DF.catcher:Hide()
	RefreshPanel()
end

-- heldKey: the key just pressed; swallow until it's released.
local function StopPick(heldKey)
	picking = nil
	if heldKey and DF.catcher:IsShown() then
		draining, drainKey, drainStart = true, heldKey, GetTime()
	else
		FinishCatcher()
	end
	RefreshPanel()
end
DF.StopPick = StopPick

-- Undo everything: slots back, macros deleted, settings restored, X off.
function DF.Reset()
	if InCombatLockdown() then Print("Can't reset in combat."); return end
	if DF.CloseLurePicker then DF.CloseLurePicker() end
	for _, which in ipairs(KEYS) do RestoreSlot(which) end
	wipe(CDB.buttons)
	DB.fishOnX = false
	for _, which in ipairs(KEYS) do
		local idx = GetMacroIndexByName(MACRO[which])
		if idx and idx > 0 then DeleteMacro(idx) end
	end
	LeaveFishingSettings()
	ClearOverrideBindings(keyOwner)
	DF.Refresh()
	RefreshPanel()
	Print("Reset: your bars are back the way they were, and X no longer fishes. Turn it back on in /gfish.")
end

StaticPopupDialogs["GAMEPADFISHING_RESET"] = {
	text = "Reset Gamepad Fishing?\n\nYour bar slots go back the way they were, its macros are deleted, and X stops fishing.",
	button1 = "Reset",
	button2 = "Cancel",
	OnAccept = function() DF.Reset() end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

function DF.ClearButton(which)
	if InCombatLockdown() then Print("Can't change buttons in combat."); return end
	RestoreSlot(which)
	CDB.buttons[which] = nil
	DF.Refresh()
	RefreshPanel()
end

local function AssignSlot(which, slot, base, layer)
	local other = Taken(which, function(b) return b.slot == slot end)
	if other then
		Print("That's already your " .. LABEL[other] .. " button.")
		RefreshPanel()
		return
	end
	RestoreSlot(which)
	CDB.buttons[which] = { slot = slot, key = base, layer = layer }
	DF.Refresh()
	Print(LABEL[which] .. ": " .. ButtonText(CDB.buttons[which]))
	RefreshPanel()
end

local function AssignKey(which, key)
	local other = Taken(which, function(b) return not b.slot and b.key == key end)
	if other then
		Print(GetBindingText(key) .. " is already your " .. LABEL[other] .. " button.")
		RefreshPanel()
		return
	end
	RestoreSlot(which)
	CDB.buttons[which] = { key = key }
	DF.Refresh()
	Print(LABEL[which] .. ": " .. ButtonText(CDB.buttons[which]))
	RefreshPanel()
end

-- While picking, every press comes here: keyboard keys and controller buttons.
local catcher = CreateFrame("Frame", nil, UIParent)
catcher:SetFrameStrata("FULLSCREEN_DIALOG")
catcher:SetToplevel(true)
catcher:Hide()
DF.catcher = catcher

local IGNORE = {
	LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
	LMETA = true, RMETA = true, UNKNOWN = true,
	PADLTRIGGER = true, PADRTRIGGER = true,
}

local lastCatchKey, lastCatchTime = nil, 0
local function Catch(self, key)
	if draining then
		if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
		return
	end
	if not picking or GetTime() - pickStart < 0.2 then return end
	-- A controller press can arrive both as a key and as a gamepad button.
	if key == lastCatchKey and GetTime() - lastCatchTime < 0.1 then return end
	lastCatchKey, lastCatchTime = key, GetTime()
	if IGNORE[key] then
		if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(true) end
		return
	end
	-- Everything else stays here, so the menu doesn't act on it.
	if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
	local which = picking
	if key == "ESCAPE" then StopPick(key); Print("Cancelled."); return end
	local layer = HeldLayer()
	if key == "PAD2" and not layer then StopPick(key); Print("Cancelled."); return end
	if BAR_POSITION[key] then
		local slot, why = BarSlotFor(key, layer)
		if not slot then Print(why); return end  -- keep picking
		StopPick(key)
		AssignSlot(which, slot, key, layer)
		return
	end
	StopPick(key)
	local combo = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
		.. (IsShiftKeyDown() and "SHIFT-" or "") .. key
	AssignKey(which, combo)
end

-- Releases: triggers pass through; everything else stays here. The
-- release of the key a pick ended on finishes picking.
local function CatchUp(self, key)
	if IGNORE[key] then
		if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(true) end
		return
	end
	if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
	if draining and key == drainKey then FinishCatcher() end
end

function DF.StartPick(which)
	if InCombatLockdown() then Print("Can't change buttons in combat."); return end
	picking = which
	pickStart = GetTime()
	Print("Press the button for " .. LABEL[which] .. " now (hold LT and/or RT for that layer); B cancels.")
	catcher:Show()
	draining, drainKey = false, nil
	catcher:SetScript("OnKeyDown", Catch)
	catcher:SetScript("OnKeyUp", CatchUp)
	catcher:EnableKeyboard(true)
	if catcher.EnableGamePadButton then
		catcher:SetScript("OnGamePadButtonDown", Catch)
		catcher:SetScript("OnGamePadButtonUp", CatchUp)
		catcher:EnableGamePadButton(true)
	end
	catcher:SetScript("OnUpdate", function()
		if draining then
			if GetTime() - drainStart > 1 then FinishCatcher() end
		elseif picking and GetTime() - pickStart > 15 then
			Print("No button pressed; picking cancelled.")
			StopPick()
		end
	end)
	RefreshPanel()
end

function DF.IsPicking(which)
	return picking == which
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local function OnEquipmentChanged()
	if PoleEquipped() then
		EnterFishingSettings()
	else
		LeaveFishingSettings()
		CloseLurePicker()
		reeling = false
		if pendingOH then
			local oh = pendingOH
			pendingOH = nil
			C_Timer.After(0.2, function() EquipItemByName(oh, OH) end)
		end
	end
	-- Your weapons are saved once the swap has settled (see SnapshotWeapons).
	DF.ApplyKeys()  -- fishing keys on/off right away
	DF.QueueRefresh()
end

local function IsFishingChannel()
	local name = UnitChannelInfo("player")
	return notSecret(name) and name == FISHING
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_LOGOUT")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("CVAR_UPDATE")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
-- Follow the game's interact target. Older clients without the event get a light check instead.
local function SoftTargetChanged()
	local now = HasSoftInteract()
	if now ~= softTarget then
		softTarget = now
		DF.ApplyKeys()
	end
end
if not pcall(ev.RegisterEvent, ev, "PLAYER_SOFT_INTERACT_CHANGED") then
	C_Timer.NewTicker(0.25, function()
		if CDB and PoleEquipped() then SoftTargetChanged() end
	end)
end
DF.SoftTargetChanged = SoftTargetChanged

-- Watch LT/RT while fishing (a few times a second is enough to beat a button press).
local triggerWatch = CreateFrame("Frame")
local sinceCheck = 0
triggerWatch:SetScript("OnUpdate", function(_, elapsed)
	sinceCheck = sinceCheck + elapsed
	if sinceCheck < 0.03 then return end
	sinceCheck = 0
	if not CDB or inCombat or not CDB.buttons.castKey or not PoleEquipped() then
		if triggersHeld then triggersHeld = false end
		return
	end
	local held = HeldLayer() ~= nil
	if held ~= triggersHeld then
		triggersHeld = held
		DF.ApplyKeys()
	end
end)
ev:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")

local OnEvent
-- How long Gamepad Fishing spends on each event (shown in /gfish debug).
local eventLog = {}
function DF.LogTime(what, ms)
	if ms < 1 then return end
	table.insert(eventLog, 1, string.format("%s %.0fms", what, ms))
	eventLog[13] = nil
end
ev:SetScript("OnEvent", function(self, event, ...)
	local t0 = debugprofilestop()
	OnEvent(self, event, ...)
	local ms = debugprofilestop() - t0
	if ms >= 1 then
		table.insert(eventLog, 1, string.format("%s %.0fms", event, ms))
		eventLog[13] = nil
	end
end)

OnEvent = function(_, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON then return end
		GamepadFishingDB = GamepadFishingDB or {}
		GamepadFishingCharDB = GamepadFishingCharDB or {}
		DB, CDB = GamepadFishingDB, GamepadFishingCharDB
		for k, v in pairs(DEFAULTS) do if DB[k] == nil then DB[k] = v end end
		for k, v in pairs(CHAR_DEFAULTS) do
			if CDB[k] == nil then CDB[k] = (type(v) == "table") and {} or v end
		end
		DB.autoLoot = nil  -- removed in 1.0.4: looting follows the game's own setting
		-- Settings from earlier test builds.
		DB.poleKey, DB.castKey, DB.lureKey, DB.barIcons = nil, nil, nil, nil
		ev:UnregisterEvent("ADDON_LOADED")

	elseif not DB then
		return

	elseif event == "PLAYER_ENTERING_WORLD" then
		inCombat = InCombatLockdown()
		reeling = IsFishingChannel()
		softTarget = HasSoftInteract()
		-- Settings left over from a crash or a /reload while fishing.
		if PoleEquipped() then EnterFishingSettings() else LeaveFishingSettings() end
		DF.UpdateLure()
		DF.Refresh()
		-- The gamepad bar finishes setting up a moment after login.
		C_Timer.After(2, DF.Refresh)

	elseif event == "PLAYER_LOGOUT" then
		-- Leave the bars clean in case the addon is turned off.
		for _, which in ipairs(KEYS) do RestoreSlot(which) end

	elseif event == "PLAYER_EQUIPMENT_CHANGED" then
		if arg1 == MH or arg1 == OH then OnEquipmentChanged() end

	elseif event == "PLAYER_REGEN_DISABLED" then
		-- Fires just before combat locks bindings: hand everything back now.
		inCombat = true
		CloseLurePicker()
		DF.ApplyKeys()
		if DB.combatSwap and PoleEquipped() and (CDB.mh or CDB.oh) then
			DF.TogglePole()
		end

	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat = false
		DF.UpdateLure()
		DF.Refresh()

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

	elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
		SoftTargetChanged()

	elseif event == "BAG_UPDATE_DELAYED" then
		DF.UpdateLure()
		DF.QueueRefresh()  -- the pole or lure may have moved in or out of your bags

	elseif event == "CVAR_UPDATE" then
		-- Only "cast on key down" changes our macros (our own volume and
		-- loot changes fire this too, so don't refresh for every CVar).
		if arg1 and tostring(arg1):lower():find("actionbuttonusekeydown") then DF.QueueRefresh() end
	end
end

---------------------------------------------------------------------------
-- /gfish debug: everything useful for a bug report, in a box you can copy.
---------------------------------------------------------------------------
local debugFrame
local function ShowDebug()
	local lines = {}
	local function Add(fn)
		local ok, text = pcall(fn)
		lines[#lines + 1] = ok and tostring(text) or ("(error: " .. tostring(text) .. ")")
	end
	Add(function()
		local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
		local version, build, _, iface = GetBuildInfo()
		return "Gamepad Fishing " .. tostring(meta and meta(ADDON, "Version")) .. "   Client: " .. tostring(version)
			.. " (" .. tostring(build) .. "), interface " .. tostring(iface) .. "   Fishing spell: " .. tostring(FISHING)
	end)
	Add(function()
		return string.format("Timing: last refresh %.1f ms, bar scans %d (last %.1f ms)", refreshMs, scanCount, scanMs)
	end)
	Add(function() return "Slow moments (newest first): " .. (#eventLog > 0 and table.concat(eventLog, ", ") or "none") end)
	for _, which in ipairs(KEYS) do
		Add(function()
			local b = CDB.buttons[which]
			local line = LABEL[which] .. ": " .. ButtonText(b)
			if b and b.slot then
				local f = b.key and BarButtonFor(b.key)
				line = line .. " | slot " .. b.slot .. " (holds ours: " .. tostring(HoldsOurs(b.slot, which)) .. ")"
					.. " | bar button " .. (f and (f:GetName() or "?") or "n/a")
					.. " | before: " .. tostring(b.orig and b.orig.kind) .. " " .. tostring(b.orig and (b.orig.name or b.orig.id))
			elseif b then
				line = line .. " | plain binding " .. tostring(b.key)
			end
			return line
		end)
	end
	Add(function()
		return "Pole equipped: " .. tostring(PoleEquipped()) .. "   Reeling: " .. tostring(reeling)
			.. "   Something to interact with: " .. tostring(HasSoftInteract())
			.. "   Triggers held (X let go): " .. tostring(triggersHeld)
			.. "   In combat: " .. tostring(inCombat) .. "   Secure 'fishing': " .. tostring(castBtn:GetAttribute("fishing"))
	end)
	for _, which in ipairs({ "poleKey", "castKey", "lureKey" }) do
		Add(function()
			local idx = GetMacroIndexByName(MACRO[which])
			local body = idx and idx > 0 and select(3, GetMacroInfo(idx))
			return MACRO[which] .. " macro: " .. (body and (body:gsub("\n", " | ")) or "none")
		end)
	end
	Add(function()
		return "Main hand: " .. tostring((GetInventoryItemLink("player", MH))) .. "   Off hand: " .. tostring((GetInventoryItemLink("player", OH)))
	end)
	Add(function() return "Saved weapons: " .. tostring(CDB.mh) .. " / " .. tostring(CDB.oh) end)
	Add(function()
		return "Pole in bags: " .. tostring((FindPole())) .. "   Free bag slots: " .. tostring(FreeBagSlots())
			.. "   Lures: " .. tostring(#lureList) .. " kinds, best " .. tostring(currentLure)
	end)
	Add(function()
		return "Louder splash: " .. tostring(DB.loudSplash)
			.. "   Weapons back in combat: " .. tostring(DB.combatSwap) .. "   Choose lure: " .. tostring(DB.lureChoose)
	end)
	Add(function()
		return "SoftTargetInteract: " .. tostring(GetCVar("SoftTargetInteract"))
			.. "   autoLootDefault: " .. tostring(GetCVar("autoLootDefault"))
			.. "   ActionButtonUseKeyDown: " .. tostring(GetCVar("ActionButtonUseKeyDown"))
	end)
	Add(function()
		return "Volumes: sfx " .. tostring(GetCVar("Sound_SFXVolume")) .. "  music " .. tostring(GetCVar("Sound_MusicVolume"))
			.. "  ambience " .. tostring(GetCVar("Sound_AmbienceVolume")) .. "   Settings to restore: "
			.. ((CDB.saved and next(CDB.saved)) and "yes" or "none")
	end)
	Add(function() return "Triggers held now: " .. tostring(HeldLayer()) end)
	Add(function()
		ScanBar(true)
		local out = {}
		for base in pairs(SIDE) do
			local f = barCache[base]
			out[#out + 1] = base .. "=" .. tostring(f and FrameAction(f))
		end
		table.sort(out)
		return "Bar slots now: " .. table.concat(out, " ") .. "   (bar buttons found: " .. #barAll .. ")"
	end)

	if not debugFrame then
		local f = CreateFrame("Frame", "GamepadFishingDebug", UIParent, "BackdropTemplate")
		f:SetSize(640, 300)
		f:SetPoint("CENTER")
		f:SetFrameStrata("DIALOG")
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
		f:EnableMouse(true)
		local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
		sf:SetPoint("TOPLEFT", 16, -16)
		sf:SetPoint("BOTTOMRIGHT", -34, 44)
		local eb = CreateFrame("EditBox", nil, sf)
		eb:SetMultiLine(true)
		eb:SetFontObject(ChatFontNormal)
		eb:SetWidth(580)
		eb:SetAutoFocus(true)
		eb:SetScript("OnEscapePressed", function() f:Hide() end)
		sf:SetScrollChild(eb)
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
	sub:SetText("A button for your pole and one for lures; X casts and reels in. Buttons can't be changed in combat.")

	local y = -70

	local function Picker(which, label, tip)
		local l = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		l:SetPoint("TOPLEFT", 20, y - 6)
		l:SetText(label)
		local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
		b:SetSize(240, 24)
		b:SetPoint("TOPLEFT", 140, y - 2)
		local clear = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
		clear:SetSize(70, 24)
		clear:SetPoint("LEFT", b, "RIGHT", 6, 0)
		clear:SetText("Clear")
		b:SetScript("OnClick", function() DF.StartPick(which) end)
		clear:SetScript("OnClick", function() DF.ClearButton(which) end)
		refreshers[#refreshers + 1] = function()
			if DF.IsPicking(which) then
				b:SetText("|cffffd100Press a button...|r")
			else
				b:SetText(ButtonText(CDB.buttons[which]))
			end
		end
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

	Picker("poleKey", "Pole button:",
		"Equips your fishing pole. Press again to put your weapons back.")
	Picker("lureKey", "Lure button:",
		"Puts the best lure in your bags on your pole. Only while your pole is equipped.")

	Check("Choose the lure from a list",
		"When you carry more than one kind of lure, the lure button opens a list. Otherwise it uses the strongest.",
		"lureChoose", function() DF.SyncSlots() end)
	Check("Cast and reel in with X",
		"While your pole is equipped and you're out of combat, X casts and then reels in. Otherwise X works as usual.",
		"fishOnX", function() DF.Refresh() end)
	local sliders = {}
	Check("Louder bobber splash",
		"Changes your volumes while your pole is equipped, so you hear the bite. Your volumes come back after.",
		"loudSplash", function()
			DF.RefreshFishingSettings()
			for _, sl in ipairs(sliders) do sl:SetEnabled(DB.loudSplash) end
		end)

	local function Slider(label, key)
		local sl = CreateFrame("Slider", nil, panel, "BackdropTemplate")
		sl:SetOrientation("HORIZONTAL")
		sl:SetSize(200, 16)
		sl:SetPoint("TOPLEFT", 200, y - 4)
		sl:SetMinMaxValues(0, 100)
		sl:SetValueStep(5)
		sl:SetObeyStepOnDrag(true)
		sl:SetHitRectInsets(0, 0, -8, -8)
		sl:SetBackdrop({ bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
			edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
			tile = true, tileSize = 8, edgeSize = 8, insets = { left = 3, right = 3, top = 6, bottom = 6 } })
		sl:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
		local l = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		l:SetPoint("TOPLEFT", 48, y - 6)
		l:SetText(label)
		local v = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		v:SetPoint("LEFT", sl, "RIGHT", 10, 0)
		local function Show(val) v:SetText(string.format("%d%%", val)) end
		sl:SetScript("OnValueChanged", function(self, val)
			val = math.floor(val + 0.5)
			Show(val)
			if not self.loading then
				DB[key] = val / 100
				DF.RefreshFishingSettings()
			end
		end)
		function sl:SetEnabled(on)
			if on then self:Enable() else self:Disable() end
			self:SetAlpha(on and 1 or 0.4)
			l:SetAlpha(on and 1 or 0.4)
			v:SetAlpha(on and 1 or 0.4)
		end
		refreshers[#refreshers + 1] = function()
			local val = math.floor((DB[key] or 0) * 100 + 0.5)
			sl.loading = true
			sl:SetValue(val)
			sl.loading = false
			Show(val)
			sl:SetEnabled(DB.loudSplash)
		end
		sliders[#sliders + 1] = sl
		y = y - 26
	end
	Slider("Sound effects while fishing", "sfxLevel")
	Slider("Music while fishing", "musicLevel")
	Slider("Ambience while fishing", "ambienceLevel")
	y = y - 8
	Check("Put my weapons back when combat starts",
		"If something attacks you while you're fishing, your weapons go back on automatically.",
		"combatSwap")

	local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	reset:SetSize(200, 24)
	reset:SetPoint("TOPLEFT", 16, y - 8)
	reset:SetText("Reset Gamepad Fishing...")
	reset:SetScript("OnClick", function() StaticPopup_Show("GAMEPADFISHING_RESET") end)
	local resetTip = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	resetTip:SetPoint("LEFT", reset, "RIGHT", 10, 0)
	resetTip:SetText("Puts your bar slots back and turns fishing on X off.")
	y = y - 36

	local help = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	help:SetPoint("TOPLEFT", 16, y - 16)
	help:SetWidth(580)
	help:SetJustifyH("LEFT")
	help:SetText("D-pad and face buttons go into that slot of your gamepad bar (hold LT or RT while you press "
		.. "to use that layer). X and the lure slot do what they did before whenever you aren't fishing. "
		.. "Pick an empty slot for the pole button: whatever is there gets replaced until you clear it.\n\n"
		.. "Slash commands: /gfish (this page), /gfish pole, /gfish lure, /gfish reset, /gfish debug")

	local warn = panel:CreateFontString(nil, "ARTWORK", "GameFontRedSmall")
	warn:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -10)
	warn:SetWidth(580)
	warn:SetJustifyH("LEFT")
	refreshers[#refreshers + 1] = function()
		warn:SetText(GetCVar("SoftTargetInteract") == nil
			and "This client has no soft-target interact, so reeling in with a button won't work." or "")
	end

	panel:SetScript("OnShow", RefreshPanel)

	category = Settings.RegisterCanvasLayoutCategory(panel, "Gamepad Fishing")
	Settings.RegisterAddOnCategory(category)
end

local function OpenSettings()
	if category then Settings.OpenToCategory(category:GetID()) end
end
DF.OpenSettings = OpenSettings

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_GAMEPADFISHING1 = "/gamepadfishing"
SLASH_GAMEPADFISHING2 = "/gfish"
SlashCmdList.GAMEPADFISHING = function(msg)
	local cmd = (msg or ""):lower():match("^%s*(%S*)")
	if cmd == "pole" or cmd == "lure" then
		local which = cmd .. "Key"
		if InCombatLockdown() then Print("Can't change buttons in combat."); return end
		DF.StartPick(which)
	elseif cmd == "reset" then
		StaticPopup_Show("GAMEPADFISHING_RESET")
	elseif cmd == "debug" then
		local ok, err = pcall(ShowDebug)
		if not ok then Print("Debug failed: " .. tostring(err)) end
	else
		OpenSettings()
	end
end

-- Minimap addon menu entry (see the .toc): opens the settings page.
function GamepadFishing_OnAddonCompartmentClick()
	OpenSettings()
end

function GamepadFishing_OnAddonCompartmentEnter(_, menuButton)
	GameTooltip:SetOwner(menuButton, "ANCHOR_LEFT")
	GameTooltip:SetText("Gamepad Fishing")
	if CDB then
		GameTooltip:AddLine(PoleEquipped() and "|cff33ff33Fishing|r" or "|cff999999Not fishing|r", 1, 1, 1)
		for _, which in ipairs(KEYS) do
			local b = CDB.buttons[which]
			if b then GameTooltip:AddDoubleLine(LABEL[which], ButtonText(b), 0.8, 0.8, 0.8, 1, 1, 1) end
		end
	end
	GameTooltip:AddLine("Click to open settings.", 0.8, 0.8, 0.8)
	GameTooltip:Show()
end

function GamepadFishing_OnAddonCompartmentLeave()
	GameTooltip:Hide()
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
