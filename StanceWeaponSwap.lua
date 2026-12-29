-- Stance Weapon Swap
-- Saves a main hand / off hand pair per stance and equips it when you change stance.
--
-- Usage:
--   1. Go into a stance and equip the weapons you want for it.
--   2. Type /sws save
--   3. Repeat for your other stances.
--
-- How it works in combat:
--   The game only allows weapon swaps in combat from a key press (like a macro's
--   /equip). So for each stance the addon makes a hidden secure button that does
--   "/cast <stance>" + "/equipslot" for the saved weapons, and points the keys you
--   already use for your stances at those buttons. You can also give a stance
--   its own key in the settings window.

local ADDON, ns = ...
local MAIN_HAND, OFF_HAND = 16, 17
ns.MAIN_HAND, ns.OFF_HAND = MAIN_HAND, OFF_HAND
local NUM_BUTTONS = 3
local BUTTON_PREFIX = "StanceWeaponSwapButton"

-- Container API moved to C_Container in newer clients; support both.
local C = C_Container
local GetNumSlots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
local GetBagItemLink = (C and C.GetContainerItemLink) or GetContainerItemLink
local PickupBagItem = (C and C.PickupContainerItem) or PickupContainerItem

local function IsBagItemLocked(bag, slot)
    if C and C.GetContainerItemInfo then
        local info = C.GetContainerItemInfo(bag, slot)
        return info and info.isLocked
    end
    local _, _, locked = GetContainerItemInfo(bag, slot)
    return locked
end

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffc79c6eStanceWeaponSwap:|r " .. msg)
end

local function ItemID(link)
    return link and tonumber(link:match("item:(%d+)"))
end

-- Exact link match first (same enchant), otherwise same item ID.
local function Matches(link, wanted)
    if not link or not wanted then return false end
    return link == wanted or ItemID(link) == ItemID(wanted)
end

local function SpellName(spellID)
    if not spellID then return nil end
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellID) end
    if GetSpellInfo then return (GetSpellInfo(spellID)) end
end

local function StanceSpellID(form)
    local _, _, _, spellID = GetShapeshiftFormInfo(form)
    return spellID
end

local function StanceName(form)
    if form == 0 then return "No stance" end
    return SpellName(StanceSpellID(form)) or ("Stance " .. form)
end

local function DB()
    StanceWeaponSwapDB = StanceWeaponSwapDB or {}
    StanceWeaponSwapDB.sets = StanceWeaponSwapDB.sets or {}
    if StanceWeaponSwapDB.enabled == nil then StanceWeaponSwapDB.enabled = true end
    return StanceWeaponSwapDB
end

---------------------------------------------------------------------------
-- Secure stance buttons (these do the in-combat swapping)
---------------------------------------------------------------------------

local buttons = {}
for i = 1, NUM_BUTTONS do
    local b = CreateFrame("Button", BUTTON_PREFIX .. i, UIParent, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "macro")
    b:Hide()
    buttons[i] = b
end

-- Extra keys are set in our own window. Listing them in the game's Keybindings
-- page (Bindings.xml and BINDING_NAME_ globals) taints that page, and its
-- push-to-talk row then fails with ADDON_ACTION_FORBIDDEN.
local function Command(form) return "CLICK " .. BUTTON_PREFIX .. form .. ":LeftButton" end

function ns.GetKey(form) return (GetBindingKey(Command(form))) end

local function MacroText(form)
    local name = SpellName(StanceSpellID(form))
    if not name then return nil end
    local lines = { "/cast " .. name }
    local set = DB().enabled and DB().sets[form]
    if set then
        -- Main hand first so two-hander <-> one-hander + shield works out.
        for _, slot in ipairs({ MAIN_HAND, OFF_HAND }) do
            local id = ItemID(set[slot])
            if id then
                lines[#lines + 1] = "/equipslot " .. slot .. " item:" .. id
            end
        end
    end
    return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- Point the player's existing stance keys at the secure buttons
---------------------------------------------------------------------------

local bindingOwner = CreateFrame("Frame")

-- Action bar binding command -> first action slot of that bar.
local BAR_COMMANDS = {
    MULTIACTIONBAR1BUTTON = 60,  -- bottom left: slots 61-72
    MULTIACTIONBAR2BUTTON = 48,  -- bottom right: slots 49-60
    MULTIACTIONBAR3BUTTON = 24,  -- right: slots 25-36
    MULTIACTIONBAR4BUTTON = 36,  -- left: slots 37-48
    MULTIACTIONBAR5BUTTON = 144,
    MULTIACTIONBAR6BUTTON = 156,
    MULTIACTIONBAR7BUTTON = 168,
}

-- Stance spell ID -> form index.
local function StanceSpells()
    local map = {}
    for form = 1, math.min(GetNumShapeshiftForms() or 0, NUM_BUTTONS) do
        local id = StanceSpellID(form)
        if id then map[id] = form end
    end
    return map
end

local function FormInSlot(slot, spells)
    local kind, id = GetActionInfo(slot)
    if kind == "spell" then return spells[id] end
end

-- The main bar changes page with your stance (slots 73-84, 85-96, 97-108).
-- Only take over a main bar key if every page that has something in that
-- position has a stance there, so we never steal a key that's an ability
-- on another page.
local function FormForMainBarIndex(i, spells)
    local found
    for _, slot in ipairs({ i, 72 + i, 84 + i, 96 + i }) do
        if HasAction(slot) then
            local form = FormInSlot(slot, spells)
            if not form then return nil end
            found = found or form
        end
    end
    return found
end

local function FormForCommand(command, spells)
    local n = tonumber(command:match("^SHAPESHIFTBUTTON(%d+)$"))
    if n then return (n <= NUM_BUTTONS) and n or nil end

    n = tonumber(command:match("^ACTIONBUTTON(%d+)$"))
    if n then return FormForMainBarIndex(n, spells) end

    for prefix, offset in pairs(BAR_COMMANDS) do
        n = tonumber(command:match("^" .. prefix .. "(%d+)$"))
        if n then return FormInSlot(offset + n, spells) end
    end

    -- Bars from UI addons usually bind "CLICK <button>:<mouse button>".
    local frameName = command:match("^CLICK ([^:]+)")
    local frame = frameName and _G[frameName]
    if frame and frameName:sub(1, #BUTTON_PREFIX) ~= BUTTON_PREFIX then
        local slot = frame.action or (frame.GetAttribute and tonumber(frame:GetAttribute("action")))
        if type(slot) == "number" then
            if slot >= 1 and slot <= 12 then return FormForMainBarIndex(slot, spells) end
            return FormInSlot(slot, spells)
        end
    end
end

local taken = {}  -- key -> form, for /sws keys
ns.taken = taken

local function UpdateKeys()
    ClearOverrideBindings(bindingOwner)
    wipe(taken)
    if not DB().enabled then return end
    local spells = StanceSpells()
    for i = 1, GetNumBindings() do
        local command, _, key1, key2 = GetBinding(i)
        local form = command and FormForCommand(command, spells)
        if form then
            for _, key in ipairs({ key1, key2 }) do
                if key then
                    SetOverrideBindingClick(bindingOwner, false, key, BUTTON_PREFIX .. form, "LeftButton")
                    taken[key] = form
                end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Refresh everything (only allowed out of combat)
---------------------------------------------------------------------------

local pendingRefresh = false

local function Refresh()
    if InCombatLockdown() then
        pendingRefresh = true
        return
    end
    pendingRefresh = false
    for form = 1, NUM_BUTTONS do
        buttons[form]:SetAttribute("macrotext", MacroText(form))
    end
    UpdateKeys()
    if ns.OnChanged then ns.OnChanged() end
end
ns.Refresh = Refresh

---------------------------------------------------------------------------
-- Out-of-combat swapping when you change stance some other way
-- (e.g. clicking the stance bar)
---------------------------------------------------------------------------

local function FindInBags(wanted)
    local fallback
    for bag = 0, 4 do
        for slot = 1, (GetNumSlots(bag) or 0) do
            local link = GetBagItemLink(bag, slot)
            if link == wanted then
                return bag, slot
            elseif not fallback and Matches(link, wanted) then
                fallback = { bag, slot }
            end
        end
    end
    if fallback then return fallback[1], fallback[2] end
end

local function EquipSlotNow(set, slot)
    local wanted = set[slot]
    if not wanted or Matches(GetInventoryItemLink("player", slot), wanted) then return true end
    if IsInventoryItemLocked(slot) then return false end

    local bag, bagSlot = FindInBags(wanted)
    if bag then
        if IsBagItemLocked(bag, bagSlot) then return false end
        PickupBagItem(bag, bagSlot)
        PickupInventoryItem(slot)
        if CursorHasItem() then ClearCursor() end
        return true
    end

    local other = (slot == MAIN_HAND) and OFF_HAND or MAIN_HAND
    if Matches(GetInventoryItemLink("player", other), wanted)
        and not Matches(GetInventoryItemLink("player", other), set[other]) then
        if IsInventoryItemLocked(other) then return false end
        PickupInventoryItem(other)
        PickupInventoryItem(slot)
        if CursorHasItem() then ClearCursor() end
        return true
    end

    Print("can't find " .. wanted .. ".")
    return true
end

local function SwapOutOfCombat(form, tries)
    if InCombatLockdown() or CursorHasItem() or UnitIsDeadOrGhost("player") then return end
    if GetShapeshiftForm() ~= form then return end
    local set = DB().sets[form]
    if not set then return end
    for _, slot in ipairs({ MAIN_HAND, OFF_HAND }) do
        if not EquipSlotNow(set, slot) then
            if tries < 20 then
                C_Timer.After(0.1, function() SwapOutOfCombat(form, tries + 1) end)
            end
            return
        end
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local lastForm
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
frame:RegisterEvent("UPDATE_SHAPESHIFT_FORMS")
frame:RegisterEvent("UPDATE_BINDINGS")
frame:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        DB()
        if ns.OnLogin then ns.OnLogin() end
        lastForm = GetShapeshiftForm()
        Refresh()
    elseif event == "UPDATE_SHAPESHIFT_FORM" then
        local form = GetShapeshiftForm()
        if form ~= lastForm then
            lastForm = form
            if ns.OnChanged then ns.OnChanged() end
            if DB().enabled and form > 0 then
                -- Let a secure button's /equipslot go first; this only fixes up
                -- out-of-combat stance changes that didn't use one.
                C_Timer.After(0.2, function() SwapOutOfCombat(form, 0) end)
            end
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingRefresh then Refresh() elseif ns.OnChanged then ns.OnChanged() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if ns.OnChanged then ns.OnChanged() end
    else
        -- Bindings or action bars changed, or stances were learned.
        Refresh()
    end
end)

---------------------------------------------------------------------------
-- Settings API (used by the window and the slash commands)
---------------------------------------------------------------------------

ns.DB, ns.Print, ns.ItemID, ns.StanceName = DB, Print, ItemID, StanceName
ns.NUM_BUTTONS = NUM_BUTTONS

local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local function EquipLoc(link)
    if not link then return nil end
    local _, _, _, loc = GetInstant(ItemID(link) or link)
    return loc
end

local MAIN_HAND_OK = { INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true }
local OFF_HAND_OK = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }

function ns.IsTwoHander(link)
    return EquipLoc(link) == "INVTYPE_2HWEAPON"
end

function ns.NumStances()
    return math.min(GetNumShapeshiftForms() or 0, NUM_BUTTONS)
end

local function CanEdit()
    if InCombatLockdown() then
        Print("can't change settings in combat.")
        return false
    end
    return true
end

local function Describe(form)
    local set = DB().sets[form]
    if not set then return StanceName(form) .. ": nothing saved" end
    return StanceName(form) .. ": " .. (set[MAIN_HAND] or "-") .. "  " .. (set[OFF_HAND] or "-")
end

-- Put one weapon in one hand of a stance. link = nil empties that hand.
function ns.SetSlot(form, slot, link)
    if not CanEdit() then return end
    if link then
        local loc = EquipLoc(link)
        local ok = (slot == MAIN_HAND) and MAIN_HAND_OK or OFF_HAND_OK
        if not ok[loc] then
            Print(link .. " can't go in the " .. (slot == MAIN_HAND and "main hand." or "off hand."))
            return
        end
    end
    local sets = DB().sets
    local set = sets[form] or {}
    set[slot] = link
    -- A two-hander uses both hands.
    if slot == MAIN_HAND and ns.IsTwoHander(link) then set[OFF_HAND] = nil end
    if slot == OFF_HAND and link and ns.IsTwoHander(set[MAIN_HAND]) then set[MAIN_HAND] = nil end
    sets[form] = (set[MAIN_HAND] or set[OFF_HAND]) and set or nil
    Refresh()
end

function ns.SaveEquipped(form)
    if not CanEdit() then return end
    DB().sets[form] = {
        [MAIN_HAND] = GetInventoryItemLink("player", MAIN_HAND),
        [OFF_HAND] = GetInventoryItemLink("player", OFF_HAND),
    }
    Print("saved " .. Describe(form))
    Refresh()
end

function ns.ClearSet(form)
    if not CanEdit() then return end
    DB().sets[form] = nil
    Print("cleared " .. StanceName(form) .. ".")
    Refresh()
end

-- key = nil removes the stance's extra key.
function ns.SetKey(form, key)
    if not CanEdit() then return end
    local command = Command(form)
    local old = key and GetBindingAction(key) or ""
    for _, k in ipairs({ GetBindingKey(command) }) do SetBinding(k) end
    if key then
        if not SetBindingClick(key, BUTTON_PREFIX .. form, "LeftButton") then
            Print("couldn't use " .. key .. ".")
        elseif old ~= "" and old ~= command then
            Print(key .. " was used for " .. (_G["BINDING_NAME_" .. old] or old) .. ". It now does "
                .. StanceName(form) .. " + weapons.")
        end
    end
    SaveBindings(GetCurrentBindingSet())
    Refresh()
end

function ns.SetEnabled(enabled)
    if not CanEdit() then return end
    DB().enabled = enabled
    Print(enabled and "enabled." or "disabled.")
    Refresh()
end

---------------------------------------------------------------------------
-- Slash commands (the window covers all of these)
---------------------------------------------------------------------------

SLASH_STANCEWEAPONSWAP1 = "/sws"
SLASH_STANCEWEAPONSWAP2 = "/stanceweaponswap"
SlashCmdList.STANCEWEAPONSWAP = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    local form = GetShapeshiftForm()

    if cmd == "" then
        if ns.ToggleWindow then ns.ToggleWindow() end
    elseif cmd == "save" or cmd == "clear" then
        if form == 0 then
            Print("get into a stance first.")
        elseif cmd == "save" then
            ns.SaveEquipped(form)
        else
            ns.ClearSet(form)
        end
    elseif cmd == "list" then
        for f = 1, ns.NumStances() do Print(Describe(f)) end
    elseif cmd == "keys" then
        local any = false
        for key, f in pairs(taken) do
            any = true
            Print(key .. " -> " .. StanceName(f) .. " + weapons")
        end
        for f = 1, ns.NumStances() do
            local key = ns.GetKey(f)
            if key then
                any = true
                Print(key .. " -> " .. StanceName(f) .. " + weapons")
            end
        end
        if not any then
            Print("didn't find any keys for your stances. Set them in the settings window, /sws.")
        end
    elseif cmd == "on" or cmd == "off" then
        ns.SetEnabled(cmd == "on")
    elseif cmd == "toggle" then
        ns.SetEnabled(not DB().enabled)
    elseif cmd == "minimap" then
        if ns.SetMinimapShown then ns.SetMinimapShown(DB().minimap.hide) end
    else
        Print("/sws - open the settings window")
        Print("/sws save | clear | list | keys | on | off | toggle | minimap")
    end
end
