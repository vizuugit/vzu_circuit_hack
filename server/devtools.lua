--[[
    VZU Circuit Hack - Server Dev Tools

      /circuithackstats [playerId]
        Pretty-prints the player's hack stats into the calling player's chat.
        With no argument, shows your own. Useful in playtests.

      /circuithacktop [sortBy] [limit]
        Prints the top players to the console (sortBy: successCount,
        totalAttempts, avgTime — default successCount; limit: 10).

    Plus the `:devtools:clearCooldownsForTest` event used by the client's
    `/circuithacktest` chain so iteration #2 isn't silently blocked by the
    cooldown that iteration #1 just stamped.
]]

-- ─────────────────────────────────────────────────────────────────────
-- Net event used by /circuithacktest. Wipes the source's cooldowns so
-- the stress chain isn't blocked by its own previous iteration. Gated
-- on Config.Debug.
-- ─────────────────────────────────────────────────────────────────────
RegisterNetEvent('vzu-circuit-hack:devtools:clearCooldownsForTest', function()
    if not Config.Debug then return end
    local src = source
    if VZUCircuitHackCD and VZUCircuitHackCD.clear then
        VZUCircuitHackCD.clear(src)
    end
    print(('[VZU/CircuitHack] devtools: cooldowns cleared for src=%d (stress test)'):format(src))
end)

local function formatMs(ms)
    if not ms or ms <= 0 then return '0.00s' end
    return ('%.2fs'):format(ms / 1000)
end

RegisterCommand('circuithackstats', function(source, args)
    local target = tonumber(args and args[1]) or source
    if target == 0 then
        -- Console-issued: caller needs to provide an id.
        print('[VZU/CircuitHack] usage: circuithackstats <playerId>')
        return
    end

    if not GetPlayerName(target) then
        if source == 0 then
            print(('[VZU/CircuitHack] player id %d not found'):format(target))
        else
            TriggerClientEvent('chat:addMessage', source, { args = { '[VZU]', 'Player not found' } })
        end
        return
    end

    local stats = VZUCircuitHack and VZUCircuitHack.GetPlayerStats and VZUCircuitHack.GetPlayerStats(target) or nil
    if not stats then
        local msg = ('No stats yet for %s.'):format(GetPlayerName(target))
        if source == 0 then print('[VZU/CircuitHack] ' .. msg)
        else TriggerClientEvent('chat:addMessage', source, { args = { '[VZU]', msg } }) end
        return
    end

    local rate    = (stats.totalAttempts > 0) and ((stats.successCount / stats.totalAttempts) * 100) or 0
    local avgTime = (stats.successCount > 0) and (stats.totalTimeMs / stats.successCount) or 0
    local message = ('Stats for %s | attempts=%d success=%d (%.1f%%) fail=%d cancel=%d avg-time=%s')
        :format(GetPlayerName(target), stats.totalAttempts, stats.successCount, rate,
                stats.failCount, stats.cancelCount, formatMs(avgTime))

    if source == 0 then
        print('[VZU/CircuitHack] ' .. message)
    else
        TriggerClientEvent('chat:addMessage', source, { args = { '[VZU]', message } })
    end
end, false)

RegisterCommand('circuithacktop', function(source, args)
    local sortBy = (args and args[1]) or 'successCount'
    local limit  = tonumber(args and args[2]) or 10

    local top = VZUCircuitHack and VZUCircuitHack.GetTopPlayers and VZUCircuitHack.GetTopPlayers(limit, sortBy) or {}
    local lines = { ('═══ Circuit Hack — top %d by %s ═══'):format(limit, sortBy) }
    if #top == 0 then
        lines[#lines + 1] = '  (no recorded attempts yet)'
    else
        for i, p in ipairs(top) do
            lines[#lines + 1] = ('  %2d. %-20s success=%d  attempts=%d  avg=%s')
                :format(i, p.name, p.stats.successCount, p.stats.totalAttempts, formatMs(p.avgTime))
        end
    end
    lines[#lines + 1] = '═══════════════════════════════════════════'

    if source == 0 then
        for _, l in ipairs(lines) do print(l) end
    else
        for _, l in ipairs(lines) do
            TriggerClientEvent('chat:addMessage', source, { args = { '[VZU]', l } })
        end
    end
end, false)
