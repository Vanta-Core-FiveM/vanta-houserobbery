-- vanta-houserobbery server. It owns every house: whether it's been broken into and until when, who is
-- inside, which cupboards have been searched or are being searched, and all the loot. Clients only ask to
-- start a step and say when the skill check is done; the server checks the time of day, police on duty,
-- distance, items, timing and attempts, and rolls the rewards itself.

Core = exports['vanta-core']:GetCoreObject()
AddEventHandler('Vanta:Server:UpdateObject', function() Core = exports['vanta-core']:GetCoreObject() end)

local houses = {}  -- [name] = { openUntil = ms, searched = { [i] = true }, busy = { [i] = src } }
local inside = {}  -- [src] = house name the player went into
local pending = {} -- [src] = { kind = 'pick'|'search', house, index, startedAt, item }
local lastTry = {} -- [src] = { pick = ms, search = ms }
local alertAt = {} -- [house] = ms

local HR = {}
HouseRobbery = HR -- for the tests

local MIN_SKILL_TIME = 1500 -- ms: the skill check can't be played faster than this

local function now() return GetGameTimer() end
local function inventory() return exports[Core.Config.Integrations and Core.Config.Integrations.Inventory or 'vanta-inventory'] end

local function notify(src, key, kind, subs)
    Core.Functions.Notify(src, Lang:t(key, subs), kind or 'primary')
end

local function itemBox(src, name, kind)
    local item = Core.Shared.Items[name]
    if item then TriggerClientEvent('vanta-inventory:client:ItemBox', src, item, kind) end
end

local function hasItem(src, name)
    local ok, has = pcall(function() return inventory():HasItem(src, name, 1) end)
    return ok and has == true
end

local function coordsOf(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped)
end

local function doorOf(name) local c = Config.Houses[name].coords return vector3(c.x, c.y, c.z) end

local function atDoor(src, name)
    local here = coordsOf(src)
    return here ~= nil and #(here - doorOf(name)) <= Config.Lockpick.Distance + 1.0
end

--- Where a cupboard is in the interior spawned under the house.
function HR.FurnitureCoords(name, index)
    local house = Config.Houses[name]
    local spot = Config.Furniture[house.tier] and Config.Furniture[house.tier][index]
    if not spot then return nil end
    return vector3(house.coords.x + spot.coords.x, house.coords.y + spot.coords.y, house.coords.z - Config.MinZOffset + spot.coords.z)
end

local function state(name)
    houses[name] = houses[name] or { openUntil = 0, searched = {}, busy = {} }
    return houses[name]
end

function HR.IsOpen(name) return houses[name] ~= nil and houses[name].openUntil > now() end
function HR.Inside(src) return inside[src] end

local function rateLimited(src, kind, delay)
    lastTry[src] = lastTry[src] or {}
    if lastTry[src][kind] and now() - lastTry[src][kind] < delay then return true end
    lastTry[src][kind] = now()
    return false
end

local function allowedHour()
    if not Config.LimitTime or GetResourceState('vanta-weathersync') ~= 'started' then return true end
    local ok, hour = pcall(function() return exports['vanta-weathersync']:getTime() end)
    if not ok or type(hour) ~= 'number' then return true end
    return hour >= Config.MinimumTime and hour <= Config.MaximumTime
end

local function alert(src, name)
    local t = now()
    if alertAt[name] and t - alertAt[name] < Config.TimeToCloseDoors * 60000 then return end
    if math.random() > Config.ChanceToAlertPolice then return end
    alertAt[name] = t
    TriggerEvent(Config.PoliceAlertEvent, src, Lang:t('info.palert'), doorOf(name))
end

-- ── Breaking in ────────────────────────────────────────────────────────────

--- Which item picks this lock, or nil (with a message) if the player can't.
local function pickItem(src, advanced)
    if advanced then return hasItem(src, 'advancedlockpick') and 'advancedlockpick' or nil end
    if not hasItem(src, 'lockpick') then return nil end
    if Config.RequireScrewdriver and not hasItem(src, 'screwdriverset') then
        notify(src, 'error.missing_something', 'error')
        return nil
    end
    return 'lockpick'
end

--- Starts picking a front door. Returns the skill check difficulty, or nil if not allowed.
function HR.StartPick(src, name, advanced)
    if type(name) ~= 'string' or not Config.Houses[name] or pending[src] or inside[src] then return nil end
    if not atDoor(src, name) then return nil end
    if HR.IsOpen(name) then return notify(src, 'error.door_open', 'error') end
    if not allowedHour() then return notify(src, 'error.not_allowed_time', 'error') end
    if Core.Functions.GetDutyCount(Config.PoliceJob) < Config.PoliceOnDutyRequired then return notify(src, 'error.not_enough_police', 'error') end
    local item = pickItem(src, advanced)
    if not item then return nil end
    if rateLimited(src, 'pick', Config.Lockpick.RetryDelay) then return nil end
    pending[src] = { kind = 'pick', house = name, startedAt = now(), item = item }
    alert(src, name)
    return Config.Lockpick.Difficulty[item] or 'medium'
end

--- The skill check is over. On success the door opens for everyone for Config.TimeToCloseDoors minutes.
function HR.PickResult(src, success)
    local p = pending[src]
    if not p or p.kind ~= 'pick' then return false end
    pending[src] = nil
    if now() - p.startedAt < MIN_SKILL_TIME - 300 then return false end
    if not atDoor(src, p.house) or not hasItem(src, p.item) then return false end
    if success ~= true then
        if math.random() <= (Config.Lockpick.BreakChance[p.item] or 0.3) then
            pcall(function() inventory():RemoveItem(src, p.item, 1, false, 'vanta-houserobbery:lockpick') end)
            itemBox(src, p.item, 'remove')
        end
        notify(src, 'error.didnt_work', 'error')
        return false
    end
    if not HR.IsOpen(p.house) then
        local s = state(p.house)
        s.openUntil = now() + Config.TimeToCloseDoors * 60000
        s.searched, s.busy = {}, {}
        TriggerClientEvent('vanta-houserobbery:client:House', -1, p.house, true, {})
    end
    notify(src, 'success.worked', 'success')
    return true
end

-- ── Inside ─────────────────────────────────────────────────────────────────

--- Going in through an open door.
function HR.Enter(src, name)
    if type(name) ~= 'string' or not Config.Houses[name] or inside[src] or not HR.IsOpen(name) then return false end
    if not atDoor(src, name) then return false end
    inside[src] = name
    TriggerClientEvent('vanta-houserobbery:client:Enter', src, name)
    return true
end

function HR.Leave(src)
    local name = inside[src]
    if not name then return false end
    inside[src] = nil
    HR.Cancel(src)
    TriggerClientEvent('vanta-houserobbery:client:Leave', src, name)
    return true
end

--- Starts searching a cupboard. Returns the skill check difficulty, or nil.
function HR.StartSearch(src, index)
    local name = inside[src]
    index = tonumber(index)
    if not name or not index or pending[src] or not HR.IsOpen(name) then return nil end
    local spot = HR.FurnitureCoords(name, index)
    if not spot then return nil end
    local here = coordsOf(src)
    if not here or #(here - spot) > Config.Search.Distance + 1.5 then return nil end
    local s = state(name)
    if s.searched[index] then return notify(src, 'info.hsempty', 'error') end
    if s.busy[index] then return notify(src, 'info.hsearch', 'error') end
    if rateLimited(src, 'search', Config.Search.RetryDelay) then return nil end
    s.busy[index] = src
    pending[src] = { kind = 'search', house = name, index = index, startedAt = now() }
    TriggerClientEvent('vanta-houserobbery:client:Busy', -1, name, index, true)
    return Config.Search.Difficulty
end

local function giveLoot(src, name, index)
    local house = Config.Houses[name]
    local kind = Config.Furniture[house.tier][index].type
    local list = Config.Rewards[house.tier] and Config.Rewards[house.tier][kind]
    local count = list and math.random(Config.Search.Items.min, Config.Search.Items.max) or 0
    if count == 0 then return notify(src, 'error.emty_box', 'error') end
    for _ = 1, count do
        local pick = list[math.random(1, #list)]
        local info = Core.Shared.Items[pick.item]
        if info then -- an item missing from vanta-core's list is skipped instead of erroring
            local amount = info.unique and 1 or math.random(pick.min, pick.max)
            local ok, added = pcall(function() return inventory():AddItem(src, pick.item, amount, false, false, 'vanta-houserobbery') end)
            if ok and added then itemBox(src, pick.item, 'add') end
        end
    end
end

--- The search's skill check is over. Success: the cupboard is emptied into the player's pockets.
function HR.SearchResult(src, success)
    local p = pending[src]
    if not p or p.kind ~= 'search' then return false end
    pending[src] = nil
    local s = state(p.house)
    if s.busy[p.index] == src then s.busy[p.index] = nil end
    TriggerClientEvent('vanta-houserobbery:client:Busy', -1, p.house, p.index, false)
    if now() - p.startedAt < MIN_SKILL_TIME - 300 then return false end
    if inside[src] ~= p.house or not HR.IsOpen(p.house) or s.searched[p.index] then return false end
    local here = coordsOf(src)
    if not here or #(here - HR.FurnitureCoords(p.house, p.index)) > Config.Search.Distance + 1.5 then return false end
    if success ~= true then
        notify(src, 'error.process_cancelled', 'error')
        return false
    end
    s.searched[p.index] = true
    TriggerClientEvent('vanta-houserobbery:client:Searched', -1, p.house, p.index)
    giveLoot(src, p.house, p.index)
    return true
end

function HR.Cancel(src)
    local p = pending[src]
    pending[src] = nil
    if p and p.kind == 'search' then
        local s = state(p.house)
        if s.busy[p.index] == src then
            s.busy[p.index] = nil
            TriggerClientEvent('vanta-houserobbery:client:Busy', -1, p.house, p.index, false)
        end
    end
end

--- Houses whose time is up close again, and their cupboards fill up.
function HR.Tick()
    local t = now()
    for name, s in pairs(houses) do
        if s.openUntil ~= 0 and s.openUntil <= t then
            s.openUntil, s.searched, s.busy = 0, {}, {}
            TriggerClientEvent('vanta-houserobbery:client:House', -1, name, false, {})
        end
    end
end

--- Open houses and their searched cupboards, for a client that just joined.
function HR.Status()
    local list = {}
    for name, s in pairs(houses) do
        if HR.IsOpen(name) then list[name] = s.searched end
    end
    return list
end

CreateThread(function()
    while true do
        Wait(15000)
        HR.Tick()
    end
end)

-- ── Events ─────────────────────────────────────────────────────────────────

Core.Functions.CreateCallback('vanta-houserobbery:server:Status', function(_, cb) cb(HR.Status()) end)

Core.Functions.CreateCallback('vanta-houserobbery:server:StartPick', function(source, cb, name, advanced)
    cb(HR.StartPick(source, name, advanced == true))
end)

Core.Functions.CreateCallback('vanta-houserobbery:server:PickResult', function(source, cb, success)
    cb(HR.PickResult(source, success == true))
end)

RegisterNetEvent('vanta-houserobbery:server:Enter', function(name) HR.Enter(source, name) end)
RegisterNetEvent('vanta-houserobbery:server:Leave', function() HR.Leave(source) end)

Core.Functions.CreateCallback('vanta-houserobbery:server:StartSearch', function(source, cb, index)
    cb(HR.StartSearch(source, index))
end)

Core.Functions.CreateCallback('vanta-houserobbery:server:SearchResult', function(source, cb, success)
    cb(HR.SearchResult(source, success == true))
end)

RegisterNetEvent('vanta-houserobbery:server:Cancel', function() HR.Cancel(source) end)

AddEventHandler('playerDropped', function()
    local src = source
    HR.Cancel(src)
    inside[src], lastTry[src] = nil, nil
end)
