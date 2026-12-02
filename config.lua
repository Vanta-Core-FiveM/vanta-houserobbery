Config = {}

-- vanta-target on the doors and cupboards; the [E] prompts are used when it's off (UseTarget false) or missing
Config.UseTarget = GetConvar('UseTarget', 'true') ~= 'false' and GetResourceState('vanta-target') ~= 'missing'

Config.PoliceOnDutyRequired = 0          -- police on duty needed to break into a house (counted on the server)
Config.PoliceJob = 'police'
Config.ChanceToAlertPolice = 0.20        -- chance a break-in alerts the police
-- Sent on the server as TriggerEvent(Config.PoliceAlertEvent, source, message, coords) (vanta-policejob listens)
Config.PoliceAlertEvent = 'vanta-policejob:server:Alert'

Config.LimitTime = true                  -- only between these in-game hours (from vanta-weathersync's clock)
Config.MinimumTime = 6
Config.MaximumTime = 22

Config.TimeToCloseDoors = 25             -- minutes a house stays open (and searched spots stay empty) after a break-in
Config.RequireScrewdriver = true         -- a normal lockpick also needs a screwdriverset (the advanced one doesn't)
Config.Lockpick = {
    Distance = 1.5,                      -- how close to the door
    RetryDelay = 3000,                   -- ms between attempts per player
    Difficulty = { lockpick = 'medium', advancedlockpick = 'easy' },
    BreakChance = { lockpick = 0.30, advancedlockpick = 0.15 }, -- when the skill check fails
}
Config.Search = {
    Distance = 1.0,                      -- how close to a cupboard (the server allows a little more for lag)
    Difficulty = 'easy',
    RetryDelay = 2000,
    Items = { min = 0, max = 3 },        -- how many rewards a search rolls
}

-- The robbery interior: spawned this far under the house by the interior resource (qb-interior's
-- CreateHouseRobbery / DespawnInterior exports).
Config.InteriorResource = 'vanta-interior'
Config.MinZOffset = 45

Config.Rewards = {
    { -- house tier 1
        ['cabin'] = {
            { item = 'plastic',         min = 1, max = 3 },
            { item = 'diamond_ring',    min = 1, max = 1 },
            { item = 'goldchain',       min = 1, max = 1 },
            { item = 'weed_skunk',      min = 1, max = 3 },
            { item = 'thermite',        min = 1, max = 1 },
            { item = 'cryptostick',     min = 1, max = 1 },
            { item = 'weapon_golfclub', min = 1, max = 1 },
        },
        ['kitchen'] = {
            { item = 'tosti',     min = 1, max = 3 },
            { item = 'sandwich',  min = 1, max = 2 },
            { item = 'goldchain', min = 1, max = 1 },
        },
        ['chest'] = {
            { item = 'plastic',             min = 1, max = 4 },
            { item = 'rolex',               min = 1, max = 2 },
            { item = 'diamond_ring',        min = 1, max = 1 },
            { item = 'goldchain',           min = 1, max = 1 },
            { item = 'weed_skunk',          min = 1, max = 5 },
            { item = 'thermite',            min = 1, max = 1 },
            { item = 'cryptostick',         min = 1, max = 1 },
            { item = 'weapon_combatpistol', min = 1, max = 1 },
        },
        ['livingroom'] = {
            { item = 'plastic',      min = 1, max = 4 },
            { item = 'rolex',        min = 1, max = 1 },
            { item = 'diamond_ring', min = 1, max = 1 },
            { item = 'goldchain',    min = 1, max = 1 },
            { item = 'thermite',     min = 1, max = 1 },
            { item = 'cryptostick',  min = 1, max = 1 },
            { item = 'tablet',       min = 1, max = 1 },
            { item = 'pistol_ammo',  min = 1, max = 3 },
        },
    },
}

-- What can be searched inside, per tier, as offsets from the house's coords (minus Config.MinZOffset).
-- label is a key under 'searching' in the locales.
Config.Furniture = {
    [1] = {
        { type = 'cabin',      coords = vector3(4.15, 7.82, 1.0),   label = 'search_bcabinet' },
        { type = 'cabin',      coords = vector3(5.95, 9.34, 1.0),   label = 'search_closet' },
        { type = 'kitchen',    coords = vector3(-1.03, 0.78, 1.0),  label = 'search_kcabinet' },
        { type = 'chest',      coords = vector3(6.904, 3.987, 1.0), label = 'search_chest' },
        { type = 'cabin',      coords = vector3(0.933, 1.254, 1.0), label = 'search_chest' },
        { type = 'cabin',      coords = vector3(6.19, 3.35, 1.0),   label = 'search_cabinet' },
        { type = 'kitchen',    coords = vector3(-2.20, -0.30, 1.0), label = 'search_kcabinet' },
        { type = 'kitchen',    coords = vector3(-4.35, -0.64, 1.0), label = 'search_shelves' },
        { type = 'livingroom', coords = vector3(-6.90, 4.42, 1.0),  label = 'search_shelves' },
        { type = 'livingroom', coords = vector3(-6.98, 7.91, 1.0),  label = 'search_shelves' },
    },
}

-- Front doors (coords: where you stand to pick the lock, w is the heading when you come back out)
Config.Houses = {
    ['perfectdrive1'] = { coords = vector4(-784.72, 459.77, 100.39, 34.89), tier = 1 },
    ['perfectdrive2'] = { coords = vector4(-762.21, 430.96, 100.2, 198.27), tier = 1 },
    ['perfectdrive3'] = { coords = vector4(-678.01, 512.13, 113.53, 12.05), tier = 1 },
    ['perfectdrive4'] = { coords = vector4(-640.92, 520.61, 109.88, 9.94), tier = 1 },
    ['perfectdrive5'] = { coords = vector4(-622.84, 488.88, 108.88, 186.87), tier = 1 },
    ['perfectdrive6'] = { coords = vector4(-595.55, 530.28, 107.75, 13.0), tier = 1 },
    ['miltonroad1'] = { coords = vector4(-536.67, 477.36, 103.19, 235.55), tier = 1 },
    ['miltonroad2'] = { coords = vector4(-526.64, 516.97, 112.94, 226.17), tier = 1 },
    ['miltonroad3'] = { coords = vector4(-554.48, 541.26, 110.71, 338.6), tier = 1 },
    ['miltonroad4'] = { coords = vector4(-500.82, 551.92, 120.6, 159.51), tier = 1 },
    ['didiondrive1'] = { coords = vector4(-418.09, 568.99, 125.06, 333.59), tier = 1 },
    ['didiondrive2'] = { coords = vector4(-411.06, 529.18, 122.18, 167.27), tier = 1 },
    ['didiondrive3'] = { coords = vector4(-348.73, 514.95, 120.65, 316.96), tier = 1 },
    ['didiondrive4'] = { coords = vector4(-355.93, 469.76, 112.65, 104.28), tier = 1 },
    ['hillcrest1'] = { coords = vector4(-908.66, 693.67, 151.44, 104.28), tier = 1 },
    ['hillcrest2'] = { coords = vector4(-951.28, 682.65, 153.58, 177.85), tier = 1 },
    ['hillcrest3'] = { coords = vector4(-1056.34, 761.34, 167.32, 92.27), tier = 1 },
    ['northsheldon1'] = { coords = vector4(-1130.87, 784.44, 163.89, 56.39), tier = 1 },
    ['northsheldon2'] = { coords = vector4(-1117.77, 761.48, 164.29, 205.7), tier = 1 },
    ['northsheldon3'] = { coords = vector4(-1065.02, 772.17, 170.06, 179.03), tier = 1 },
    ['northsheldon4'] = { coords = vector4(-962.7, 814.09, 177.57, 0.44), tier = 1 },
    ['northsheldon5'] = { coords = vector4(-867.34, 785.0, 191.93, 182.44), tier = 1 },
    ['wildoats1'] = { coords = vector4(80.09, 486.26, 148.2, 25.28), tier = 1 },
    ['wildoats2'] = { coords = vector4(57.56, 449.68, 147.03, 147.72), tier = 1 },
    ['wildoats3'] = { coords = vector4(-110.05, 501.83, 143.38, 171.41), tier = 1 },
    ['jamestown1'] = { coords = vector4(385.18, -1881.78, 26.03, 40.83), tier = 1 },
    ['jamestown2'] = { coords = vector4(412.47, -1856.38, 27.32, 129.24), tier = 1 },
    ['jamestown3'] = { coords = vector4(427.21, -1842.09, 28.46, 134.19), tier = 1 },
    ['roylow1'] = { coords = vector4(348.77, -1820.95, 28.89, 135.8), tier = 1 },
    ['roylow2'] = { coords = vector4(329.42, -1845.8, 27.75, 228.98), tier = 1 },
    ['roylow3'] = { coords = vector4(320.27, -1854.06, 27.51, 225.09), tier = 1 },
    ['covenant1'] = { coords = vector4(192.29, -1883.23, 25.06, 326.47), tier = 1 },
    ['covenant2'] = { coords = vector4(171.52, -1871.53, 24.4, 245.19), tier = 1 },
    ['covenant3'] = { coords = vector4(128.24, -1897.02, 23.67, 239.54), tier = 1 },
    ['covenant4'] = { coords = vector4(130.6, -1853.22, 25.23, 329.64), tier = 1 },
    ['grove1'] = { coords = vector4(76.36, -1948.1, 21.17, 44.97), tier = 1 },
    ['grove2'] = { coords = vector4(101.03, -1912.16, 21.41, 331.84), tier = 1 },
    ['grove3'] = { coords = vector4(126.73, -1930.12, 21.38, 210.98), tier = 1 },
    ['grove4'] = { coords = vector4(114.25, -1961.19, 21.33, 198.18), tier = 1 },
    ['prosperity1'] = { coords = vector4(-1076.33, -1026.96, 4.54, 118.14), tier = 1 },
    ['prosperity2'] = { coords = vector4(-1064.64, -1057.42, 6.41, 115.35), tier = 1 },
    ['prosperity3'] = { coords = vector4(-1063.77, -1054.99, 2.15, 120.47), tier = 1 },
    ['prosperity4'] = { coords = vector4(-1054.07, -1000.2, 6.41, 296.69), tier = 1 },
    ['prosperity5'] = { coords = vector4(-985.89, -1121.74, 4.55, 297.63), tier = 1 },
    ['prosperity6'] = { coords = vector4(-1024.42, -1140.0, 2.75, 213.84), tier = 1 },
    ['prosperity7'] = { coords = vector4(-1074.13, -1152.73, 2.16, 118.65), tier = 1 },
    ['prosperity8'] = { coords = vector4(-1063.57, -1160.35, 2.75, 210.36), tier = 1 },
    ['prosperity10'] = { coords = vector4(-869.53, -1103.41, 6.45, 29.2), tier = 1 },
    ['prosperity11'] = { coords = vector4(-869.07, -1105.48, 2.49, 25.76), tier = 1 },
    ['grapeseed1'] = { coords = vector4(1662.07, 4776.19, 42.07, 92.92), tier = 1 },
    ['grapeseed2'] = { coords = vector4(1664.04, 4739.68, 42.01, 111.19), tier = 1 },
    ['paleto1'] = { coords = vector4(-360.24, 6260.61, 31.9, 136.27), tier = 1 },
    ['paleto2'] = { coords = vector4(-366.57, 6214.12, 31.84, 317.03), tier = 1 },
    ['paleto3'] = { coords = vector4(-447.87, 6260.25, 30.05, 338.35), tier = 1 },
    ['paleto4'] = { coords = vector4(-245.99, 6414.45, 31.46, 305.54), tier = 1 },
    ['paleto5'] = { coords = vector4(-9.59, 6654.23, 31.7, 31.66), tier = 1 },
    ['paleto6'] = { coords = vector4(25.1, 6601.76, 32.47, 133.36), tier = 1 },
    ['paletoHotels1'] = { coords = vector4(-159.84, 6432.65, 31.93, 310.91), tier = 1 },
    ['paletoHotels2'] = { coords = vector4(-149.98, 6416.07, 31.92, 225.27), tier = 1 },
}
