--[[============================================================================
  Example 01 — ATM Robbery
  ----------------------------------------------------------------------------
  A player walks up to an ATM, presses a key, and gets a Circuit Hack.
  On success, the server pays out cash + marked bills and (optionally)
  posts to a Discord webhook for the staff log. On failure, an alert is
  fired so the police job can respond.

  Tested on Qbox / QBCore / ESX / standalone (auto-detected).
  Required: ox_lib (notify) + qb-target / ox_target for the prompt.
  Optional: oxmysql (only if you want logging in the DB).

  HOW TO USE
    1. Create a folder e.g. `[vzu]/my_atm_robbery/`
    2. Split THIS file into `client.lua` (the CLIENT block) and
       `server.lua` (the SERVER block).
    3. Drop a fxmanifest.lua next to them:

         fx_version 'cerulean'
         game 'gta5'
         shared_scripts { '@ox_lib/init.lua' }
         client_scripts { 'client.lua' }
         server_scripts { 'server.lua' }
         dependencies   { 'vzu_circuit_hack', 'ox_lib' }

    4. Tune the CONFIG block below.
    5. `ensure my_atm_robbery` and you're done.
============================================================================]]

local CONFIG = {
    difficulty           = 'medium',          -- 'easy' | 'medium' | 'hard'
    minPayout            = 800,
    maxPayout            = 1800,
    markedBillsItem      = 'markedbills',     -- ox_inventory item name
    markedBillsAmount    = 1,
    cooldownContextType  = 'atm',             -- maps to Config.Cooldown.ByType.atm
    requireHackingDevice = true,
    hackingDeviceItem    = 'hacking_device',
    discordWebhook       = '',                -- '' = disabled
    alertPolice          = true,
    policeJobName        = 'police',          -- adapt to your framework
    policeAlertText      = 'ATM tampering detected',
    targetProps          = {                  -- ATM prop hashes (vanilla)
        `prop_atm_01`,
        `prop_atm_02`,
        `prop_atm_03`,
        `prop_fleeca_atm`,
    },
}

-- ====================================================================
--                            ===== CLIENT =====
-- ====================================================================
if IsDuplicityVersion() == false then

local function notify(msg, type)
    if lib and lib.notify then
        lib.notify({ title = 'ATM', description = msg, type = type or 'inform' })
    else
        TriggerEvent('chat:addMessage', { args = { '[ATM]', msg } })
    end
end

local function startATMHack(atmEntity)
    if CONFIG.requireHackingDevice then
        local has = lib.callback.await('vzu_atm:hasHackingDevice', false)
        if not has then
            notify(('You need a %s'):format(CONFIG.hackingDeviceItem), 'error')
            return
        end
    end

    exports.vzu_circuit_hack:StartAdvanced({
        difficulty = CONFIG.difficulty,
        context    = {
            type     = CONFIG.cooldownContextType,
            metadata = { atmNetId = NetworkGetNetworkIdFromEntity(atmEntity) },
        },
        callbacks  = {
            onSuccess = function(data)
                TriggerServerEvent('vzu_atm:succeed', data)
                notify('Hack successful', 'success')
            end,
            onFail = function(data)
                TriggerServerEvent('vzu_atm:fail', data)
                notify('Hack failed', 'error')
            end,
            onCancel = function()
                notify('Hack cancelled', 'inform')
            end,
            onCooldown = function(d)
                local sec = math.ceil((d.remainingMs or 0) / 1000)
                notify(('Wait %ds before trying again'):format(sec), 'error')
            end,
        },
    })
end

-- ox_target wiring (preferred). Falls back to a stand-and-press-E zone
-- if ox_target isn't started.
CreateThread(function()
    if GetResourceState('ox_target') == 'started' then
        exports.ox_target:addModel(CONFIG.targetProps, {
            {
                name     = 'vzu_atm_hack',
                icon     = 'fa-solid fa-credit-card',
                label    = 'Hack ATM',
                distance = 2.0,
                onSelect = function(data) startATMHack(data.entity) end,
            },
        })
    else
        -- Manual command fallback so the example still runs without ox_target.
        RegisterCommand('atmhack', function()
            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            local atm = nil
            for _, model in ipairs(CONFIG.targetProps) do
                local found = GetClosestObjectOfType(coords, 2.0, model, false, false, false)
                if found ~= 0 then atm = found break end
            end
            if not atm then
                notify('No ATM nearby', 'error')
                return
            end
            startATMHack(atm)
        end, false)
    end
end)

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

local function giveCash(src, amount)
    local Player, framework = getPlayer(src)
    if framework == 'qbx' or framework == 'qb' then
        Player.Functions.AddMoney('cash', amount, 'atm-robbery')
    elseif framework == 'esx' then
        Player.addMoney(amount)
    else
        TriggerClientEvent('chat:addMessage', src, {
            args = { '[ATM]', ('Cash: $%d'):format(amount) }
        })
    end
end

local function giveItem(src, item, count)
    if GetResourceState('ox_inventory') == 'started' then
        exports.ox_inventory:AddItem(src, item, count)
        return
    end
    local Player, framework = getPlayer(src)
    if framework == 'qbx' or framework == 'qb' then
        Player.Functions.AddItem(item, count)
    end
end

local function postWebhook(player, success, payout)
    if CONFIG.discordWebhook == '' then return end
    local payload = {
        username = 'VZU ATM Log',
        embeds = { {
            title = success and 'ATM Hack — SUCCESS' or 'ATM Hack — FAIL',
            color = success and 3066993 or 15158332,
            fields = {
                { name = 'Player', value = ('%s (id: %d)'):format(GetPlayerName(player) or 'unknown', player), inline = true },
                { name = 'Payout', value = ('$%d'):format(payout or 0), inline = true },
            },
        } },
    }
    PerformHttpRequest(CONFIG.discordWebhook, function() end, 'POST',
        json.encode(payload), { ['Content-Type'] = 'application/json' })
end

lib.callback.register('vzu_atm:hasHackingDevice', function(src)
    if not CONFIG.requireHackingDevice then return true end
    if GetResourceState('ox_inventory') == 'started' then
        local count = exports.ox_inventory:GetItemCount(src, CONFIG.hackingDeviceItem)
        return count and count > 0
    end
    return true  -- can't validate, allow
end)

RegisterNetEvent('vzu_atm:succeed', function(data)
    local src = source
    local payout = math.random(CONFIG.minPayout, CONFIG.maxPayout)
    giveCash(src, payout)
    if CONFIG.markedBillsItem and CONFIG.markedBillsAmount > 0 then
        giveItem(src, CONFIG.markedBillsItem, CONFIG.markedBillsAmount)
    end
    TriggerClientEvent('chat:addMessage', src, {
        args = { '[ATM]', ('Hack successful! +$%d'):format(payout) }
    })
    postWebhook(src, true, payout)
end)

RegisterNetEvent('vzu_atm:fail', function(data)
    local src = source
    if CONFIG.alertPolice then
        for _, pid in ipairs(GetPlayers()) do
            local p = getPlayer(tonumber(pid))
            if p then
                local jobName = (p.PlayerData and p.PlayerData.job and p.PlayerData.job.name)
                                or (p.getJob and p.getJob().name)
                if jobName == CONFIG.policeJobName then
                    TriggerClientEvent('chat:addMessage', tonumber(pid), {
                        args = { '[911]', CONFIG.policeAlertText }
                    })
                end
            end
        end
    end
    postWebhook(src, false, 0)
end)

end -- ===== /SERVER =====
