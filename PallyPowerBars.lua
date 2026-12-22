-------------------------------------------------------------------------------
--  PallyPowerBars: a Titan Panel / LibDataBroker plugin for PallyPower.
--
--  Left-click buffs, like the Auto Greater Blessing key. Shift-left-click, or
--  the "Bless target" key, blesses your target (the key: who's under the mouse first), also a player outside your group,
--  with the blessing assigned to their class. Right-click opens a menu that hides
--  PallyPower's bars; the key bindings keep working.
--
--  A plugin's own click can't cast, so a secure button sits over the plugin
--  while the mouse is on it. Before each left-click it asks PallyPower whom to
--  bless next (PallyPower:AutoBuff, which fills in PallyPowerAuto's unit and
--  spell), takes that over and casts it itself.
-------------------------------------------------------------------------------
local NAME = "PallyPowerBars"
local ICON = "Interface\\AddOns\\PallyPower\\Icons\\SummonChampion"

local db
local pending -- the bars' state to apply once combat ends
local overlay, broker
local covered -- the display's frame under the secure button

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cfff58cbaPallyPowerBars|r: " .. msg)
end

---------------------------------------------------------------------------
-- The text: "PP (blessings/paladins)". The first is the fewest different
-- blessings anyone in the group has (you too); the second how many paladins
-- there are, as each can give one.
---------------------------------------------------------------------------
local kinds -- blessing name -> its kind, so a normal and a Greater one count once

local function Kinds()
    if kinds then return kinds end
    if not (PallyPower and PallyPower.Spells) then return end
    kinds = {}
    for i = 1, 6 do -- Wisdom, Might, Kings, Salvation, Light, Sanctuary: the ones given out
        local normal, greater = PallyPower.Spells[i], PallyPower.GSpells and PallyPower.GSpells[i]
        if normal and normal ~= "" then kinds[normal] = i end
        if greater and greater ~= "" then kinds[greater] = i end
    end
    return kinds
end

-- Different blessings on a unit, or nil if they can't be read
local function Blessings(unit, names)
    local seen, count = {}, 0
    for i = 1, 40 do
        -- Some auras are secret in instances: reading one fails, so skip it
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
        if not ok then
            aura = nil
        elseif not aura then
            break
        end
        local kind = aura and type(aura.name) == "string" and names[aura.name]
        if kind and not seen[kind] then
            seen[kind], count = true, count + 1
        end
    end
    return count
end

local function GroupUnits()
    local units = { "player" }
    if IsInRaid() then
        units = {}
        for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
    else
        for i = 1, GetNumSubgroupMembers() do units[#units + 1] = "party" .. i end
    end
    return units
end

local function UpdateText()
    local names = Kinds()
    if not names then
        broker.text = "PP"
        return
    end
    local lowest, paladins = nil, 0
    for _, unit in ipairs(GroupUnits()) do
        if UnitExists(unit) and UnitIsConnected(unit) then
            if select(2, UnitClass(unit)) == "PALADIN" then paladins = paladins + 1 end
            -- Only those you can see: for the others the game doesn't say
            if not UnitIsDeadOrGhost(unit) and UnitIsVisible(unit) then
                local count = Blessings(unit, names)
                if not lowest or count < lowest then lowest = count end
            end
        end
    end
    broker.text = ("PP (%d/%d)"):format(lowest or 0, paladins)
end

local queued
local function QueueText()
    if queued then return end
    queued = true
    C_Timer.After(0.5, function()
        queued = nil
        UpdateText()
    end)
end

---------------------------------------------------------------------------
-- Hiding the bars: they're all on PallyPowerFrame
---------------------------------------------------------------------------

local function ApplyBars()
    local frame = _G.PallyPowerFrame
    if not frame then return end
    if InCombatLockdown() then
        pending = true
        return
    end
    pending = nil
    frame:SetShown(not db.hidden)
end

local function SetHidden(hidden)
    db.hidden = hidden or nil
    ApplyBars()
    if pending then
        Print(("the bars will be %s after combat"):format(hidden and "hidden" or "shown"))
    end
end

---------------------------------------------------------------------------
-- Your target: PallyPower only knows your group, so this asks it for the
-- blessing assigned to the target's class and the rank that fits their level
---------------------------------------------------------------------------
BINDING_HEADER_PALLYPOWERBARS = "PallyPowerBars"
_G["BINDING_NAME_CLICK PallyPowerBarsTarget:LeftButton"] = "Bless mouseover or target"

-- The player under the mouse if that's a friendly one, else your target
local function Friendly(unit)
    return UnitExists(unit) and UnitIsPlayer(unit) and UnitIsFriend("player", unit) and not UnitIsDeadOrGhost(unit)
end

local function ChooseUnit(mouseover)
    return mouseover and Friendly("mouseover") and "mouseover" or "target"
end

local function TargetSpell(unit)
    if not (PallyPower and PallyPower.GetSpellID and PallyPower.CanBuffBlessing) then return end
    if not UnitExists(unit) then
        Print("no target")
        return
    end
    if not Friendly(unit) then
        Print("target a friendly player who's alive")
        return
    end
    local className, class = UnitClass(unit)
    local classID = PallyPower:GetClassID(class)
    local normal, greater = 0, 0
    if classID and classID > 0 then normal, greater = PallyPower:GetSpellID(classID, GetUnitName(unit, true)) end
    if not normal or normal <= 0 then
        Print(("no blessing assigned to %s: set one in PallyPower's assignments"):format(className or "that class"))
        return
    end
    local spell = PallyPower:CanBuffBlessing(normal, greater or 0, unit)
    if not spell or spell == "" then
        Print("you can't bless that player with it, for example because of their level")
        return
    end
    return spell
end

---------------------------------------------------------------------------
-- Menu and tooltip
---------------------------------------------------------------------------
local function ShowMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
        SetHidden(not db.hidden)
        return
    end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("PallyPower")
        root:CreateCheckbox("Show bars", function() return not db.hidden end, function() SetHidden(not db.hidden) end)
        if PallyPowerBlessings_Toggle then
            root:CreateButton("Blessing assignments", function() PallyPowerBlessings_Toggle() end)
        end
        if PallyPower and PallyPower.OpenConfigWindow then
            root:CreateButton("PallyPower options", function() PallyPower:OpenConfigWindow() end)
        end
    end)
end

local function FillTooltip(tt)
    tt:AddLine("PallyPower")
    tt:AddLine("PP (blessings/paladins): the fewest blessings anyone in the group has, and how many paladins can give one", 0.8, 0.8, 0.8, true)
    tt:AddLine("Left-click: buff the next player (Greater Blessings)", 1, 1, 1)
    tt:AddLine("Shift-left-click: bless your target, also outside a group", 1, 1, 1)
    tt:AddLine("Right-click: menu", 1, 1, 1)
    if db.hidden then
        tt:AddLine("The bars are hidden. Your Auto Buff keys still work.", 0.6, 0.6, 0.6, true)
    end
end

local function ShowTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    local _, y = owner:GetCenter()
    local top = y and y > UIParent:GetHeight() / 2
    GameTooltip:SetPoint(top and "TOP" or "BOTTOM", owner, top and "BOTTOM" or "TOP")
    FillTooltip(GameTooltip)
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- The secure button over the plugin
---------------------------------------------------------------------------
local function ClearSpell()
    overlay:SetAttribute("*unit1", nil)
    overlay:SetAttribute("*spell1", nil)
end

local function CreateOverlay()
    overlay = CreateFrame("Button", "PallyPowerBarsClick", UIParent, "SecureActionButtonTemplate")
    overlay:Hide()
    overlay:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    -- Act on the release, whatever "cast on key down" is set to
    overlay:SetAttribute("useOnKeyDown", false)
    overlay:SetAttribute("*type1", "spell")

    overlay:SetScript("PreClick", function(self, button)
        ClearSpell()
        if button ~= "LeftButton" or InCombatLockdown() then return end
        if IsShiftKeyDown() then
            local spell = TargetSpell("target")
            if spell then
                self:SetAttribute("*unit1", "target")
                self:SetAttribute("*spell1", spell)
            end
            return
        end
        local auto = _G.PallyPowerAuto
        if not (auto and PallyPower and PallyPower.AutoBuff) then return end
        auto:SetAttribute("unit", nil)
        auto:SetAttribute("spell", nil)
        PallyPower:AutoBuff(auto, "LeftButton")
        local unit, spell = auto:GetAttribute("unit"), auto:GetAttribute("spell")
        if unit and spell then
            self:SetAttribute("*unit1", unit)
            self:SetAttribute("*spell1", spell)
        end
    end)
    overlay:SetScript("PostClick", function(self, button)
        if InCombatLockdown() then return end
        ClearSpell()
        if button == "LeftButton" then
            if PallyPower and PallyPower.AutoBuffClear and _G.PallyPowerAuto then
                PallyPower:AutoBuffClear(_G.PallyPowerAuto, "LeftButton")
            end
        else
            GameTooltip:Hide()
            -- On the plugin itself: this button goes away once the mouse leaves it,
            -- and a menu closes with the frame it belongs to
            ShowMenu(covered or self)
        end
    end)
    overlay:SetScript("OnEnter", ShowTooltip)
    overlay:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if not InCombatLockdown() then self:Hide() end
    end)
end

-- For the "Bless target" key: the friendly player under the mouse, or else your target. A key binding's click has to reach a button that's
-- shown, so this one is, but tiny, see-through and off the screen.
local function CreateTargetButton()
    local b = CreateFrame("Button", "PallyPowerBarsTarget", UIParent, "SecureActionButtonTemplate")
    b:SetSize(1, 1)
    b:SetAlpha(0)
    b:EnableMouse(false)
    b:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -100, -100)
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "spell")
    b:SetScript("PreClick", function(self)
        if InCombatLockdown() then return end
        self:SetAttribute("unit", nil)
        self:SetAttribute("spell", nil)
        local unit = ChooseUnit(true)
        local spell = TargetSpell(unit)
        if spell then
            self:SetAttribute("unit", unit)
            self:SetAttribute("spell", spell)
        end
    end)
    b:SetScript("PostClick", function(self)
        if InCombatLockdown() then return end
        self:SetAttribute("unit", nil)
        self:SetAttribute("spell", nil)
    end)
    b:Show()
end

-- Over the display's frame, in screen positions rather than anchored to it
local function Cover(frame)
    if InCombatLockdown() or not frame or not frame.GetLeft or not frame:GetLeft() then return false end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    covered = frame
    overlay:ClearAllPoints()
    overlay:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", frame:GetLeft() * scale, frame:GetBottom() * scale)
    overlay:SetSize(frame:GetWidth() * scale, frame:GetHeight() * scale)
    overlay:SetFrameStrata(frame:GetFrameStrata() == "TOOLTIP" and "TOOLTIP" or "DIALOG")
    overlay:Show()
    ShowTooltip(overlay)
    return true
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
broker = LibStub("LibDataBroker-1.1"):NewDataObject(NAME, {
    type = "data source",
    label = "PallyPower",
    text = "PP",
    icon = ICON,
    OnEnter = function(frame)
        if not Cover(frame) then ShowTooltip(frame) end
    end,
    OnLeave = function() if not overlay:IsShown() then GameTooltip:Hide() end end,
    -- Only reached when the secure button isn't over the plugin, as in combat
    OnClick = function(frame, button)
        if button == "RightButton" then ShowMenu(frame) end
    end,
})

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
for _, event in ipairs({ "UNIT_AURA", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "UNIT_CONNECTION", "UNIT_FLAGS" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, unit)
    if event ~= "PLAYER_LOGIN" and event ~= "PLAYER_REGEN_ENABLED" then
        -- Auras of others than the group don't matter
        if not (event == "UNIT_AURA" and unit and not (unit == "player" or unit:find("^party%d") or unit:find("^raid%d"))) then
            QueueText()
        end
        return
    end
    if event == "PLAYER_LOGIN" then
        PallyPowerBarsDB = PallyPowerBarsDB or {}
        db = PallyPowerBarsDB
        CreateOverlay()
        CreateTargetButton()
        UpdateText()
        C_Timer.NewTicker(5, UpdateText) -- for players coming into sight
        ApplyBars()
    else
        if pending then ApplyBars() end
        if overlay and overlay:IsShown() and not overlay:IsMouseOver() then overlay:Hide() end
    end
end)

SLASH_PALLYPOWERBARS1 = "/ppbars"
SlashCmdList.PALLYPOWERBARS = function()
    SetHidden(not db.hidden)
    if not pending then Print(db.hidden and "bars hidden" or "bars shown") end
end
