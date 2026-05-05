--[[============================================================================
  Example 04 — Computer Hack (3 tiers)
  ----------------------------------------------------------------------------
  Three tiers of hackable PC: residential / corporate / military. Each
  tier has its own difficulty, payout band, and reward items. The example
  uses ox_target on a generic PC model — point it at your own laptop /
  monitor props if you've got mlo set-dressing.

  Tested on Qbox / QBCore / ESX / standalone.
  Required: ox_lib (+ ox_inventory if you want item rewards).
============================================================================]]

local CONFIG = {
    cooldownContextType = 'computer',

    targetPropModels = {
        `prop_laptop_01a`,
        `prop_laptop_lester`,
        `xm_prop_x17_laptop_lester`,
    },

    tiers = {
        residential = {
            label      = 'Residential PC',
            difficulty = 'easy',
            minPayout  = 200,
            maxPayout  = 500,
            rewardItem = nil,
            xp         = 5,
        },
        corporate = {
            label      = 'Corporate Workstation',
            difficulty = 'medium',
            minPayout  = 800,
            maxPayout  = 1500,
            rewardItem = 'usb_drive',
            xp         = 15,
        },
        military = {
            label      = 'Military Mainframe',
            difficulty = 'hard',
            minPayout  = 1800,
            maxPayout  = 3500,
            rewardItem = 'classified_data',
            xp         = 40,
        },
    },

    -- Override per-coords if you want a specific spawn to be a corp/mil tier.
    -- Format: { coords = vector3(...), tier = 'military' }
    tierOverrides = {
        -- { coords = vector3(-1, -2, -3), tier = 'military' },
    },

    overrideRadius = 2.5,
}

-- ====================================================================
--                            ===== CLIENT =====
-- ====================================================================
if IsDuplicityVersion() == false then

local function notify(msg, type)
    if lib and lib.notify then
        lib.notify({ title = 'Hack', description = msg, type = type or 'inform' })
    else
        TriggerEvent('chat:addMessage', { args = { '[Hack]', msg } })
    end
end

local function tierFor(entity)
    -- Coord-based override has priority over the default 'residential'.
    local coords = GetEntityCoords(entity)
    for _, ov in ipairs(CONFIG.tierOverrides) do
        if #(coords - ov.coords) < CONFIG.overrideRadius then
            return ov.tier
        end
    end
    return 'residential'
end

local function startComputerHack(entity)
    local tierKey = tierFor(entity)
    local tier    = CONFIG.tiers[tierKey]
    if not tier then notify('Unknown tier', 'error') return end

    exports.vzu_circuit_hack:StartAdvanced({
        difficulty = tier.difficulty,
        context    = {
            type     = CONFIG.cooldownContextType,
            metadata = { tier = tierKey, label = tier.label },
        },
        callbacks  = {
            onStart = function()
                notify(('Hacking %s'):format(tier.label), 'inform')
            end,
            onSuccess = function()
                TriggerServerEvent('vzu_pc:succeed', tierKey)
                notify(('%s — access granted'):format(tier.label), 'success')
            end,
            onFail = function()
                TriggerServerEvent('vzu_pc:fail', tierKey)
                notify('Lockout — system traced you', 'error')
            end,
            onCancel = function()
                notify('Cancelled', 'inform')
            end,
            onCooldown = function(d)
                local sec = math.ceil((d.remainingMs or 0) / 1000)
                notify(('System cooling down — %ds'):format(sec), 'error')
            end,
        },
    })
end

CreateThread(function()
    if GetResourceState('ox_target') ~= 'started' then
        notify('ox_target not loaded — falling back to /pchack', 'inform')
        RegisterCommand('pchack', function()
            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            for _, model in ipairs(CONFIG.targetPropModels) do
                local found = GetClosestObjectOfType(coords, 2.0, model, false, false, false)
                if found ~= 0 then startComputerHack(found) return end
            end
            notify('No PC nearby', 'error')
        end, false)
        return
    end

    exports.ox_target:addModel(CONFIG.targetPropModels, {
        {
            name     = 'vzu_pc_hack',
            icon     = 'fa-solid fa-laptop-code',
            label    = 'Hack PC',
            distance = 2.0,
            onSelect = function(data) startComputerHack(data.entity) end,
        },
    })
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
        Player.Functions.AddMoney('cash', amount, 'pc-hack')
    elseif framework == 'esx' then
        Player.addMoney(amount)
    else
        TriggerClientEvent('chat:addMessage', src, {
            args = { '[Hack]', ('Cash: $%d'):format(amount) }
        })
    end
end

RegisterNetEvent('vzu_pc:succeed', function(tierKey)
    local src  = source
    local tier = CONFIG.tiers[tierKey]
    if not tier then return end

    local payout = math.random(tier.minPayout, tier.maxPayout)
    giveCash(src, payout)

    if tier.rewardItem and GetResourceState('ox_inventory') == 'started' then
        exports.ox_inventory:AddItem(src, tier.rewardItem, 1)
    end

    TriggerClientEvent('chat:addMessage', src, {
        args = { '[Hack]', ('+ $%d  +%d XP  (%s)'):format(payout, tier.xp, tier.label) }
    })
    print(('[VZU/PC] %s hacked tier=%s payout=$%d')
        :format(GetPlayerName(src) or '?', tierKey, payout))
end)

RegisterNetEvent('vzu_pc:fail', function(tierKey)
    local src = source
    print(('[VZU/PC] %s failed tier=%s')
        :format(GetPlayerName(src) or '?', tierKey))
end)

end -- ===== /SERVER =====
