--[[============================================================================
  Example 02 — Vehicle Lockpick
  ----------------------------------------------------------------------------
  Press a key while standing at a locked vehicle to start a Circuit Hack.
  Difficulty is modulated by vehicle class (compact -> easy, super -> hard).
  On success, the door is unlocked and the engine prepped (player still
  needs a hotwire skill to drive it). On fail, the lockpick item is broken
  and a 30s cooldown is applied to that VIN.

  Tested on Qbox / QBCore / ESX / standalone.
  Required: ox_lib.

  HOW TO USE — see header in 01_atm_robbery.lua. Same pattern.
============================================================================]]

local CONFIG = {
    keybind            = 'H',
    cooldownContextType = 'vehicle',
    requireLockpick     = true,
    lockpickItem        = 'lockpick',
    breakOnFail         = true,
    -- Vehicle class -> difficulty.
    -- Class IDs: 0 compact / 1 sedan / 2 SUV / 3 coupe / 4 muscle / 5 sports classic /
    -- 6 sports / 7 super / 8 motorcycle / 9 off-road / 10 industrial / 11 utility /
    -- 12 vans / 13 cycles / 14 boats / 15 helicopters / 16 planes / 17 service /
    -- 18 emergency / 19 military / 20 commercial / 21 trains
    difficultyByClass = {
        [0] = 'easy',  [1] = 'easy',   [2] = 'easy',
        [3] = 'medium',[4] = 'medium', [5] = 'medium',
        [6] = 'medium',[7] = 'hard',
        [8] = 'easy',  [9] = 'medium',
        [10] = 'medium',[11] = 'medium',[12] = 'easy',
        [13] = 'easy',
        [17] = 'medium',[18] = 'hard',[19] = 'hard',[20] = 'medium',
    },
    defaultDifficulty   = 'medium',
    refuseEmergencyForCivilians = true,
    cooldownPerVehicleSec = 30,
}

-- ====================================================================
--                            ===== CLIENT =====
-- ====================================================================
if IsDuplicityVersion() == false then

local activeVins = {}  -- [plate] = expiresAtMs

local function notify(msg, type)
    if lib and lib.notify then
        lib.notify({ title = 'Lockpick', description = msg, type = type or 'inform' })
    else
        TriggerEvent('chat:addMessage', { args = { '[Lockpick]', msg } })
    end
end

local function classDifficulty(class)
    return CONFIG.difficultyByClass[class] or CONFIG.defaultDifficulty
end

local function getClosestVehicle()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local vehicle = GetClosestVehicle(coords.x, coords.y, coords.z, 3.0, 0, 71)
    if vehicle == 0 then return nil end
    if not GetVehicleDoorLockStatus(vehicle) or GetVehicleDoorLockStatus(vehicle) == 1 then
        return nil
    end
    return vehicle
end

local function startLockpick(vehicle)
    local plate = GetVehicleNumberPlateText(vehicle)
    local now   = GetGameTimer()
    if activeVins[plate] and activeVins[plate] > now then
        local sec = math.ceil((activeVins[plate] - now) / 1000)
        notify(('Cooldown for this vehicle: %ds'):format(sec), 'error')
        return
    end

    local class = GetVehicleClass(vehicle)
    if CONFIG.refuseEmergencyForCivilians and (class == 18 or class == 19) then
        local hasJob = lib.callback.await('vzu_lockpick:isLawOrMilitary', false)
        if not hasJob then
            notify('That vehicle is locked too tight', 'error')
            return
        end
    end

    if CONFIG.requireLockpick then
        local has = lib.callback.await('vzu_lockpick:hasLockpick', false)
        if not has then
            notify(('You need a %s'):format(CONFIG.lockpickItem), 'error')
            return
        end
    end

    local difficulty = classDifficulty(class)

    exports.vzu_circuit_hack:StartAdvanced({
        difficulty = difficulty,
        context    = {
            type     = CONFIG.cooldownContextType,
            metadata = { plate = plate, class = class },
        },
        callbacks  = {
            onSuccess = function()
                SetVehicleDoorsLocked(vehicle, 1)
                SetVehicleDoorOpen(vehicle, 0, false, false)
                Wait(800)
                SetVehicleDoorShut(vehicle, 0, false)
                notify('Door unlocked', 'success')
                TriggerServerEvent('vzu_lockpick:succeed', plate, class)
            end,
            onFail = function()
                if CONFIG.breakOnFail then
                    TriggerServerEvent('vzu_lockpick:breakItem')
                end
                activeVins[plate] = GetGameTimer() + (CONFIG.cooldownPerVehicleSec * 1000)
                notify('Lockpick broke', 'error')
            end,
            onCancel = function()
                notify('Cancelled', 'inform')
            end,
            onCooldown = function(d)
                local sec = math.ceil((d.remainingMs or 0) / 1000)
                notify(('Wait %ds before another attempt'):format(sec), 'error')
            end,
        },
    })
end

RegisterCommand('lockpick', function()
    local v = getClosestVehicle()
    if not v then notify('No locked vehicle nearby', 'error') return end
    startLockpick(v)
end, false)

RegisterKeyMapping('lockpick', 'Attempt to lockpick the nearest locked vehicle', 'keyboard', CONFIG.keybind)

end -- ===== /CLIENT =====

-- ====================================================================
--                            ===== SERVER =====
-- ====================================================================
if IsDuplicityVersion() then

local function getPlayer(src)
    if GetResourceState('qbx_core') == 'started' then
        return exports.qbx_core:GetPlayer(src), 'qbx'
    elseif GetResourceState('qb-core') == 'started' then
        return exports['qb-core']:GetCoreObject().Functions.GetPlayer(src), 'qb'
    elseif GetResourceState('es_extended') == 'started' then
        return exports.es_extended:getSharedObject().GetPlayerFromId(src), 'esx'
    end
    return nil, 'standalone'
end

lib.callback.register('vzu_lockpick:hasLockpick', function(src)
    if not CONFIG.requireLockpick then return true end
    if GetResourceState('ox_inventory') == 'started' then
        local count = exports.ox_inventory:GetItemCount(src, CONFIG.lockpickItem)
        return count and count > 0
    end
    return true
end)

lib.callback.register('vzu_lockpick:isLawOrMilitary', function(src)
    local p = getPlayer(src)
    if not p then return true end  -- standalone fallback
    local jobName = (p.PlayerData and p.PlayerData.job and p.PlayerData.job.name)
                    or (p.getJob and p.getJob().name)
    return jobName == 'police' or jobName == 'sheriff' or jobName == 'army'
end)

RegisterNetEvent('vzu_lockpick:breakItem', function()
    local src = source
    if GetResourceState('ox_inventory') == 'started' then
        exports.ox_inventory:RemoveItem(src, CONFIG.lockpickItem, 1)
    end
end)

RegisterNetEvent('vzu_lockpick:succeed', function(plate, class)
    -- Hook for analytics / logging — extend as needed.
    print(('[VZU/Lockpick] %s opened plate=%s class=%d')
        :format(GetPlayerName(source) or '?', plate, class))
end)

end -- ===== /SERVER =====
