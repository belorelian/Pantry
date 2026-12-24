-- Pantry - Minimap.lua
-- Classic round minimap button. Named "...MinimapButton" so button-collector
-- addons (MinimapButtonButton and similar) pick it up automatically.

local ADDON, ns = ...

local btn = CreateFrame("Button", "PantryMinimapButton", Minimap)
btn:SetSize(31, 31)
btn:SetFrameStrata("MEDIUM")
btn:SetFrameLevel(8)
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
btn:RegisterForDrag("LeftButton")
btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local bg = btn:CreateTexture(nil, "BACKGROUND")
bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
bg:SetSize(20, 20)
bg:SetPoint("TOPLEFT", 7, -5)

local icon = btn:CreateTexture(nil, "ARTWORK")
icon:SetTexture("Interface\\Icons\\INV_Misc_Food_15")
icon:SetSize(17, 17)
icon:SetPoint("TOPLEFT", 7, -6)
icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)

local border = btn:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetSize(53, 53)
border:SetPoint("TOPLEFT")

local function UpdatePosition()
    local angle = math.rad(PantryDB and PantryDB.minimap.angle or 220)
    local x, y = math.cos(angle), math.sin(angle)
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape == "SQUARE" then
        local m = math.max(math.abs(x), math.abs(y))
        x, y = x / m, y / m
    end
    local w = (Minimap:GetWidth() / 2) + 5
    local h = (Minimap:GetHeight() / 2) + 5
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x * w, y * h)
end

local function OnDragUpdate()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    cx, cy = cx / scale, cy / scale
    PantryDB.minimap.angle = math.deg(math.atan2(cy - my, cx - mx)) % 360
    UpdatePosition()
end

btn:SetScript("OnDragStart", function(self)
    if not PantryDB then return end
    self:SetScript("OnUpdate", OnDragUpdate)
end)
btn:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
end)

btn:SetScript("OnMouseDown", function() icon:SetPoint("TOPLEFT", 8, -7) end)
btn:SetScript("OnMouseUp", function() icon:SetPoint("TOPLEFT", 7, -6) end)

btn:SetScript("OnClick", function(_, button)
    if not PantryDB then return end
    if button == "RightButton" then
        PantryDB.settings.notify = not PantryDB.settings.notify
        ns.Print("chat notices " .. (PantryDB.settings.notify and "on." or "off."))
        if ns.SyncChecks then ns.SyncChecks() end
    else
        ns.Toggle()
    end
end)

btn:SetScript("OnEnter", function(self)
    if not PantryDB then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("|cffe8b04cPantry|r", 1, 1, 1)
    local data = ns.data or ns.Compute()
    local ready = data.ready
    if #ready == 0 then
        GameTooltip:AddLine("Nothing ready to cook from your bags.", 0.8, 0.8, 0.8)
    else
        GameTooltip:AddLine("Ready to cook:", 0.45, 0.9, 0.45)
        for i, e in ipairs(ready) do
            if i > 6 then
                GameTooltip:AddLine(("...and %d more"):format(#ready - 6), 0.7, 0.7, 0.7)
                break
            end
            GameTooltip:AddDoubleLine(e.rec.name, "x" .. e.count, 1, 1, 1, 1, 1, 1)
        end
    end
    if #data.almost > 0 or #data.unlearned > 0 then
        GameTooltip:AddLine(("%d almost there, %d not learned yet"):format(#data.almost, #data.unlearned), 0.7, 0.7, 0.7)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left-click: open / close", 0.91, 0.69, 0.30)
    GameTooltip:AddLine("Right-click: chat notices " .. (PantryDB.settings.notify and "(on)" or "(off)"), 0.91, 0.69, 0.30)
    GameTooltip:AddLine("Drag: move around the minimap", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end)
btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

function ns.ApplyMinimap()
    if not PantryDB then return end
    if PantryDB.minimap.hide then btn:Hide() else btn:Show() end
    UpdatePosition()
end

local prevInit = ns.OnInit
function ns.OnInit()
    if prevInit then prevInit() end
    ns.ApplyMinimap()
end
