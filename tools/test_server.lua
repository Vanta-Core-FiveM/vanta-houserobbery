-- Tests for vanta-houserobbery's server, run with stock Lua 5.4 against fake natives and a fake Vanta Core.
-- Usage (from the repo root): lua tools/test_server.lua
local failures, passes = 0, 0
local realPrint = print
local function check(name, cond, detail)
    if cond then passes = passes + 1 else
        failures = failures + 1
        realPrint('FAIL ' .. name .. (detail ~= nil and (': ' .. tostring(detail)) or ''))
    end
end
print = function() end

local function loadFile(path)
    local f = assert(io.open(path, 'rb'))
    local src = f:read('a'):gsub('`([^`\n]*)`', "joaat('%1')"):gsub('([%w_%.%[%]\'"]+)%s*([%+%-%*/])=%s*', '%1 = %1 %2 ')
    f:close()
    assert(load(src, '@' .. path, 't', _G))()
end

-- ── natives ──
local V = {}
V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, V) end
V.__add = function(a, b) return setmetatable({ x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }, V) end
V.__len = function(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
function vector4(x, y, z, w) return setmetatable({ x = x, y = y, z = z, w = w }, V) end
local now = 100000
function GetGameTimer() return now end
function CreateThread() end
function SetTimeout(_, fn) fn() end
function GetConvar(_, d) return d end
local rolls = {}
math.random = function(a, b)
    if a and b then return b end              -- amounts: always the maximum
    if a then return 1 end                     -- picks from a list: the first
    local r = table.remove(rolls, 1)
    return r or 0.99                           -- chances: no unless told otherwise
end

local positions = {}
function GetPlayerPed(id) return positions[tonumber(id)] and (1000 + tonumber(id)) or 0 end
function GetEntityCoords(ped) return positions[ped - 1000] end

local sent, alerts, net, callbacks = {}, {}, {}, {}
function TriggerClientEvent(name, target, ...) sent[#sent + 1] = { name = name, target = target, args = { ... } } end
function TriggerEvent(name, ...) if name == 'vanta-policejob:server:Alert' then alerts[#alerts + 1] = { ... } end end
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler() end
local hour = 12
function GetResourceState(name) return name == 'vanta-weathersync' and 'started' or 'missing' end

-- ── fake core and inventory ──
local players, notes, items = {}, {}, {}
local police = 0
local inventory = {
    HasItem = function(_, src, name, n) return ((items[src] or {})[name] or 0) >= (n or 1) end,
    RemoveItem = function(_, src, name, n) items[src][name] = items[src][name] - (n or 1) return true end,
    AddItem = function(_, src, name, n) items[src][name] = (items[src][name] or 0) + n return true end,
}
local Core = {
    Functions = {}, Config = { Integrations = { Inventory = 'vanta-inventory' } },
    Shared = { Items = setmetatable({ weapon_golfclub = { name = 'weapon_golfclub', unique = true } }, { __index = function(_, k) return { name = k } end }) },
}
function Core.Functions.GetPlayer(id) return players[id] end
function Core.Functions.GetDutyCount(job) return job == 'police' and police or 0 end
function Core.Functions.Notify(id, text, kind) notes[#notes + 1] = { id = id, text = text, kind = kind } end
function Core.Functions.CreateCallback(name, fn) callbacks[name] = fn end
exports = setmetatable({}, {
    __call = function() end,
    __index = function(_, name)
        if name == 'vanta-core' then return { GetCoreObject = function() return Core end } end
        if name == 'vanta-inventory' then return inventory end
        if name == 'vanta-weathersync' then return { getTime = function() return hour, 0 end } end
    end,
})

local function join(id, pos)
    players[id] = { PlayerData = { citizenid = 'C' .. id } }
    positions[id] = pos
    items[id] = {}
end

local function from(src, name, ...) _G.source = src net[name](...) _G.source = nil end
local function call(src, name, ...)
    local r
    callbacks[name](src, function(v) r = v end, ...)
    return r
end
local function lastNote(id) for i = #notes, 1, -1 do if notes[i].id == id then return notes[i].text end end end

loadFile('../vanta-core/shared/locale.lua')
loadFile('locales/en.lua')
loadFile('config.lua')
loadFile('server/main.lua')
local HR = HouseRobbery

local HOUSE = 'grove1'
local DOOR = vector3(Config.Houses[HOUSE].coords.x, Config.Houses[HOUSE].coords.y, Config.Houses[HOUSE].coords.z)
join(1, DOOR)
join(2, DOOR)
join(3, vector3(0, 0, 0))
Config.PoliceOnDutyRequired = 1

-- ── the old holes ──
for _, name in ipairs({ 'qb-houserobbery:server:enterHouse', 'qb-houserobbery:server:searchFurniture', 'qb-houserobbery:server:SetBusyState',
    'qb-houserobbery:server:removeLockpick', 'qb-houserobbery:server:removeAdvancedLockpick' }) do
    check('no client event ' .. name .. ' (qb opened houses, paid loot or set state on the client\'s word)', net[name] == nil)
end
for name in pairs(net) do check('only vanta events: ' .. name, name:find('^vanta%-houserobbery:server:') ~= nil) end
check('no callback hands out the whole house config', callbacks['qb-houserobbery:server:GetHouseConfig'] == nil)

from(1, 'vanta-houserobbery:server:Enter', HOUSE)
check('a closed house can\'t be entered (qb opened any house for any client)', HR.Inside(1) == nil and not HR.IsOpen(HOUSE))

-- ── breaking in ──
items[1].lockpick = 2
check('no police on duty, no break-in (qb checked on the client)', call(1, 'vanta-houserobbery:server:StartPick', HOUSE, false) == nil and lastNote(1) == Lang:t('error.not_enough_police'))
police = 1
hour = 3
check('not at night when LimitTime is on (qb never enforced it)', call(1, 'vanta-houserobbery:server:StartPick', HOUSE, false) == nil and lastNote(1) == Lang:t('error.not_allowed_time'))
hour = 12
check('a normal lockpick needs a screwdriver set', call(1, 'vanta-houserobbery:server:StartPick', HOUSE, false) == nil and lastNote(1) == Lang:t('error.missing_something'))
items[1].screwdriverset = 1
check('an advanced pick you don\'t have is refused', call(1, 'vanta-houserobbery:server:StartPick', HOUSE, true) == nil)
items[3].lockpick, items[3].screwdriverset = 1, 1
check('not from across the map', call(3, 'vanta-houserobbery:server:StartPick', HOUSE, false) == nil)
check('an unknown house is refused', call(1, 'vanta-houserobbery:server:StartPick', 'nowhere', false) == nil)
rolls = { 0.1 } -- the alert roll
check('with the items, police and daylight', call(1, 'vanta-houserobbery:server:StartPick', HOUSE, false) == 'medium')
check('the alert is rolled and sent by the server with the door\'s coords', #alerts == 1 and #(alerts[1][3] - DOOR) < 0.01)
check('the skill check can\'t be answered instantly', call(1, 'vanta-houserobbery:server:PickResult', true) == false and not HR.IsOpen(HOUSE))

now = now + 5000
call(1, 'vanta-houserobbery:server:StartPick', HOUSE, false)
now = now + 1500
rolls = { 0.1 }
check('a failed pick opens nothing', call(1, 'vanta-houserobbery:server:PickResult', false) == false and not HR.IsOpen(HOUSE))
check('and can break the pick (rolled on the server)', items[1].lockpick == 1)
check('one try every few seconds', call(1, 'vanta-houserobbery:server:StartPick', HOUSE, false) == nil)

now = now + 5000
call(1, 'vanta-houserobbery:server:StartPick', HOUSE, false)
now = now + 1500
check('a good pick opens the house', call(1, 'vanta-houserobbery:server:PickResult', true) == true and HR.IsOpen(HOUSE))
check('nobody is inside until they go in', HR.Inside(1) == nil)
from(3, 'vanta-houserobbery:server:Enter', HOUSE)
check('you can\'t walk in from across the map', HR.Inside(3) == nil)
from(1, 'vanta-houserobbery:server:Enter', HOUSE)
check('the robber goes in', HR.Inside(1) == HOUSE)
now = now + 5000
check('an open door can\'t be picked again', call(2, 'vanta-houserobbery:server:StartPick', HOUSE, false) == nil)
from(2, 'vanta-houserobbery:server:Enter', HOUSE)
check('a friend can follow through the open door', HR.Inside(2) == HOUSE)

-- ── searching ──
local spot1 = HR.FurnitureCoords(HOUSE, 1)
check('the furniture is under the house', spot1 and math.abs(spot1.z - (DOOR.z - Config.MinZOffset + 1.0)) < 0.01)
check('searching from the front door does nothing (you\'re not in the interior)', call(1, 'vanta-houserobbery:server:StartSearch', 1) == nil)
positions[1] = spot1
positions[3] = spot1
check('someone who never went in can\'t search (qb only checked within 45 m of the door)', call(3, 'vanta-houserobbery:server:StartSearch', 1) == nil)
check('a cupboard that doesn\'t exist', call(1, 'vanta-houserobbery:server:StartSearch', 99) == nil)
Config.Rewards[1].cabin = { { item = 'plastic', min = 1, max = 3 } }
check('searching a cupboard', call(1, 'vanta-houserobbery:server:StartSearch', 1) == Config.Search.Difficulty)
positions[2] = spot1
check('two people can\'t search the same cupboard', call(2, 'vanta-houserobbery:server:StartSearch', 1) == nil and lastNote(2) == Lang:t('info.hsearch'))
check('the search can\'t be answered instantly', call(1, 'vanta-houserobbery:server:SearchResult', true) == false)
now = now + 3000
call(1, 'vanta-houserobbery:server:StartSearch', 1)
now = now + 1500
check('a finished search pays out', call(1, 'vanta-houserobbery:server:SearchResult', true) == true)
check('loot comes from the server config (count and amount rolled there)', items[1].plastic == Config.Search.Items.max * 3)
now = now + 3000
check('a searched cupboard is empty for everyone', call(2, 'vanta-houserobbery:server:StartSearch', 1) == nil and lastNote(2) == Lang:t('info.hsempty'))
check('and searching it again pays nothing', call(1, 'vanta-houserobbery:server:StartSearch', 1) == nil)

positions[2] = HR.FurnitureCoords(HOUSE, 2)
now = now + 3000
call(2, 'vanta-houserobbery:server:StartSearch', 2)
now = now + 1500
positions[2] = DOOR
check('walking off before the search ends pays nothing', call(2, 'vanta-houserobbery:server:SearchResult', true) == false)
positions[2] = HR.FurnitureCoords(HOUSE, 2)
now = now + 3000
call(2, 'vanta-houserobbery:server:StartSearch', 2)
now = now + 1500
check('a failed search pays nothing and leaves it for later', call(2, 'vanta-houserobbery:server:SearchResult', false) == false)
now = now + 3000
check('so it can be tried again', call(2, 'vanta-houserobbery:server:StartSearch', 2) ~= nil)
from(2, 'vanta-houserobbery:server:Cancel')

-- unique items come one at a time
Config.Rewards[1].cabin = { { item = 'weapon_golfclub', min = 1, max = 5 } }
positions[1] = HR.FurnitureCoords(HOUSE, 5)
now = now + 3000
call(1, 'vanta-houserobbery:server:StartSearch', 5)
now = now + 1500
call(1, 'vanta-houserobbery:server:SearchResult', true)
check('unique items are given one each', items[1].weapon_golfclub == Config.Search.Items.max)

-- leaving
from(1, 'vanta-houserobbery:server:Leave')
check('leaving', HR.Inside(1) == nil)
positions[1] = HR.FurnitureCoords(HOUSE, 6)
now = now + 3000
check('after leaving you can\'t search from outside', call(1, 'vanta-houserobbery:server:StartSearch', 6) == nil)

-- closing
now = now + Config.TimeToCloseDoors * 60000
HR.Tick()
check('the house closes after its time', not HR.IsOpen(HOUSE))
positions[2] = HR.FurnitureCoords(HOUSE, 6)
check('nothing can be searched in a closed house', call(2, 'vanta-houserobbery:server:StartSearch', 6) == nil)
local status = call(3, 'vanta-houserobbery:server:Status')
check('the status only lists open houses', next(status) == nil)

-- ── the client files at least parse (they need the game to run) ──
for _, file in ipairs({ 'client/main.lua', 'lib/client.lua', 'fxmanifest.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local ok, err = load(f:read('a'), '@' .. file)
    f:close()
    check('syntax ' .. file, ok ~= nil, err)
end

-- ── every text key exists ──
for _, file in ipairs({ 'server/main.lua', 'client/main.lua', 'lib/client.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a')
    f:close()
    for key in src:gmatch("Lang:t%('([%w_%.]+)'") do
        if key:sub(-1) ~= '.' then check('English has ' .. key, Lang:t(key) ~= key) end
    end
end
for _, list in pairs(Config.Furniture) do
    for _, spot in ipairs(list) do check('English has searching.' .. spot.label, Lang:t('searching.' .. spot.label) ~= 'searching.' .. spot.label) end
end
for name, house in pairs(Config.Houses) do
    check('house ' .. name .. ' has furniture and rewards for its tier', Config.Furniture[house.tier] ~= nil and Config.Rewards[house.tier] ~= nil)
end

realPrint(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
