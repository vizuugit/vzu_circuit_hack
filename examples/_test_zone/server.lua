--[[============================================================================
  VZU Circuit Hack — Test Zone (SERVER)
  ----------------------------------------------------------------------------
  Server-side stub for the test rig. Logs every result to console (so a
  QA pass leaves a clean transcript) and exposes a cooldown-reset event
  that /vzutest clear pings.
============================================================================]]

-- Cash payout on every successful test scenario. Promo-only — the real
-- examples in `examples/0X_*.lua` use scenario-specific amounts. This
-- single number lets the dev capture footage of the framework's money
-- HUD updating without per-scenario tuning.
local PROMO_PAYOUT = 100000

local function payOut(src, scenario)
    if not src or src <= 0 then return end

    -- Auto-detect framework. Qbox is checked first.
    if GetResourceState('qbx_core') == 'started' then
        local ok = pcall(function()
            local p = exports.qbx_core:GetPlayer(src)
            if p then p.Functions.AddMoney('cash', PROMO_PAYOUT, 'vzu-test-' .. scenario) end
        end)
        if ok then return true end
    end
    if GetResourceState('qb-core') == 'started' then
        local ok = pcall(function()
            local p = exports['qb-core']:GetCoreObject().Functions.GetPlayer(src)
            if p then p.Functions.AddMoney('cash', PROMO_PAYOUT, 'vzu-test-' .. scenario) end
        end)
        if ok then return true end
    end
    if GetResourceState('es_extended') == 'started' then
        local ok = pcall(function()
            local p = exports.es_extended:getSharedObject().GetPlayerFromId(src)
            if p then p.addMoney(PROMO_PAYOUT) end
        end)
        if ok then return true end
    end
    return false
end

RegisterNetEvent('vzu_test:result', function(scenario, success)
    local src  = source
    local name = GetPlayerName(src) or '?'
    local tag  = success and 'PASS' or 'FAIL'
    print(('[VZU Test] [%s] %s scenario=%s'):format(tag, name, scenario))

    if success then
        local paid = payOut(src, scenario)
        if paid then
            print(('[VZU Test] paid out $%d to %s'):format(PROMO_PAYOUT, name))
        else
            print('[VZU Test] no framework detected — payout skipped')
        end
    end

    -- Lightweight chat feedback so the player capturing screenshots can
    -- see the result without needing to open the F8 console.
    TriggerClientEvent('chat:addMessage', src, {
        color = success and { 0, 255, 65 } or { 255, 51, 51 },
        args  = {
            '[VZU Test]',
            success
                and ('%s — success — +$%d'):format(scenario, PROMO_PAYOUT)
                or  ('%s — fail'):format(scenario),
        },
    })
end)

RegisterNetEvent('vzu_test:resetCooldowns', function()
    local src = source
    -- vzu_circuit_hack exports ClearCooldowns(source) — wipes ALL contexts.
    if exports.vzu_circuit_hack and exports.vzu_circuit_hack.ClearCooldowns then
        exports.vzu_circuit_hack:ClearCooldowns(src)
        print(('[VZU Test] Cleared cooldowns for %s'):format(GetPlayerName(src) or '?'))
    end
end)

-- Handed out after a successful test_zone lockpick. In production you'd
-- chain into a hotwire flow; for promo capture we just give the keys so
-- the engine starts and the player can drive away.
RegisterNetEvent('vzu_test:giveVehicleKeys', function(plate)
    local src = source
    if not plate then return end

    local delivered = false

    -- Qbox / Qbx keys system (preferred — most modern Qbox stacks)
    if GetResourceState('qbx_vehiclekeys') == 'started' then
        local ok, err = pcall(function()
            exports.qbx_vehiclekeys:GiveKeys(src, plate)
        end)
        if ok then
            delivered = true
            print(('[VZU Test] qbx_vehiclekeys: gave keys to %s for plate %s'):format(GetPlayerName(src) or '?', plate))
        else
            print(('[VZU Test] qbx_vehiclekeys.GiveKeys errored: %s'):format(tostring(err)))
        end
    end

    -- Legacy qb-vehiclekeys (older QBCore) fallback
    if not delivered and GetResourceState('qb-vehiclekeys') == 'started' then
        local ok = pcall(function()
            TriggerClientEvent('vehiclekeys:client:SetOwner', src, plate)
        end)
        if ok then
            delivered = true
            print(('[VZU Test] qb-vehiclekeys: set owner for plate %s'):format(plate))
        end
    end

    if not delivered then
        print(('[VZU Test] no keys system detected — engine may not start. Tested: qbx_vehiclekeys, qb-vehiclekeys'):format())
    end
end)

-- Console command for staff to wipe everyone's cooldowns at once.
RegisterCommand('vzutest:clearall', function(src)
    if src ~= 0 and not IsPlayerAceAllowed(src, 'group.admin') then
        return print('[VZU Test] denied — admin only')
    end
    if not (exports.vzu_circuit_hack and exports.vzu_circuit_hack.ClearCooldowns) then
        return print('[VZU Test] vzu_circuit_hack ClearCooldowns export missing')
    end
    for _, pid in ipairs(GetPlayers()) do
        exports.vzu_circuit_hack:ClearCooldowns(tonumber(pid))
    end
    print('[VZU Test] cooldowns cleared for all online players')
end, true)
