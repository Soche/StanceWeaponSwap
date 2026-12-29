-- Stance Weapon Swap: settings window, minimap button and addon compartment entry.

local ADDON, ns = ...
local MAIN_HAND, OFF_HAND = ns.MAIN_HAND, ns.OFF_HAND
local ICON = "Interface\\AddOns\\StanceWeaponSwap\\textures\\icon"
local EMPTY_SLOT = {
    [MAIN_HAND] = "Interface\\Paperdoll\\UI-PaperDoll-Slot-MainHand",
    [OFF_HAND] = "Interface\\Paperdoll\\UI-PaperDoll-Slot-SecondaryHand",
}
local SLOT_NAME = { [MAIN_HAND] = "Main hand", [OFF_HAND] = "Off hand" }

local GetIconByID = (C_Item and C_Item.GetItemIconByID) or GetItemIcon

local window, rows, controls = nil, {}, {}

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

local function KeysFor(form)
    local keys = {}
    for key, f in pairs(ns.taken) do
        if f == form then keys[#keys + 1] = GetBindingText and GetBindingText(key) or key end
    end
    if ns.GetKey(form) then keys[#keys + 1] = GetBindingText(ns.GetKey(form)) end
    table.sort(keys)
    return #keys > 0 and ("Keys: " .. table.concat(keys, ", ")) or "|cff888888No key found|r"
end

local function CursorItemLink()
    local kind, _, link = GetCursorInfo()
    if kind == "item" then return link end
end

local function DropOnSlot(button)
    local link = CursorItemLink()
    if link then
        ClearCursor()
        ns.SetSlot(button.form, button.slot, link)
    end
end

local function CreateSlotButton(row, form, slot)
    local b = CreateFrame("Button", nil, row)
    b:SetSize(36, 36)
    b.form, b.slot = form, slot
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnReceiveDrag", DropOnSlot)
    b:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then
            ns.SetSlot(self.form, self.slot, nil)
        else
            DropOnSlot(self)
        end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.link then
            GameTooltip:SetHyperlink(self.link)
        else
            GameTooltip:SetText(SLOT_NAME[self.slot])
        end
        if self.coveredBy2H then
            GameTooltip:AddLine("Used by the two-hander in the main hand.", 0.6, 0.6, 0.6)
        end
        GameTooltip:AddLine("Drag a weapon here to set it.", 0, 1, 0)
        GameTooltip:AddLine("Right-click to clear.", 0, 1, 0)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

local listening  -- the key button waiting for a key press
local UpdateWindow

local function Listen(b)
    if listening then
        listening:EnableKeyboard(false)
        listening:EnableMouseWheel(false)
        listening:UnlockHighlight()
    end
    listening = b
    if b then
        b:EnableKeyboard(true)
        b:EnableMouseWheel(true)
        b:LockHighlight()
    end
    UpdateWindow()
end

local MODIFIER = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true, UNKNOWN = true }

local function KeyPressed(b, key)
    if listening ~= b or MODIFIER[key] then return end
    Listen(nil)
    if key == "ESCAPE" then return end
    if IsShiftKeyDown() then key = "SHIFT-" .. key end
    if IsControlKeyDown() then key = "CTRL-" .. key end
    if IsAltKeyDown() then key = "ALT-" .. key end
    ns.SetKey(b.form, key)
end

local function CreateKeyButton(row, form)
    local b = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    b:SetSize(110, 22)
    b.form = form
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function(self, mouse)
        local number = mouse == "MiddleButton" and "3" or mouse:match("^Button(%d+)$")
        if mouse == "RightButton" then
            Listen(nil)
            ns.SetKey(form, nil)
        elseif mouse == "LeftButton" then
            Listen(listening ~= self and self or nil)
        elseif number then
            KeyPressed(self, "BUTTON" .. number)
        end
    end)
    b:SetScript("OnKeyDown", KeyPressed)
    b:SetScript("OnMouseWheel", function(self, delta)
        KeyPressed(self, delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")
    end)
    b:EnableKeyboard(false)
    b:EnableMouseWheel(false)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Extra key for this stance")
        GameTooltip:AddLine("Only needed if your normal stance key isn't found. Click, then press a key. Escape cancels. Right-click to remove the key.", 0, 1, 0, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

local function CreateRow(parent, form)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(520, 50)

    row.current = row:CreateTexture(nil, "BACKGROUND")
    row.current:SetAllPoints()
    row.current:SetColorTexture(1, 0.82, 0, 0.08)

    row.stanceIcon = row:CreateTexture(nil, "ARTWORK")
    row.stanceIcon:SetSize(32, 32)
    row.stanceIcon:SetPoint("LEFT", 6, 0)

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.name:SetPoint("TOPLEFT", row.stanceIcon, "TOPRIGHT", 8, -1)
    row.name:SetWidth(130)
    row.name:SetJustifyH("LEFT")

    row.keys = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.keys:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
    row.keys:SetWidth(130)
    row.keys:SetJustifyH("LEFT")
    row.keys:SetWordWrap(false)

    row.mainHand = CreateSlotButton(row, form, MAIN_HAND)
    row.mainHand:SetPoint("LEFT", 182, 0)
    row.offHand = CreateSlotButton(row, form, OFF_HAND)
    row.offHand:SetPoint("LEFT", row.mainHand, "RIGHT", 6, 0)

    row.key = CreateKeyButton(row, form)
    row.key:SetPoint("LEFT", row.offHand, "RIGHT", 14, 0)

    row.save = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.save:SetSize(84, 22)
    row.save:SetPoint("TOPRIGHT", -4, -2)
    row.save:SetText("Use equipped")
    row.save:SetScript("OnClick", function() ns.SaveEquipped(form) end)
    row.save:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Save the weapons you're holding now for this stance.", 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    row.save:SetScript("OnLeave", GameTooltip_Hide)

    row.clear = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.clear:SetSize(84, 22)
    row.clear:SetPoint("TOP", row.save, "BOTTOM", 0, -2)
    row.clear:SetText("Clear")
    row.clear:SetScript("OnClick", function() ns.ClearSet(form) end)

    controls[#controls + 1] = row.key
    controls[#controls + 1] = row.save
    controls[#controls + 1] = row.clear
    controls[#controls + 1] = row.mainHand
    controls[#controls + 1] = row.offHand
    return row
end

local function UpdateSlot(button, link, coveredBy2H)
    button.link, button.coveredBy2H = link, coveredBy2H
    local id = ns.ItemID(link)
    if id then
        button.icon:SetTexture(GetIconByID(id))
        button.icon:SetDesaturated(coveredBy2H)
        button.icon:SetAlpha(coveredBy2H and 0.4 or 1)
    else
        button.icon:SetTexture(EMPTY_SLOT[button.slot])
        button.icon:SetDesaturated(false)
        button.icon:SetAlpha(1)
    end
end

function UpdateWindow()
    if not window or not window:IsShown() then return end
    local db = ns.DB()
    local inCombat = InCombatLockdown()
    local current = GetShapeshiftForm()
    local count = ns.NumStances()

    window.enabled:SetChecked(db.enabled)
    window.minimap:SetChecked(not db.minimap.hide)

    for form, row in ipairs(rows) do
        if form > count then
            row:Hide()
        else
            row:Show()
            row.stanceIcon:SetTexture((GetShapeshiftFormInfo(form)))
            row.name:SetText(ns.StanceName(form))
            row.keys:SetText(KeysFor(form))
            local key = ns.GetKey(form)
            row.key:SetText(listening == row.key and "Press a key" or key and GetBindingText(key) or "Set key")
            row.current:SetShown(form == current)
            local set = db.sets[form] or {}
            local twoHander = ns.IsTwoHander(set[MAIN_HAND])
            UpdateSlot(row.mainHand, set[MAIN_HAND], false)
            if twoHander then
                UpdateSlot(row.offHand, set[MAIN_HAND], true)
            else
                UpdateSlot(row.offHand, set[OFF_HAND], false)
            end
        end
    end

    for _, c in ipairs(controls) do c:SetEnabled(not inCombat) end
    window.enabled:SetEnabled(not inCombat)

    if count == 0 then
        window.status:SetText("You don't have any stances yet.")
    elseif inCombat then
        window.status:SetText("|cffff5555Settings are locked in combat.|r")
    else
        window.status:SetText("Drag weapons onto the slots, or hold them and click \"Use equipped\".")
    end
    window:SetHeight(110 + math.max(count, 1) * 54)
end
ns.OnChanged = UpdateWindow

local function CreateCheck(parent, label, onClick)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(24, 24)
    local text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", c, "RIGHT", 2, 0)
    text:SetText(label)
    c:SetScript("OnClick", function(self) onClick(self:GetChecked()) end)
    return c
end

local function CreateWindow()
    local f = CreateFrame("Frame", "StanceWeaponSwapFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(550, 280)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, f:GetName())  -- close with Escape

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.title:SetPoint("TOP", 0, -5)
    f.title:SetText("Stance Weapon Swap")

    f.enabled = CreateCheck(f, "Swap weapons with stance", function(checked)
        ns.SetEnabled(checked)
        UpdateWindow()
    end)
    f.enabled:SetPoint("TOPLEFT", 12, -30)

    f.minimap = CreateCheck(f, "Minimap button", function(checked)
        ns.SetMinimapShown(checked)
    end)
    f.minimap:SetPoint("LEFT", f.enabled, "LEFT", 230, 0)

    for form = 1, ns.NUM_BUTTONS do
        local row = CreateRow(f, form)
        row:SetPoint("TOPLEFT", 14, -60 - (form - 1) * 54)
        rows[form] = row
    end

    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.status:SetPoint("BOTTOMLEFT", 16, 14)
    f.status:SetPoint("BOTTOMRIGHT", -16, 14)
    f.status:SetJustifyH("LEFT")

    f:SetScript("OnShow", UpdateWindow)
    f:SetScript("OnHide", function() Listen(nil) end)
    return f
end

function ns.ToggleWindow()
    window = window or CreateWindow()
    window:SetShown(not window:IsShown())
end

---------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------

local minimapButton

local function PositionMinimapButton()
    local angle = math.rad(ns.DB().minimap.angle)
    local x, y = math.cos(angle), math.sin(angle)
    local radius = Minimap:GetWidth() / 2 + 5
    if GetMinimapShape and GetMinimapShape() == "SQUARE" then
        -- Push out to the edge of a square minimap.
        local edge = math.max(math.abs(x), math.abs(y))
        x, y = x / edge, y / edge
    end
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", x * radius, y * radius)
end

local function DragMinimapButton()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    ns.DB().minimap.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
    PositionMinimapButton()
end

local function ShowTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetText("Stance Weapon Swap")
    local db = ns.DB()
    GameTooltip:AddLine(db.enabled and "|cff00ff00On|r" or "|cffff5555Off|r")
    GameTooltip:AddLine("Left-click: settings", 1, 1, 1)
    GameTooltip:AddLine("Right-click: turn on/off", 1, 1, 1)
    GameTooltip:AddLine("Drag: move this button", 1, 1, 1)
    GameTooltip:Show()
end

local function HandleClick(mouse)
    if mouse == "RightButton" then
        ns.SetEnabled(not ns.DB().enabled)
    else
        ns.ToggleWindow()
    end
end

local function CreateMinimapButton()
    local b = CreateFrame("Button", "StanceWeaponSwapMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -5)

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    b:SetScript("OnClick", function(_, mouse) HandleClick(mouse) end)
    b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragMinimapButton) end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", ShowTooltip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

function ns.SetMinimapShown(shown)
    ns.DB().minimap.hide = not shown
    minimapButton:SetShown(shown)
    UpdateWindow()
end

function ns.OnLogin()
    local db = ns.DB()
    db.minimap = db.minimap or {}
    db.minimap.angle = db.minimap.angle or 225
    minimapButton = CreateMinimapButton()
    PositionMinimapButton()
    minimapButton:SetShown(not db.minimap.hide)
end

---------------------------------------------------------------------------
-- Addon compartment (the addon list dropdown by the minimap)
---------------------------------------------------------------------------

function StanceWeaponSwap_OnAddonCompartmentClick(_, mouse)
    HandleClick(mouse)
end

function StanceWeaponSwap_OnAddonCompartmentEnter(_, button)
    ShowTooltip(button)
end

function StanceWeaponSwap_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
