--[[============================================================================
  Example 03 — Electronic Door Breach
  ----------------------------------------------------------------------------
  Coords-driven electronic doors that the player can either bypass with
  a Circuit Hack or skip entirely if they hold the matching keycard.
  On success, the door opens for `openSeconds` and re-locks. On fail,
  a server-side alarm event is fired (wire it to dispatch / mlo speakers).

  Multiple doors are supported — one entry per row in CONFIG.doors.

  Tested on Qbox / QBCore / ESX / standalone.
  Required: ox_lib + qtarget OR ox_target.
============================================================================]]

local CONFIG = {
    cooldownContextType = 'door',
    openSeconds         = 8,

    doors = {
        {
            id          = 'lab_a',
            label       = 'Lab Door A',
            coords      = vector3(2547.6, -382.4, 92.99),
            doorHash    = `v_ilev_canm_door1`,
            difficulty  = 'medium',
            keycard     = 'keycard_blue',     -- nil = no skip path
            alarmOnFail = true,
        },
        {
            id          = 'vault_b',
            label       = 'Vault Door',
            coords      = vector3(254.7, 226.34, 101.87),
            doorHash    = `prop_gold_cont_01`,
            difficulty  = 'hard',
            keycard     = 'keycard_red',
            alarmOnFail = true,
        },
    },
}

-- ====================================================================
--                            ===== CLIENT =====
-- ====================================================================
if IsDuplicityVersion() == false then

local DOORS_BY_ID = {}
for _, d in ipairs(CONFIG.doors) do DOORS_BY_ID[d.id] = d end

local function notify(msg, type)
    if lib and lib.notify then
        lib.notify({ title = 'Door', description = msg, type = type or 'inform' })
    else
        TriggerEvent('chat:addMessage', { args = { '[Door]', msg } })
    end
end

local function tryUnlock(doorEntity)
    if doorEntity == 0 then return end
    SetEntityHeading(doorEntity, GetEntityHeading(doorEntity) + 30.0)
    Wait(CONFIG.openSeconds * 1000)
    SetEntityHeading(doorEntity, GetEntityHeading(doorEntity) - 30.0)
end

local function startDoorBreach(door)
    local hasKey = lib.callback.await('vzu_door:hasKeycard', false, door.keycard)
    if hasKey then
        notify('Keycard accepted', 'success')
        local entity = GetClosestObjectOfType(door.coords.x, door.coords.y, door.coords.z, 1.5, door.doorHash, false, false, false)
        CreateThread(function() tryUnlock(entity) end)
        TriggerServerEvent('vzu_door:logKeycard', door.id)
        return
    end

    exports.vzu_circuit_hack:StartAdvanced({
        difficulty = door.difficulty,
        context    = {
            type     = CONFIG.cooldownContextType,
            metadata = { doorId = door.id },
        },
        callbacks  = {
            onSuccess = function()
                local entity = GetClosestObjectOfType(door.coords.x, door.coords.y, door.coords.z, 1.5, door.doorHash, false, false, false)
                CreateThread(function() tryUnlock(entity) end)
                TriggerServerEvent('vzu_door:logBreach', door.id, true)
                notify('Lock bypassed', 'success')
            end,
            onFail = function()
                TriggerServerEvent('vzu_door:logBreach', door.id, false)
                if door.alarmOnFail then
                    TriggerServerEvent('vzu_door:alarm', door.id)
                end
                notify('Bypass failed', 'error')
            end,
            onCancel = function()
                notify('Cancelled', 'inform')
            end,
            onCooldown = function(d)
                local sec = math.ceil((d.remainingMs or 0) / 1000)
                notify(('Cooldown — wait %ds'):format(sec), 'error')
            end,
        },
    })
end

-- /circuithackdoor <id>
RegisterCommand('circuithackdoor', function(_, args)
    local id   = args[1]
    local door = id and DOORS_BY_ID[id]
    if not door then notify('Unknown door id', 'error') return end
    startDoorBreach(door)
end, false)

-- ox_target wiring
CreateThread(function()
    if GetResourceState('ox_target') ~= 'started' then return end
    for _, door in ipairs(CONFIG.doors) do
        exports.ox_target:addBoxZone({
            coords  = door.coords,
            size    = vec3(1.5, 1.5, 2.5),
            rotation = 0.0,
            options = {
                {
                    name     = 'vzu_door_' .. door.id,
                    icon     = 'fa-solid fa-door-closed',
                    label    = ('Breach %s'):format(door.label),
                    onSelect = function() startDoorBreach(door) end,
                },
            },
        })
    end
end)

end -- ===== /CLIENT =====

-- ====================================================================
--                            ===== SERVER =====
-- ====================================================================
if IsDuplicityVersion() then

lib.callback.register('vzu_door:hasKeycard', function(src, keycard)
    if not keycard then return false end
    if GetResourceState('ox_inventory') == 'started' then
        local count = exports.ox_inventory:GetItemCount(src, keycard)
        return count and count > 0
    end
    return false
end)

RegisterNetEvent('vzu_door:logBreach', function(doorId, success)
    print(('[VZU/Door] %s breach door=%s success=%s')
        :format(GetPlayerName(source) or '?', doorId, tostring(success)))
end)

RegisterNetEvent('vzu_door:logKeycard', function(doorId)
    print(('[VZU/Door] %s used keycard on door=%s')
        :format(GetPlayerName(source) or '?', doorId))
end)

RegisterNetEvent('vzu_door:alarm', function(doorId)
    -- Wire this to your dispatch system. Defaults to a chat broadcast.
    for _, pid in ipairs(GetPlayers()) do
        TriggerClientEvent('chat:addMessage', tonumber(pid), {
            args = { '[ALARM]', ('Failed door breach detected at %s'):format(doorId) }
        })
    end
end)

end -- ===== /SERVER =====
