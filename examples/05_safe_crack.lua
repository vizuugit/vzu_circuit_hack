--[[============================================================================
  Example 05 — Safe Crack
  ----------------------------------------------------------------------------
  Coords-tied safes with a tiered loot table. Each safe declares its own
  difficulty + loot tier; on success the player gets a random pull from
  the tier's pool (cash + items). On fail, an alert event fires so your
  dispatch / police mod can react.

  Tested on Qbox / QBCore / ESX / standalone.
  Required: ox_lib (+ ox_inventory recommended for item rewards).
============================================================================]]

local CONFIG = {
    cooldownContextType = 'safe',

    -- Loot tiers. `cash` is rolled on every success; items are rolled
    -- INDEPENDENTLY (each entry has its own % chance).
    tiers = {
        low = {
            cash = { 200, 800 },
            items = {
                { name = 'gold_chain',   chance = 25, count = 1 },
                { name = 'rolex_watch',  chance = 5,  count = 1 },
            },
        },
        mid = {
            cash = { 1500, 3500 },
            items = {
                { name = 'gold_bar',      chance = 35, count = 1 },
                { name = 'gold_chain',    chance = 60, count = 2 },
                { name = 'diamond',       chance = 8,  count = 1 },
            },
        },
        high = {
            cash = { 5000, 10000 },
            items = {
                { name = 'gold_bar',      chance = 80, count = 2 },
                { name = 'diamond',       chance = 35, count = 1 },
                { name = 'rare_gem',      chance = 5,  count = 1 },
                { name = 'classified_data', chance = 15, count = 1 },
            },
        },
    },

    safes = {
        { id = 'shop_a',     coords = vector3(25.0, -1346.5, 29.5),  difficulty = 'medium', tier = 'low',  alarm = false },
        { id = 'jewelry',    coords = vector3(-630.4, -237.1, 38.0), difficulty = 'hard',   tier = 'mid',  alarm = true  },
        { id = 'fleeca_pac', coords = vector3(-2962.4, 481.6, 15.7), difficulty = 'hard',   tier = 'high', alarm = true  },
    },
}

-- ====================================================================
--                            ===== CLIENT =====
-- ====================================================================
if IsDuplicityVersion() == false then

local SAFES_BY_ID = {}
for _, s in ipairs(CONFIG.safes) do SAFES_BY_ID[s.id] = s end

local function notify(msg, type)
    if lib and lib.notify then
        lib.notify({ title = 'Safe', description = msg, type = type or 'inform' })
    else
        TriggerEvent('chat:addMessage', { args = { '[Safe]', msg } })
    end
end

local function startSafeCrack(safe)
    exports.vzu_circuit_hack:StartAdvanced({
        difficulty = safe.difficulty,
        context    = {
            type     = CONFIG.cooldownContextType,
            metadata = { safeId = safe.id, tier = safe.tier },
        },
        callbacks  = {
            onSuccess = function()
                TriggerServerEvent('vzu_safe:loot', safe.id)
                notify('Safe cracked', 'success')
            end,
            onFail = function()
                TriggerServerEvent('vzu_safe:fail', safe.id)
                notify('Safe sealed', 'error')
            end,
            onCancel = function()
                notify('Cancelled', 'inform')
            end,
            onCooldown = function(d)
                local sec = math.ceil((d.remainingMs or 0) / 1000)
                notify(('Cooldown — %ds'):format(sec), 'error')
            end,
        },
    })
end

CreateThread(function()
    if GetResourceState('ox_target') ~= 'started' then
        RegisterCommand('cracksafe', function(_, args)
            local id = args[1]
            local safe = id and SAFES_BY_ID[id]
            if not safe then notify('Unknown safe id', 'error') return end
            startSafeCrack(safe)
        end, false)
        return
    end

    for _, safe in ipairs(CONFIG.safes) do
        exports.ox_target:addBoxZone({
            coords = safe.coords,
            size   = vec3(1.5, 1.5, 2.0),
            options = {
                {
                    name     = 'vzu_safe_' .. safe.id,
                    icon     = 'fa-solid fa-vault',
                    label    = ('Crack safe (%s)'):format(safe.tier),
                    onSelect = function() startSafeCrack(safe) end,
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
        Player.Functions.AddMoney('cash', amount, 'safe-crack')
    elseif framework == 'esx' then
        Player.addMoney(amount)
    else
        TriggerClientEvent('chat:addMessage', src, {
            args = { '[Safe]', ('Cash: $%d'):format(amount) }
        })
    end
end

local function rollLoot(tier)
    local rolledCash = math.random(tier.cash[1], tier.cash[2])
    local rolledItems = {}
    for _, drop in ipairs(tier.items) do
        if math.random(1, 100) <= drop.chance then
            rolledItems[#rolledItems + 1] = drop
        end
    end
    return rolledCash, rolledItems
end

local SAFES_BY_ID = {}
for _, s in ipairs(CONFIG.safes) do SAFES_BY_ID[s.id] = s end

RegisterNetEvent('vzu_safe:loot', function(safeId)
    local src  = source
    local safe = SAFES_BY_ID[safeId]
    if not safe then return end
    local tier = CONFIG.tiers[safe.tier]
    if not tier then return end

    local cash, items = rollLoot(tier)
    giveCash(src, cash)

    if GetResourceState('ox_inventory') == 'started' then
        for _, drop in ipairs(items) do
            exports.ox_inventory:AddItem(src, drop.name, drop.count or 1)
        end
    end

    local itemSummary = #items > 0 and (' + ' .. #items .. ' items') or ''
    TriggerClientEvent('chat:addMessage', src, {
        args = { '[Safe]', ('Loot: $%d%s'):format(cash, itemSummary) }
    })
    print(('[VZU/Safe] %s cracked safe=%s tier=%s cash=$%d items=%d')
        :format(GetPlayerName(src) or '?', safeId, safe.tier, cash, #items))
end)

RegisterNetEvent('vzu_safe:fail', function(safeId)
    local src  = source
    local safe = SAFES_BY_ID[safeId]
    if safe and safe.alarm then
        for _, pid in ipairs(GetPlayers()) do
            TriggerClientEvent('chat:addMessage', tonumber(pid), {
                args = { '[ALARM]', ('Failed safe-crack at %s'):format(safeId) }
            })
        end
    end
    print(('[VZU/Safe] %s failed safe=%s')
        :format(GetPlayerName(src) or '?', safeId))
end)

end -- ===== /SERVER =====
