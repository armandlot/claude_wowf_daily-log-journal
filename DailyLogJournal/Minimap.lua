-- Daily Log Journal : bouton autour de la minimap, sans bibliothèque externe.
-- Clic gauche : ouvrir/fermer la fenêtre ; clic droit : onglet Todo ;
-- glisser : déplacer le bouton autour de la minimap (angle sauvegardé dans
-- DailyLogJournalDB.settings.minimapAngle, en degrés).
local _, ns = ...

local button

local function UpdatePosition()
    local angle = math.rad(ns.db.settings.minimapAngle or 220)
    local radius = Minimap:GetWidth() / 2 + 10
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

-- Pendant le glisser : angle entre le centre de la minimap et le curseur.
local function OnDragUpdate()
    local mx, my = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    cx, cy = cx / scale, cy / scale
    ns.db.settings.minimapAngle = math.floor(math.deg(math.atan2(cy - my, cx - mx)) % 360 + 0.5)
    UpdatePosition()
end

local function ShowTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Daily Log Journal")
    local session = ns.GetCurrentSession()
    if session then
        GameTooltip:AddLine(("Session n°%d, %s"):format(session.id,
            ns.FormatDuration(ns.SessionDuration(session))), 1, 1, 1)
    end
    GameTooltip:AddLine(("%d todo(s) à faire, %d note(s)"):format(ns.CountOpenTodos(), #ns.GetNotes()), 1, 1, 1)
    GameTooltip:AddLine("Clic gauche : ouvrir/fermer", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Clic droit : todo", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Glisser : déplacer", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function Create()
    local b = CreateFrame("Button", "DailyLogJournalMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    b:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            ns.ToggleNotesWindow("todo")
        else
            ns.ToggleMainWindow()
        end
    end)
    b:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", OnDragUpdate)
        GameTooltip:Hide()
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        self:UnlockHighlight()
    end)
    b:SetScript("OnEnter", ShowTooltip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- Affiche ou cache le bouton selon le réglage.
function ns.UpdateMinimapButton()
    if not (ns.db and Minimap) then return end
    if ns.db.settings.showMinimapButton == false then
        if button then button:Hide() end
        return
    end
    button = button or Create()
    UpdatePosition()
    button:Show()
end

ns.RegisterEvent("PLAYER_LOGIN", ns.UpdateMinimapButton)

-- Entrée du menu des addons de la minimap (## AddonCompartmentFunc du .toc).
function DailyLogJournal_OnAddonCompartmentClick()
    ns.ToggleMainWindow()
end
