local ADDON, ns = ...

local HEADER_H, ROW_H, GAP = 28, 48, 6
local W, H = 540, 600

local SECTIONS = {
    { key = "ready",     title = "Ready to cook",     color = { 0.45, 0.90, 0.45 } },
    { key = "almost",    title = "Almost there",      color = { 1.00, 0.65, 0.25 } },
    { key = "unlearned", title = "Not learned yet",   color = { 0.55, 0.75, 1.00 } },
    { key = "vendor",    title = "Vendor goods only", color = { 0.75, 0.75, 0.75 } },
}

local DIFF_COLOR = {
    optimal   = { 1.00, 0.50, 0.25 },
    medium    = { 1.00, 1.00, 0.00 },
    easy      = { 0.25, 0.75, 0.25 },
    trivial   = { 0.65, 0.65, 0.65 },
    difficult = { 1.00, 0.10, 0.10 },
}
local MODERN_DIFF = { [0] = "optimal", [1] = "medium", [2] = "easy", [3] = "trivial" }

---------------------------------------------------------------------------
-- Fonts (a bit bigger than Blizzard's small fonts, for legibility)
---------------------------------------------------------------------------
local function MakeFont(name, base, size, flags)
    local f = CreateFont(name)
    f:SetFontObject(base)
    local path = base:GetFont()
    f:SetFont(path, size, flags or "")
    f:SetShadowOffset(1, -1)
    f:SetShadowColor(0, 0, 0, 1)
    return f
end
local FONT_TITLE  = MakeFont("PantryFontTitle",  GameFontNormalLarge, 17)
local FONT_NAME   = MakeFont("PantryFontName",   GameFontNormal, 14)
local FONT_DETAIL = MakeFont("PantryFontDetail", GameFontHighlight, 12)
local FONT_COUNT  = MakeFont("PantryFontCount",  GameFontHighlight, 18, "OUTLINE")
local FONT_HEADER = MakeFont("PantryFontHeader", GameFontNormal, 14)
local FONT_LABEL  = MakeFont("PantryFontLabel",  GameFontHighlight, 12)

---------------------------------------------------------------------------
-- Main frame
---------------------------------------------------------------------------
local ok, f = pcall(CreateFrame, "Frame", "PantryFrame", UIParent, "BasicFrameTemplateWithInset")
if not ok or not f then
    f = CreateFrame("Frame", "PantryFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    end
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
end
ns.frame = f

f:SetSize(W, H)
f:SetPoint("CENTER")
f:SetFrameStrata("HIGH")
f:SetMovable(true)
f:SetResizable(true)
if f.SetResizeBounds then
    f:SetResizeBounds(440, 380, 900, 1100)
elseif f.SetMinResize then
    f:SetMinResize(440, 380)
end
f:EnableMouse(true)
f:SetClampedToScreen(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", f.StartMoving)
f:SetScript("OnDragStop", f.StopMovingOrSizing)
f:Hide()
tinsert(UISpecialFrames, "PantryFrame") -- Esc closes it

local title = f.TitleText or f.title
if not title then
    title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOP", 0, -6)
end
title:SetText("Pantry")

local heading = f:CreateFontString(nil, "OVERLAY")
heading:SetFontObject(FONT_TITLE)
heading:SetPoint("TOPLEFT", 18, -34)
heading:SetText("What can I cook?")

local hint = f:CreateFontString(nil, "OVERLAY")
hint:SetFontObject(FONT_LABEL)
hint:SetTextColor(0.78, 0.78, 0.78)
hint:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -4)
hint:SetPoint("RIGHT", f, "RIGHT", -18, 0)
hint:SetJustifyH("LEFT")
hint:SetText("Only farmed ingredients are counted. Spices, flour, water and milk come from vendors.")

---------------------------------------------------------------------------
-- Option checkboxes (2 x 2)
---------------------------------------------------------------------------
local function MakeCheck(label, getter, setter)
    local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    local text = cb:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(FONT_LABEL)
    text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    text:SetText(label)
    cb:SetScript("OnClick", function(self)
        setter(self:GetChecked() and true or false)
        ns.Refresh()
    end)
    cb.sync = function() cb:SetChecked(getter()) end
    return cb
end

local function S() return PantryDB.settings end
local checks = {
    MakeCheck("Show \"almost there\"",       function() return S().showAlmost end,     function(v) S().showAlmost = v end),
    MakeCheck("Show recipes not learned yet", function() return S().showUnlearned end,  function(v) S().showUnlearned = v end),
    MakeCheck("Show vendor-only recipes",     function() return S().showVendorOnly end, function(v) S().showVendorOnly = v end),
    MakeCheck("Chat notices",                 function() return S().notify end,         function(v) S().notify = v end),
}
checks[1]:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", -4, -8)
checks[2]:SetPoint("LEFT", checks[1], "LEFT", 250, 0)
checks[3]:SetPoint("TOPLEFT", checks[1], "BOTTOMLEFT", 0, 0)
checks[4]:SetPoint("LEFT", checks[3], "LEFT", 250, 0)

function ns.SyncChecks()
    for _, cb in ipairs(checks) do cb.sync() end
end

---------------------------------------------------------------------------
-- Scrolling list
---------------------------------------------------------------------------
local listBg = f:CreateTexture(nil, "BACKGROUND", nil, 1)
listBg:SetColorTexture(0, 0, 0, 0.45)

local scroll = CreateFrame("ScrollFrame", "PantryScrollFrame", f, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", checks[3], "BOTTOMLEFT", 6, -10)
scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -34, 34)
listBg:SetPoint("TOPLEFT", scroll, "TOPLEFT", -4, 4)
listBg:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 26, -4)

local content = CreateFrame("Frame", nil, scroll)
content:SetSize(W - 70, 1)
scroll:SetScrollChild(content)
scroll:SetScript("OnSizeChanged", function(_, w) content:SetWidth(w) end)

local empty = f:CreateFontString(nil, "OVERLAY")
empty:SetFontObject(FONT_NAME)
empty:SetTextColor(0.75, 0.75, 0.75)
empty:SetPoint("TOPLEFT", scroll, "TOPLEFT", 20, -40)
empty:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -20, -40)
empty:SetJustifyH("CENTER")
empty:SetSpacing(4)

local footer = f:CreateFontString(nil, "OVERLAY")
footer:SetFontObject(FONT_LABEL)
footer:SetTextColor(0.65, 0.65, 0.65)
footer:SetPoint("BOTTOMLEFT", 18, 13)

-- Resize grip
local grip = CreateFrame("Button", nil, f)
grip:SetSize(16, 16)
grip:SetPoint("BOTTOMRIGHT", -6, 6)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
grip:SetScript("OnMouseUp", function()
    f:StopMovingOrSizing()
    PantryDB.settings.width, PantryDB.settings.height = f:GetSize()
    ns.Refresh()
end)

---------------------------------------------------------------------------
-- Row widgets
---------------------------------------------------------------------------
local headers, rows = {}, {}

local function NewHeader(i)
    local h = CreateFrame("Button", nil, content)
    h:SetHeight(HEADER_H)
    h.bg = h:CreateTexture(nil, "BACKGROUND")
    h.bg:SetAllPoints()
    h.bar = h:CreateTexture(nil, "ARTWORK")
    h.bar:SetPoint("TOPLEFT")
    h.bar:SetPoint("BOTTOMLEFT")
    h.bar:SetWidth(4)
    h.arrow = h:CreateFontString(nil, "OVERLAY")
    h.arrow:SetFontObject(FONT_HEADER)
    h.arrow:SetPoint("LEFT", 12, 0)
    h.title = h:CreateFontString(nil, "OVERLAY")
    h.title:SetFontObject(FONT_HEADER)
    h.title:SetPoint("LEFT", h.arrow, "RIGHT", 6, 0)
    h.count = h:CreateFontString(nil, "OVERLAY")
    h.count:SetFontObject(FONT_HEADER)
    h.count:SetPoint("RIGHT", -10, 0)
    h:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    h:SetScript("OnClick", function(self)
        local c = PantryDB.settings.collapsed
        c[self.key] = not c[self.key] or nil
        ns.Refresh()
    end)
    headers[i] = h
    return h
end

local function DetailText(e)
    local parts = {}
    if e.cat == "unlearned" then parts[#parts + 1] = "|cff8cb4ffLearn it first|r" end
    if #e.missing > 0 then parts[#parts + 1] = "|cffff8080Still need:|r " .. ns.ItemList(e.missing) end
    if #e.shop > 0 then
        parts[#parts + 1] = "|cff88ccffBuy:|r " .. ns.ItemList(e.shop)
    elseif #e.missing == 0 then
        parts[#parts + 1] = "|cff7fd17fNothing to buy|r"
    end
    return table.concat(parts, "    ")
end

local function RowTooltip(row)
    local e = row.entry
    if not e then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if e.rec.output and GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(e.rec.output)
    else
        GameTooltip:SetText(e.rec.name)
    end
    GameTooltip:AddLine(" ")
    if not e.learned then
        GameTooltip:AddLine("You haven't learned this recipe yet.", 0.55, 0.75, 1)
        if e.rec.source then GameTooltip:AddLine(e.rec.source, 1, 1, 1, true) end
        GameTooltip:AddLine(" ")
    end
    GameTooltip:AddLine("Per craft (in bags / needed):", 1, 0.82, 0)
    for _, s in ipairs(e.slots) do
        local name = ns.ItemName(s.r.ids[1], s.r.name)
        local tag = s.vendor and " |cff88ccff(vendor)|r" or ""
        local r, g, b = 1, 1, 1
        if not s.vendor then
            if s.owned >= s.r.n then r, g, b = 0.5, 1, 0.5 else r, g, b = 1, 0.45, 0.45 end
        end
        GameTooltip:AddDoubleLine(name .. tag, s.owned .. " / " .. s.r.n, r, g, b, r, g, b)
    end
    if ns.CanBuyHere(e) then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click Buy to purchase the missing vendor items here.", 0.6, 0.8, 1, true)
    end
    GameTooltip:Show()
end

local function NewRow(i)
    local row = CreateFrame("Button", nil, content)
    row:SetHeight(ROW_H)

    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints()
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(36, 36)
    row.icon:SetPoint("LEFT", 8, 0)

    row.buy = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.buy:SetSize(54, 24)
    row.buy:SetPoint("RIGHT", -6, 0)
    row.buy:SetText("Buy")
    row.buy:SetScript("OnClick", function() if row.entry then ns.BuyFor(row.entry) end end)

    row.count = row:CreateFontString(nil, "OVERLAY")
    row.count:SetFontObject(FONT_COUNT)
    row.count:SetJustifyH("RIGHT")
    row.count:SetWidth(56)

    row.name = row:CreateFontString(nil, "OVERLAY")
    row.name:SetFontObject(FONT_NAME)
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -1)
    row.name:SetPoint("RIGHT", row.count, "LEFT", -8, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)

    row.detail = row:CreateFontString(nil, "OVERLAY")
    row.detail:SetFontObject(FONT_DETAIL)
    row.detail:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 1)
    row.detail:SetPoint("RIGHT", row.count, "LEFT", -8, 0)
    row.detail:SetJustifyH("LEFT")
    row.detail:SetWordWrap(false)

    row:SetScript("OnEnter", RowTooltip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnClick", function()
        if IsModifiedClick("CHATLINK") and row.entry and row.entry.rec.output then
            local _, link = ns.GetInfo(row.entry.rec.output)
            if link then ChatEdit_InsertLink(link) end
        end
    end)

    rows[i] = row
    return row
end

local function FillRow(row, e, odd)
    row.entry = e
    row.stripe:SetColorTexture(1, 1, 1, odd and 0.05 or 0.015)
    row.icon:SetTexture((e.rec.output and ns.GetIcon(e.rec.output)) or e.rec.icon or 134400)
    row.icon:SetDesaturated(not e.learned)

    if e.learned then
        local diff = type(e.rec.diff) == "number" and MODERN_DIFF[e.rec.diff] or e.rec.diff
        local c = DIFF_COLOR[diff] or { 1, 0.82, 0 }
        row.name:SetTextColor(c[1], c[2], c[3])
    else
        row.name:SetTextColor(0.75, 0.82, 1)
    end
    row.name:SetText(e.rec.name)
    row.detail:SetText(DetailText(e))

    if e.cat == "vendor" then
        row.count:SetText("")
    elseif e.count > 0 then
        row.count:SetText("x" .. e.count)
        row.count:SetTextColor(1, 1, 1)
    else
        row.count:SetText(math.floor(e.progress * 100 + 0.5) .. "%")
        row.count:SetTextColor(1, 0.65, 0.25)
    end

    local canBuy = ns.CanBuyHere(e)
    row.buy:SetShown(canBuy)
    row.count:ClearAllPoints()
    if canBuy then
        row.count:SetPoint("RIGHT", row.buy, "LEFT", -8, 0)
    else
        row.count:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    end
    row:Show()
end

---------------------------------------------------------------------------
-- Render
---------------------------------------------------------------------------
function ns.Render(data)
    local collapsed = PantryDB.settings.collapsed
    local y, hi, ri = 0, 0, 0

    for _, sec in ipairs(SECTIONS) do
        local list = data[sec.key]
        if list and #list > 0 then
            hi = hi + 1
            local h = headers[hi] or NewHeader(hi)
            local c = sec.color
            h.key = sec.key
            h.bg:SetColorTexture(c[1], c[2], c[3], 0.16)
            h.bar:SetColorTexture(c[1], c[2], c[3], 0.9)
            h.title:SetText(sec.title)
            h.title:SetTextColor(c[1], c[2], c[3])
            h.arrow:SetText(collapsed[sec.key] and "+" or "-")
            h.arrow:SetTextColor(c[1], c[2], c[3])
            h.count:SetText(#list)
            h.count:SetTextColor(c[1], c[2], c[3])
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            h:SetPoint("RIGHT", content, "RIGHT", 0, 0)
            h:Show()
            y = y + HEADER_H + 2

            if not collapsed[sec.key] then
                for i, e in ipairs(list) do
                    ri = ri + 1
                    local row = rows[ri] or NewRow(ri)
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
                    row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
                    FillRow(row, e, i % 2 == 1)
                    y = y + ROW_H
                end
            end
            y = y + GAP
        end
    end

    for i = hi + 1, #headers do headers[i]:Hide() end
    for i = ri + 1, #rows do
        rows[i]:Hide()
        rows[i].entry = nil
    end
    content:SetHeight(math.max(1, y))

    local known, unknown = 0, 0
    for _, r in pairs(PantryCharDB.recipes) do
        if r.learned == false then unknown = unknown + 1 else known = known + 1 end
    end

    if known + unknown == 0 then
        empty:SetText("Open your Cooking window once so Pantry can learn your recipes.")
        empty:Show()
    elseif hi == 0 then
        empty:SetText("Nothing to cook from your bags right now.\nGo catch some fish or skin something!")
        empty:Show()
    else
        empty:Hide()
    end

    footer:SetText(("%d ready   |   %d recipes known   |   /pantry help"):format(#data.ready, known))
end

---------------------------------------------------------------------------
-- Show / hide
---------------------------------------------------------------------------
function ns.ApplyScale()
    f:SetScale(PantryDB.settings.scale or 1)
end

local sized = false
f:SetScript("OnShow", function()
    if not sized then
        sized = true
        local s = PantryDB.settings
        if s.width and s.height then f:SetSize(s.width, s.height) end
        ns.ApplyScale()
    end
    ns.SyncChecks()
    ns.Refresh()
end)

function ns.Toggle()
    f:SetShown(not f:IsShown())
end
