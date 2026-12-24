local ADDON, ns = ...

-- Cooking reagents that are always sold by vendors (unlimited supply).
-- Pantry also learns every unlimited item a merchant sells when you open
-- their window, so this list only needs to cover the common ones.
-- You can add or remove items in game with:  /pantry vendor <shift-click item>
ns.BUILTIN_VENDOR = {
    [159]   = true, -- Refreshing Spring Water
    [1179]  = true, -- Ice Cold Milk
    [1205]  = true, -- Melon Juice
    [1645]  = true, -- Moonberry Juice
    [1708]  = true, -- Sweet Nectar
    [2596]  = true, -- Skin of Dwarven Stout
    [2665]  = true, -- Stormwind Seasoning Herbs
    [2678]  = true, -- Mild Spices
    [2692]  = true, -- Hot Spices
    [2894]  = true, -- Rhapsody Malt
    [3713]  = true, -- Soothing Spices
    [4536]  = true, -- Shiny Red Apple
    [8766]  = true, -- Morning Glory Dew
    [10284] = true, -- Simple Flour (WoW Forever)
    [17194] = true, -- Holiday Spices
    [17196] = true, -- Holiday Spirits
    [30817] = true, -- Simple Flour (later expansions)
    [43007] = true, -- Northern Spices
}
