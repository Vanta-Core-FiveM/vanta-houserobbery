-- vanta-houserobbery client: picking front doors, going in and out of the robbery interior and searching
-- cupboards. The server decides everything (time of day, police, items, distance, timing, loot); this side
-- shows the prompts, the skill check and the interior.

local open = {}        -- [house] = { [index] = true (searched) } for houses that are open
local busySpots = {}   -- [house] = { [index] = true } someone is searching it
local current = nil    -- the house we're inside
local interior = nil   -- { objects, offsets } from the interior resource
local busy = false
local addInsideTargets, removeInsideTargets -- vanta-target zones inside the interior (defined below search)

local function refresh()
    Core.Functions.TriggerCallback('vanta-houserobbery:server:Status', function(list) open = list or {} end)
end

RegisterNetEvent('Vanta:Client:OnPlayerLoaded', refresh)
AddEventHandler('onResourceStart', function(name)
    if name == GetCurrentResourceName() and LocalPlayer.state.isLoggedIn then refresh() end
end)

RegisterNetEvent('vanta-houserobbery:client:House', function(name, isOpen, searched)
    open[name] = isOpen and (searched or {}) or nil
    busySpots[name] = nil
end)

RegisterNetEvent('vanta-houserobbery:client:Searched', function(name, index)
    if open[name] then open[name][index] = true end
end)

RegisterNetEvent('vanta-houserobbery:client:Busy', function(name, index, isBusy)
    busySpots[name] = busySpots[name] or {}
    busySpots[name][index] = isBusy or nil
end)

local function nearestDoor(range)
    local here = GetEntityCoords(PlayerPedId())
    local best, bestDist
    for name, house in pairs(Config.Houses) do
        local d = #(here - house.coords.xyz)
        if d <= range and (not bestDist or d < bestDist) then best, bestDist = name, d end
    end
    return best
end

local function doorAnim()
    TriggerServerEvent('InteractSound_SV:PlayOnSource', 'houses_door_open', 0.25)
    if Util.LoadAnimDict('anim@heists@keycard@') then
        TaskPlayAnim(PlayerPedId(), 'anim@heists@keycard@', 'exit', 5.0, 1.0, -1, 16, 0, false, false, false)
        Wait(400)
        ClearPedTasks(PlayerPedId())
    end
end

-- ── Breaking in (vanta-smallresources sends this when a lockpick is used) ──
-- vanta-vehiclekeys listens too: we only act at a front door, it only acts next to a locked vehicle.

RegisterNetEvent('lockpicks:UseLockpick', function(advanced)
    if busy or current then return end
    local name = nearestDoor(Config.Lockpick.Distance)
    if not name then return end
    if open[name] then return Util.Notify(Lang:t('error.door_open'), 'error') end
    busy = true
    local difficulty = Core.Functions.TriggerCallback('vanta-houserobbery:server:StartPick', name, advanced == true)
    if not difficulty then busy = false return end
    local ped = PlayerPedId()
    if Util.LoadAnimDict('mp_missheist_countrybank@nervous') then
        TaskPlayAnim(ped, 'mp_missheist_countrybank@nervous', 'nervous_idle', 8.0, 8.0, -1, 49, 0.0, false, false, false)
    end
    local started = GetGameTimer()
    local success = Util.SkillCheck(difficulty, 'Lockpicking')
    local left = 1500 - (GetGameTimer() - started)
    if left > 0 then Wait(left) end
    StopAnimTask(ped, 'mp_missheist_countrybank@nervous', 'nervous_idle', 1.0)
    if Core.Functions.TriggerCallback('vanta-houserobbery:server:PickResult', success) then
        TriggerServerEvent('vanta-houserobbery:server:Enter', name)
    end
    busy = false
end)

-- ── Going in and out ───────────────────────────────────────────────────────

local function interiorOrigin(name)
    local c = Config.Houses[name].coords
    return vector3(c.x, c.y, c.z - Config.MinZOffset)
end

RegisterNetEvent('vanta-houserobbery:client:Enter', function(name)
    if current or not Config.Houses[name] then return end
    if GetResourceState(Config.InteriorResource) ~= 'started' then
        Util.Notify(Lang:t('error.no_interior'), 'error')
        return TriggerServerEvent('vanta-houserobbery:server:Leave')
    end
    doorAnim()
    Wait(250)
    local origin = interiorOrigin(name)
    local data = exports[Config.InteriorResource]:CreateHouseRobbery({ x = origin.x, y = origin.y, z = origin.z })
    if not data then return TriggerServerEvent('vanta-houserobbery:server:Leave') end
    interior = { objects = data[1], offsets = data[2] }
    current = name
    addInsideTargets(name)
    Wait(500)
    TriggerEvent('vanta-weathersync:client:DisableSync')
end)

RegisterNetEvent('vanta-houserobbery:client:Leave', function(name)
    if current ~= name then return end
    removeInsideTargets()
    local ped = PlayerPedId()
    doorAnim()
    Wait(250)
    DoScreenFadeOut(250)
    Wait(500)
    local door = Config.Houses[name].coords
    local function out()
        TriggerEvent('vanta-weathersync:client:EnableSync')
        Wait(250)
        SetEntityCoords(ped, door.x, door.y, door.z + 0.5, false, false, false, false)
        SetEntityHeading(ped, door.w)
        DoScreenFadeIn(250)
        current, interior = nil, nil
    end
    if interior and GetResourceState(Config.InteriorResource) == 'started' then
        exports[Config.InteriorResource]:DespawnInterior(interior.objects, out)
    else
        out()
    end
end)

-- ── Searching ──────────────────────────────────────────────────────────────

local function search(index)
    if busy then return end
    busy = true
    local difficulty = Core.Functions.TriggerCallback('vanta-houserobbery:server:StartSearch', index)
    if not difficulty then busy = false return end
    local ped = PlayerPedId()
    if math.random() <= 0.85 and not Core.Functions.IsWearingGloves() then
        TriggerServerEvent('evidence:server:CreateFingerDrop', GetEntityCoords(ped))
    end
    if Util.LoadAnimDict('creatures@rottweiler@tricks@') then
        TaskPlayAnim(ped, 'creatures@rottweiler@tricks@', 'petting_franklin', 8.0, 8.0, -1, 17, 0, false, false, false)
    end
    FreezeEntityPosition(ped, true)
    local started = GetGameTimer()
    local success = Util.SkillCheck(difficulty, Lang:t('info.hsearch'))
    local left = 1500 - (GetGameTimer() - started)
    if left > 0 then Wait(left) end
    ClearPedTasks(ped)
    FreezeEntityPosition(ped, false)
    Core.Functions.TriggerCallback('vanta-houserobbery:server:SearchResult', success)
    busy = false
end

-- ── vanta-target ───────────────────────────────────────────────────────────
-- Same events/callbacks as the [E] prompts below; canInteract mirrors their conditions (the server checks again).

local insideZones = {}

local function spotFree(i)
    return not busy and current ~= nil and not (open[current] and open[current][i])
        and not (busySpots[current] and busySpots[current][i])
end

function addInsideTargets(name)
    if not Config.UseTarget or not interior then return end
    removeInsideTargets()
    local origin = interiorOrigin(name)
    local exit = interior.offsets and interior.offsets.exit
    if exit then
        local pos = vector3(origin.x + exit.x, origin.y + exit.y, origin.z + exit.z)
        insideZones[#insideZones + 1] = 'houserobbery_exit'
        exports['vanta-target']:AddCircleZone('houserobbery_exit', pos, 1.0, { name = 'houserobbery_exit', debugPoly = false }, {
            options = { {
                icon = 'fas fa-door-open',
                label = Lang:t('target.leave'),
                canInteract = function() return not busy and current == name end,
                action = function() TriggerServerEvent('vanta-houserobbery:server:Leave') end,
            } },
            distance = 1.5,
        })
    end
    for i, spot in ipairs(Config.Furniture[Config.Houses[name].tier] or {}) do
        local zone = 'houserobbery_spot_' .. i
        insideZones[#insideZones + 1] = zone
        exports['vanta-target']:AddCircleZone(zone, origin + spot.coords, 0.6, { name = zone, debugPoly = false }, {
            options = { {
                icon = 'fas fa-magnifying-glass',
                label = Lang:t('searching.' .. spot.label),
                canInteract = function() return spotFree(i) end,
                action = function() CreateThread(function() search(i) end) end,
            } },
            distance = Config.Search.Distance,
        })
    end
end

function removeInsideTargets()
    if not Config.UseTarget then return end
    for _, zone in ipairs(insideZones) do exports['vanta-target']:RemoveZone(zone) end
    insideZones = {}
end

-- Front doors: "Enter house" once a house is open (the lockpick itself still comes from using the item)
CreateThread(function()
    if not Config.UseTarget then return end
    while GetResourceState('vanta-target') ~= 'started' do Wait(100) end
    for name, house in pairs(Config.Houses) do
        local zone = 'houserobbery_door_' .. name
        exports['vanta-target']:AddCircleZone(zone, house.coords.xyz, 1.0, { name = zone, debugPoly = false }, {
            options = { {
                icon = 'fas fa-door-open',
                label = Lang:t('target.enter'),
                canInteract = function() return not busy and not current and open[name] ~= nil end,
                action = function() TriggerServerEvent('vanta-houserobbery:server:Enter', name) end,
            } },
            distance = Config.Lockpick.Distance,
        })
    end
end)

-- ── Prompts ────────────────────────────────────────────────────────────────

local requiredItems = nil
local requiredShown = false

local function showRequired(show)
    if show == requiredShown then return end
    requiredShown = show
    if not requiredItems then
        requiredItems = {}
        for _, name in ipairs({ 'advancedlockpick', 'screwdriverset' }) do
            local item = Core.Shared.Items[name]
            if item then requiredItems[#requiredItems + 1] = { name = item.name, image = item.image } end
        end
    end
    TriggerEvent('vanta-inventory:client:requiredItems', requiredItems, show)
end

CreateThread(function()
    while true do
        local sleep = 1000
        if LocalPlayer.state.isLoggedIn then
            local ped = PlayerPedId()
            local here = GetEntityCoords(ped)
            if not current then
                local name = nearestDoor(Config.Lockpick.Distance)
                if name and open[name] then
                    showRequired(false)
                    if not Config.UseTarget then
                        sleep = 0
                        Util.DrawText3D(Config.Houses[name].coords.xyz, Lang:t('info.henter'))
                        if IsControlJustPressed(0, 38) and not busy then TriggerServerEvent('vanta-houserobbery:server:Enter', name) end
                    end
                else
                    showRequired(name ~= nil)
                end
            elseif interior then
                sleep = 0
                local origin = interiorOrigin(current)
                local exit = interior.offsets and interior.offsets.exit
                if exit and not Config.UseTarget then
                    local pos = vector3(origin.x + exit.x, origin.y + exit.y, origin.z + exit.z)
                    if #(here - pos) < 1.5 then
                        Util.DrawText3D(pos, Lang:t('info.hleave'))
                        if IsControlJustPressed(0, 38) and not busy then TriggerServerEvent('vanta-houserobbery:server:Leave') end
                    end
                end
                local spots = Config.Furniture[Config.Houses[current].tier] or {}
                for i, spot in ipairs(spots) do
                    local pos = origin + spot.coords
                    if #(here - pos) < Config.Search.Distance then
                        if open[current] and open[current][i] then
                            Util.DrawText3D(pos, Lang:t('info.hsempty'))
                        elseif busySpots[current] and busySpots[current][i] then
                            Util.DrawText3D(pos, Lang:t('info.hsearch'))
                        elseif not Config.UseTarget then -- with target the eye offers the search instead
                            Util.DrawText3D(pos, Lang:t('info.aint') .. Lang:t('searching.' .. spot.label))
                            if IsControlJustReleased(0, 38) and not busy then CreateThread(function() search(i) end) end
                        end
                    end
                end
            end
        end
        Wait(sleep)
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    if requiredShown then TriggerEvent('vanta-inventory:client:requiredItems', requiredItems, false) end
    if Config.UseTarget and GetResourceState('vanta-target') == 'started' then
        for house in pairs(Config.Houses) do exports['vanta-target']:RemoveZone('houserobbery_door_' .. house) end
    end
    if current then
        removeInsideTargets()
        FreezeEntityPosition(PlayerPedId(), false)
        local door = Config.Houses[current].coords
        if interior and GetResourceState(Config.InteriorResource) == 'started' then
            exports[Config.InteriorResource]:DespawnInterior(interior.objects, function() end)
        end
        SetEntityCoords(PlayerPedId(), door.x, door.y, door.z + 0.5, false, false, false, false)
        TriggerEvent('vanta-weathersync:client:EnableSync')
    end
end)

-- Helper for adding houses: prints the offset of where you stand from the current house's interior origin
RegisterCommand('gethroffset', function()
    if not current then return end
    local d = GetEntityCoords(PlayerPedId()) - interiorOrigin(current)
    print(('X: %.3f  Y: %.3f  Z: %.3f'):format(d.x, d.y, d.z))
end, false)
