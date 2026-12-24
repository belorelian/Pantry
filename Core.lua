local ADDON, ns = ...

local COOKING_SKILL_LINE = 185
local COOKING_SPELL = 2550
local ALMOST = 0.5 -- "almost there" = at least half the farmed ingredients for one craft
local PREFIX = "|cffe8b04cPantry|r: "
local floor, min, max, huge = math.floor, math.min, math.max, math.huge

---------------------------------------------------------------------------
-- Compatibility helpers (modern C_ APIs first, classic globals as fallback)
---------------------------------------------------------------------------
local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local GetInfo  = (C_Item and C_Item.GetItemInfo) or GetItemInfo
ns.GetIcon     = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
ns.GetInfo     = GetInfo

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end
local Print = ns.Print

function ns.ItemIDFromLink(link)
    return link and tonumber(link:match("item:(%d+)"))
end
local ItemIDFromLink = ns.ItemIDFromLink

function ns.ItemName(id, fallback)
    local name = GetInfo(id)
    if name then return name end
    if C_Item and C_Item.RequestLoadItemDataByID then
        C_Item.RequestLoadItemDataByID(id)
    end
    return fallback or ("item " .. id)
end

local function Count(id)
    return GetCount(id) or 0 -- bags only, bank not included
end

-- Run fn once after `delay` seconds, collapsing repeated calls.
local pending = {}
function ns.Later(key, delay, fn)
    if pending[key] then return end
    pending[key] = true
    C_Timer.After(delay, function()
        pending[key] = nil
        fn()
    end)
end

---------------------------------------------------------------------------
-- Vendor items
---------------------------------------------------------------------------
function ns.IsVendor(id)
    if PantryDB.notVendor[id] then return false end
    return PantryDB.vendor[id] or ns.BUILTIN_VENDOR[id] or false
end

---------------------------------------------------------------------------
-- Recipe scanning (needs the Cooking window open)
---------------------------------------------------------------------------
local function CookName()
    return (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(COOKING_SPELL))
        or (GetSpellInfo and GetSpellInfo(COOKING_SPELL)) or "Cooking"
end

local function IsCooking(info)
    if not info then return false end
    if info.professionID == COOKING_SKILL_LINE or info.parentProfessionID == COOKING_SKILL_LINE then
        return true
    end
    local cookName = CookName()
    return info.professionName == cookName or info.parentProfessionName == cookName
end

local function IsCookingOpen()
    if C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo then
        if IsCooking(C_TradeSkillUI.GetBaseProfessionInfo()) then return true end
        if C_TradeSkillUI.GetChildProfessionInfo and IsCooking(C_TradeSkillUI.GetChildProfessionInfo()) then
            return true
        end
    end
    if GetTradeSkillLine then
        local line = GetTradeSkillLine()
        if line and (line == CookName() or line == "Cooking") then return true end
    end
    return false
end

local function IsOwnProfession()
    if C_TradeSkillUI then
        if C_TradeSkillUI.IsTradeSkillLinked and C_TradeSkillUI.IsTradeSkillLinked() then return false end
        if C_TradeSkillUI.IsTradeSkillGuild and C_TradeSkillUI.IsTradeSkillGuild() then return false end
    end
    if IsTradeSkillLinked and IsTradeSkillLinked() then return false end
    return true
end

local function SourceText(rid)
    if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeSourceText) then return nil end
    local ok, txt = pcall(C_TradeSkillUI.GetRecipeSourceText, rid)
    if ok and type(txt) == "string" and txt ~= "" then return txt end
    return nil
end

local function ScanModern()
    local ids = C_TradeSkillUI.GetAllRecipeIDs()
    if not ids or #ids == 0 then return nil end
    local basicType = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
    local out, any = {}, false
    for _, rid in ipairs(ids) do
        local info = C_TradeSkillUI.GetRecipeInfo(rid)
        if info and not info.isRecraft then
            local s = C_TradeSkillUI.GetRecipeSchematic(rid, false)
            if s and s.reagentSlotSchematics then
                local reagents = {}
                for _, slot in ipairs(s.reagentSlotSchematics) do
                    local basic = slot.required ~= false and (not basicType or slot.reagentType == basicType)
                    if basic and slot.reagents and #slot.reagents > 0 then
                        local r = { ids = {}, n = slot.quantityRequired or 1 }
                        for _, rg in ipairs(slot.reagents) do
                            if rg.itemID then r.ids[#r.ids + 1] = rg.itemID end
                        end
                        if #r.ids > 0 then
                            r.name = ns.ItemName(r.ids[1])
                            reagents[#reagents + 1] = r
                        end
                    end
                end
                if #reagents > 0 then
                    out["r" .. rid] = {
                        name = info.name or s.name,
                        output = s.outputItemID,
                        icon = info.icon,
                        diff = info.relativeDifficulty,
                        learned = info.learned and true or false,
                        source = (not info.learned) and SourceText(rid) or nil,
                        reagents = reagents,
                    }
                    any = true
                end
            end
        end
    end
    return any and out or nil
end

local function ScanClassic()
    local n = GetNumTradeSkills() or 0
    if n == 0 then return nil end
    local out, any = {}, false
    for i = 1, n do
        local name, skillType = GetTradeSkillInfo(i)
        if name and skillType ~= "header" and skillType ~= "subheader" then
            local reagents = {}
            for r = 1, (GetTradeSkillNumReagents(i) or 0) do
                local rname, _, rcount = GetTradeSkillReagentInfo(i, r)
                local id = ItemIDFromLink(GetTradeSkillReagentItemLink(i, r))
                if id then
                    reagents[#reagents + 1] = { ids = { id }, n = rcount or 1, name = rname }
                end
            end
            if #reagents > 0 then
                out["c" .. name] = {
                    name = name,
                    output = ItemIDFromLink(GetTradeSkillItemLink(i)),
                    diff = skillType,
                    learned = true,
                    reagents = reagents,
                }
                any = true
            end
        end
    end
    return any and out or nil
end

local warnedNoData = false
function ns.Scan(force)
    if not force and not IsCookingOpen() then return end
    if not IsOwnProfession() then return end

    local found
    if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs then found = ScanModern() end
    if not found and GetNumTradeSkills then found = ScanClassic() end

    if not found then
        if force and not warnedNoData then
            warnedNoData = true
            Print("couldn't read any recipes. Open your Cooking window and try /pantry scan again.")
        end
        return
    end

    -- Merge rather than replace, so collapsed categories or search filters
    -- in the profession window never make recipes disappear.
    local added, newlyLearned = 0, 0
    for k, v in pairs(found) do
        local old = PantryCharDB.recipes[k]
        if not old then
            added = added + 1
        elseif old.learned == false and v.learned then
            newlyLearned = newlyLearned + 1
        end
        if old and old.source and not v.source and not v.learned then v.source = old.source end
        PantryCharDB.recipes[k] = v
    end
    if added > 0 or newlyLearned > 0 or force then
        local known, unknown = 0, 0
        for _, r in pairs(PantryCharDB.recipes) do
            if r.learned == false then unknown = unknown + 1 else known = known + 1 end
        end
        Print(("knows %d of your recipes%s. Type /pantry or click the minimap button.")
            :format(known, unknown > 0 and (" (+" .. unknown .. " you haven't learned yet)") or ""))
    end
    ns.Refresh()
end

---------------------------------------------------------------------------
-- The core calculation
---------------------------------------------------------------------------
-- For each recipe: how many can I make from the *farmed* ingredients in my
-- bags, how close am I to one craft, and what do I need to buy?
local function ByCountThenName(a, b)
    if a.count ~= b.count then return a.count > b.count end
    return a.rec.name < b.rec.name
end
local function ByProgressThenName(a, b)
    if a.progress ~= b.progress then return a.progress > b.progress end
    return a.rec.name < b.rec.name
end
local function UnlearnedSort(a, b)
    if (a.count > 0) ~= (b.count > 0) then return a.count > 0 end
    if a.count ~= b.count then return a.count > b.count end
    return ByProgressThenName(a, b)
end
local function ByName(a, b) return a.rec.name < b.rec.name end

function ns.Compute()
    local S = PantryDB.settings
    local out = { ready = {}, almost = {}, unlearned = {}, vendor = {} }

    for key, rec in pairs(PantryCharDB.recipes) do
        local learned = rec.learned ~= false
        local maxN, hasFarm, slots = huge, false, {}
        local needSum, haveSum = 0, 0
        for _, r in ipairs(rec.reagents) do
            local owned, vendor = 0, false
            for _, id in ipairs(r.ids) do
                owned = owned + Count(id)
                if ns.IsVendor(id) then vendor = true end
            end
            slots[#slots + 1] = { r = r, owned = owned, vendor = vendor }
            if not vendor then
                hasFarm = true
                maxN = min(maxN, floor(owned / r.n))
                needSum = needSum + r.n
                haveSum = haveSum + min(owned, r.n)
            end
        end

        local count = hasFarm and maxN or 0
        local progress = needSum > 0 and (haveSum / needSum) or 0

        local cat
        if not hasFarm then
            if learned and S.showVendorOnly then cat = "vendor" end
        elseif count > 0 then
            if learned then cat = "ready"
            elseif S.showUnlearned then cat = "unlearned" end
        elseif haveSum > 0 and progress >= ALMOST then
            if learned then
                if S.showAlmost then cat = "almost" end
            elseif S.showUnlearned then
                cat = "unlearned"
            end
        end

        if cat then
            local times = max(count, 1)
            local shop, missing = {}, {}
            for _, s in ipairs(slots) do
                if s.vendor then
                    local need = s.r.n * times - s.owned
                    if need > 0 then shop[#shop + 1] = { id = s.r.ids[1], name = s.r.name, need = need } end
                elseif count == 0 and s.owned < s.r.n then
                    missing[#missing + 1] = { id = s.r.ids[1], name = s.r.name, need = s.r.n - s.owned }
                end
            end
            local list = out[cat]
            list[#list + 1] = {
                key = key, rec = rec, cat = cat, learned = learned,
                count = count, progress = progress,
                shop = shop, missing = missing, slots = slots,
            }
        end
    end

    table.sort(out.ready, ByCountThenName)
    table.sort(out.almost, ByProgressThenName)
    table.sort(out.unlearned, UnlearnedSort)
    table.sort(out.vendor, ByName)
    return out
end

function ns.ItemList(items)
    local parts = {}
    for _, s in ipairs(items) do
        parts[#parts + 1] = s.need .. " " .. ns.ItemName(s.id, s.name)
    end
    return table.concat(parts, ", ")
end

---------------------------------------------------------------------------
-- "You can now cook ..." notices
---------------------------------------------------------------------------
local lastCookable -- nil until the first check after login (baseline)

local function CheckNotify(ready)
    local now, fresh = {}, {}
    for _, e in ipairs(ready) do
        now[e.key] = e.count
        if lastCookable and not lastCookable[e.key] then fresh[#fresh + 1] = e end
    end
    lastCookable = now
    if not PantryDB.settings.notify or #fresh == 0 then return end
    for i, e in ipairs(fresh) do
        if i > 3 then
            Print(("...and %d more. Type /pantry for the full list."):format(#fresh - 3))
            break
        end
        local buy = #e.shop > 0 and (" (buy " .. ns.ItemList(e.shop) .. ")") or ""
        Print(("you can now cook |cffffd100%s|r x%d%s"):format(e.rec.name, e.count, buy))
    end
end

function ns.Refresh()
    if not PantryCharDB then return end
    local data = ns.Compute()
    ns.data = data
    CheckNotify(data.ready)
    if ns.Render and ns.frame and ns.frame:IsShown() then ns.Render(data) end
end

---------------------------------------------------------------------------
-- Merchants: learn what they sell, point out what you need, buy on request
---------------------------------------------------------------------------
ns.merchant = nil

local function MerchantItemData(i)
    local id = (GetMerchantItemID and GetMerchantItemID(i)) or ItemIDFromLink(GetMerchantItemLink(i))
    local price, stack, avail
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local info = C_MerchantFrame.GetItemInfo(i)
        if info then price, stack, avail = info.price, info.stackCount, info.numAvailable end
    elseif GetMerchantItemInfo then
        local _, _, p, q, a = GetMerchantItemInfo(i)
        price, stack, avail = p, q, a
    end
    return id, price or 0, stack or 1, avail or -1
end

local function ScanMerchant()
    ns.merchant = {}
    for i = 1, (GetMerchantNumItems() or 0) do
        local id, price, stack, avail = MerchantItemData(i)
        if id and price > 0 and avail == -1 then
            ns.merchant[id] = { index = i, price = price, stack = stack }
            if not PantryDB.notVendor[id] then PantryDB.vendor[id] = true end
        end
    end

    local useful = {}
    for _, e in ipairs(ns.Compute().ready) do
        for _, s in ipairs(e.shop) do
            if ns.merchant[s.id] then useful[#useful + 1] = e break end
        end
    end
    if #useful > 0 then
        Print("this vendor sells what you need for:")
        for i, e in ipairs(useful) do
            if i > 3 then Print(("  ...and %d more (/pantry)"):format(#useful - 3)) break end
            Print(("  |cffffd100%s|r x%d - buy %s"):format(e.rec.name, e.count, ns.ItemList(e.shop)))
        end
    end
    ns.Refresh()
end

function ns.CanBuyHere(entry)
    if not ns.merchant then return false end
    for _, s in ipairs(entry.shop) do
        if ns.merchant[s.id] then return true end
    end
    return false
end

function ns.BuyFor(entry)
    if not ns.merchant then return end
    for _, s in ipairs(entry.shop) do
        local m = ns.merchant[s.id]
        if m then
            if m.stack > 1 then
                -- Sold in bundles: each call buys one bundle.
                for _ = 1, math.ceil(s.need / m.stack) do BuyMerchantItem(m.index) end
            else
                local left = s.need
                local maxStack = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(m.index)) or 20
                if maxStack < 1 then maxStack = 1 end
                while left > 0 do
                    local n = min(left, maxStack)
                    BuyMerchantItem(m.index, n)
                    left = left - n
                end
            end
        end
    end
    ns.Later("refresh", 1, ns.Refresh)
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------
local function Default(t, k, v)
    if t[k] == nil then t[k] = v end
end

local function InitDB()
    PantryDB = PantryDB or {}
    PantryDB.vendor = PantryDB.vendor or {}
    PantryDB.notVendor = PantryDB.notVendor or {}
    PantryDB.settings = PantryDB.settings or {}
    PantryDB.minimap = PantryDB.minimap or {}
    local S = PantryDB.settings
    Default(S, "notify", true)
    Default(S, "showAlmost", true)
    Default(S, "showUnlearned", true)
    Default(S, "showVendorOnly", false)
    Default(S, "scale", 1)
    S.collapsed = S.collapsed or {}
    Default(PantryDB.minimap, "angle", 220)
    Default(PantryDB.minimap, "hide", false)
    PantryCharDB = PantryCharDB or {}
    PantryCharDB.recipes = PantryCharDB.recipes or {}
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")

ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        InitDB()
        if ns.OnInit then ns.OnInit() end
    elseif event == "PLAYER_LOGIN" then
        C_Timer.After(5, ns.Refresh) -- sets the baseline silently
    elseif event == "BAG_UPDATE_DELAYED" then
        ns.Later("refresh", 0.5, ns.Refresh)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if ns.frame and ns.frame:IsShown() then ns.Later("refresh", 0.5, ns.Refresh) end
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE"
        or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
        ns.Later("scan", 0.5, function() ns.Scan(false) end)
    elseif event == "NEW_RECIPE_LEARNED" then
        local rec = arg1 and PantryCharDB.recipes["r" .. arg1]
        if rec then
            rec.learned = true
            rec.source = nil
        end
        ns.Later("scan", 0.5, function() ns.Scan(false) end)
        ns.Later("refresh", 0.6, ns.Refresh)
    elseif event == "MERCHANT_SHOW" then
        C_Timer.After(0.2, ScanMerchant)
    elseif event == "MERCHANT_CLOSED" then
        ns.merchant = nil
        if ns.frame and ns.frame:IsShown() then ns.Refresh() end
    end
end)

for _, e in ipairs({
    "ADDON_LOADED", "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED",
    "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
    "NEW_RECIPE_LEARNED", "MERCHANT_SHOW", "MERCHANT_CLOSED",
}) do
    pcall(ev.RegisterEvent, ev, e)
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_PANTRY1 = "/pantry"
SlashCmdList.PANTRY = function(msg)
    local cmd, rest = (msg or ""):match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "" then
        ns.Toggle()
    elseif cmd == "scan" then
        warnedNoData = false
        ns.Scan(true)
    elseif cmd == "notify" then
        PantryDB.settings.notify = not PantryDB.settings.notify
        Print("chat notices " .. (PantryDB.settings.notify and "on." or "off."))
        if ns.SyncChecks then ns.SyncChecks() end
    elseif cmd == "minimap" then
        PantryDB.minimap.hide = not PantryDB.minimap.hide
        if ns.ApplyMinimap then ns.ApplyMinimap() end
        Print("minimap button " .. (PantryDB.minimap.hide and "hidden." or "shown."))
    elseif cmd == "scale" then
        local v = tonumber(rest)
        if not v or v < 0.6 or v > 2 then
            Print("usage: /pantry scale 1.2  (between 0.6 and 2, now " .. PantryDB.settings.scale .. ")")
            return
        end
        PantryDB.settings.scale = v
        if ns.ApplyScale then ns.ApplyScale() end
    elseif cmd == "vendor" then
        local id = ItemIDFromLink(rest) or tonumber(rest)
        if not id then
            Print("usage: /pantry vendor <shift-click an item>")
            return
        end
        if ns.IsVendor(id) then
            PantryDB.vendor[id] = nil
            PantryDB.notVendor[id] = true
            Print(ns.ItemName(id) .. " now counts as a |cffff8080farmed|r ingredient.")
        else
            PantryDB.notVendor[id] = nil
            PantryDB.vendor[id] = true
            Print(ns.ItemName(id) .. " now counts as a |cff88ccffvendor|r item.")
        end
        ns.Refresh()
    elseif cmd == "reset" then
        PantryCharDB.recipes = {}
        Print("forgot this character's recipes. Open your Cooking window to relearn them.")
        ns.Refresh()
    else
        Print("commands:")
        Print("  /pantry - show or hide the window")
        Print("  /pantry scan - re-read recipes (Cooking window open)")
        Print("  /pantry notify - turn 'you can now cook' notices on/off")
        Print("  /pantry minimap - show/hide the minimap button")
        Print("  /pantry scale 1.2 - make the window bigger or smaller")
        Print("  /pantry vendor <item> - toggle whether an item counts as a vendor item")
        Print("  /pantry reset - forget this character's recipes")
    end
end

-- Addon compartment (the addons dropdown on the minimap, if the client has it)
function Pantry_OnAddonCompartmentClick()
    ns.Toggle()
end
