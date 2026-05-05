--[[
    VZU Circuit Hack - Server Main
    Owns:
      • the ox_lib `vzu-circuit-hack:validate` callback (anti-cheat handshake)
      • the public hooks fired back to server-owners:
            vzu-circuit-hack:onStart   (source, data)
            vzu-circuit-hack:onSuccess (source, data)
            vzu-circuit-hack:onFail    (source, data)
            vzu-circuit-hack:onCancel  (source, data)
      • the player-stats accumulator (export GetPlayerStats / GetTopPlayers)
      • the cooldown bookkeeping (delegated to server/cooldown.lua, which
        loads first per fxmanifest order)

    The flow:
      client.StartAdvanced → registerSession (anti-cheat) + onStart event
                          → NUI runs
                          → submit → ox_lib validate callback (here)
                          → on validate accept, client triggers onSuccess /
                            onFail / onCancel events back to server (here)
                          → we update stats, apply cooldown, fire public hook
]]

-- Per-source state, scoped to this resource only. Earlier rounds left
-- these as globals so cooldown.lua could read PlayerStats[source].lastAttempt
-- via `_G`, which leaked the tables to every other resource on the server.
-- Now they're locals; the bits cooldown.lua actually needs are passed in
-- explicitly when we call VZUCircuitHackCD.set(source, ctx, lastAttempt).
local ActiveSessions = {} ---@type table<number, table>  -- [source] = { sessionId, startedAt, difficulty, context }
local PlayerStats    = {} ---@type table<number, table>  -- [source] = { totalAttempts, successCount, ... }

local function debug(...)
    if Config.Debug then
        print('[VZU/CircuitHack/server]', ...)
    end
end

local function nowMs() return os.time() * 1000 end

local function ensureStats(source)
    if not PlayerStats[source] then
        PlayerStats[source] = {
            totalAttempts = 0,
            successCount  = 0,
            failCount     = 0,
            cancelCount   = 0,
            totalTimeMs   = 0,
            lastAttempt   = nil,
        }
    end
    return PlayerStats[source]
end

local function logHack(source, eventType, data)
    if not Config.Debug then return end
    local name    = GetPlayerName(source) or ('Player ' .. tostring(source))
    local ctxType = (data and data.context and data.context.type) or 'none'
    local sid     = (data and data.sessionId) or 'n/a'
    print(('[VZU/CircuitHack] [%s] src=%d name=%s ctx=%s session=%s')
        :format(string.upper(eventType), source, name, ctxType, sid))
end

-- ─────────────────────────────────────────────────────────────────────
-- Anti-cheat validate callback (existing — required by NUI submit flow)
-- ─────────────────────────────────────────────────────────────────────
RegisterNetEvent('vzu-circuit-hack:server:registerSession', function(payload)
    local src = source
    if type(payload) ~= 'table' then return end
    ActiveSessions[src] = {
        sessionId  = tostring(payload.sessionId or ''),
        startedAt  = GetGameTimer(),
        difficulty = tostring(payload.difficulty or ''),
        context    = ActiveSessions[src] and ActiveSessions[src].context or nil,
    }
    debug(('register src=%s session=%s diff=%s'):format(src, ActiveSessions[src].sessionId, ActiveSessions[src].difficulty))
end)

lib.callback.register('vzu-circuit-hack:validate', function(source, data)
    if not Config.Enabled then return false, 'disabled' end

    local ok, reason = VZUCircuitHackAC.validateAttempt(source, data)
    if not ok then
        TriggerClientEvent('vzu-circuit-hack:result', source, false, reason)
        TriggerClientEvent('vzu-circuit-hack:fail',   source, reason)
        ActiveSessions[source] = nil
        return false, reason
    end

    local session = ActiveSessions[source]
    if session and session.sessionId ~= data.sessionId then
        VZUCircuitHackAC.logSuspicious(source, 'session_mismatch', {
            expected = session.sessionId, got = data.sessionId,
        })
        TriggerClientEvent('vzu-circuit-hack:result', source, false, 'session_mismatch')
        TriggerClientEvent('vzu-circuit-hack:fail',   source, 'session_mismatch')
        ActiveSessions[source] = nil
        return false, 'session_mismatch'
    end

    -- DON'T clear ActiveSessions[source] here yet — the client follows up
    -- with an onSuccess/onFail event that uses the same record for stats.
    TriggerClientEvent('vzu-circuit-hack:result', source, data.success, data.reason)
    if data.success then
        TriggerClientEvent('vzu-circuit-hack:success', source, {
            timeMs = data.timeMs, difficulty = data.difficulty,
        })
    else
        TriggerClientEvent('vzu-circuit-hack:fail', source, data.reason or 'fail')
    end

    debug(('validate src=%s success=%s time=%s'):format(source, tostring(data.success), tostring(data.timeMs)))
    return true
end)

-- ─────────────────────────────────────────────────────────────────────
-- Public hooks: events triggered by the client at lifecycle points
-- ─────────────────────────────────────────────────────────────────────

RegisterNetEvent('vzu-circuit-hack:server:onStart', function(data)
    local src = source
    if type(data) ~= 'table' then return end
    ActiveSessions[src] = {
        sessionId  = tostring(data.sessionId or ''),
        startedAt  = nowMs(),
        difficulty = tostring(data.difficulty or ''),
        context    = data.context,
    }
    logHack(src, 'start', data)
    -- Public event for server-owner heist scripts.
    TriggerEvent('vzu-circuit-hack:onStart', src, data)
end)

-- Context types that NEVER trigger a cooldown — they're internal tooling,
-- not gameplay scenarios. Today this is just the stress-test context the
-- /circuithacktest dev command uses; without the skip, every iteration
-- after the first would silently hit the default 30s cooldown and the
-- chain would appear to "stop after 1 hack".
local NO_COOLDOWN_CONTEXTS = {
    stresstest = true,
}

---Pass the player's lastAttempt explicitly so cooldown.lua doesn't have
---to reach into PlayerStats via globals.
local function applyCooldownIfNeeded(src, ctxType, lastAttempt)
    if not VZUCircuitHackCD then return end
    if NO_COOLDOWN_CONTEXTS[ctxType] then return end
    VZUCircuitHackCD.set(src, ctxType, lastAttempt)
end

RegisterNetEvent('vzu-circuit-hack:server:onSuccess', function(data)
    local src = source
    if type(data) ~= 'table' then return end
    local stats = ensureStats(src)
    stats.totalAttempts = stats.totalAttempts + 1
    stats.successCount  = stats.successCount  + 1
    stats.totalTimeMs   = stats.totalTimeMs   + (tonumber(data.timeMs) or 0)
    stats.lastAttempt   = {
        result    = 'success',
        timeMs    = tonumber(data.timeMs) or 0,
        timestamp = os.time(),
    }

    local ctxType = (data.context and data.context.type) or 'default'
    applyCooldownIfNeeded(src, ctxType, stats.lastAttempt)

    logHack(src, 'success', data)
    if VZUCircuitHackPersistence then
        VZUCircuitHackPersistence.logHistory(src, data, 'success')
    end
    TriggerEvent('vzu-circuit-hack:onSuccess', src, data)
    ActiveSessions[src] = nil
end)

RegisterNetEvent('vzu-circuit-hack:server:onFail', function(data)
    local src = source
    if type(data) ~= 'table' then return end
    local stats = ensureStats(src)
    stats.totalAttempts = stats.totalAttempts + 1
    stats.failCount     = stats.failCount     + 1
    stats.lastAttempt   = {
        result    = 'fail',
        reason    = tostring(data.reason or 'unknown'),
        timestamp = os.time(),
    }

    local ctxType = (data.context and data.context.type) or 'default'
    applyCooldownIfNeeded(src, ctxType, stats.lastAttempt)

    logHack(src, 'fail', data)
    if VZUCircuitHackPersistence then
        VZUCircuitHackPersistence.logHistory(src, data, 'fail')
    end
    TriggerEvent('vzu-circuit-hack:onFail', src, data)
    ActiveSessions[src] = nil
end)

RegisterNetEvent('vzu-circuit-hack:server:onCancel', function(data)
    local src = source
    if type(data) ~= 'table' then return end
    local stats = ensureStats(src)
    stats.cancelCount = stats.cancelCount + 1
    stats.lastAttempt = {
        result    = 'cancel',
        timestamp = os.time(),
    }

    -- Cancels DON'T trigger cooldown by default — letting the player
    -- bail out without penalty is the kind sensible behaviour. If a
    -- server-owner wants different, they can override Config.Cooldown.

    logHack(src, 'cancel', data)
    if VZUCircuitHackPersistence then
        VZUCircuitHackPersistence.logHistory(src, data, 'cancel')
    end
    TriggerEvent('vzu-circuit-hack:onCancel', src, data)
    ActiveSessions[src] = nil
end)

-- ─────────────────────────────────────────────────────────────────────
-- Helpers exposed via `exports` for server-owner scripts
-- ─────────────────────────────────────────────────────────────────────

local function GetPlayerStats(target)
    return PlayerStats[target] or {
        totalAttempts = 0, successCount = 0, failCount = 0,
        cancelCount   = 0, totalTimeMs  = 0, lastAttempt = nil,
    }
end

local function GetActiveSession(target)
    return ActiveSessions[target]
end

local function ClearPlayerStats(target)
    PlayerStats[target] = nil
end

---@param limit number|nil   default 10
---@param sortBy string|nil  'successCount' | 'totalAttempts' | 'avgTime'  default 'successCount'
local function GetTopPlayers(limit, sortBy)
    sortBy = sortBy or 'successCount'
    limit  = limit  or 10

    local players = {}
    for src, stats in pairs(PlayerStats) do
        local avgTime = (stats.successCount > 0) and (stats.totalTimeMs / stats.successCount) or 0
        players[#players + 1] = {
            source  = src,
            name    = GetPlayerName(src) or ('Player ' .. tostring(src)),
            stats   = stats,
            avgTime = avgTime,
        }
    end

    -- DB fallback: when there's nobody currently online with stats, ask
    -- persistence for the all-time top. Only fires when persistence is
    -- enabled AND in-memory has zero rows.
    if #players == 0 and VZUCircuitHackPersistence and VZUCircuitHackPersistence.enabled then
        local dbSortBy = ({
            successCount  = 'success_count',
            totalAttempts = 'total_attempts',
            avgTime       = 'avg_time_ms',
        })[sortBy] or 'success_count'
        for _, row in ipairs(VZUCircuitHackPersistence.getTopPlayers(limit, dbSortBy)) do
            local stats = {
                totalAttempts = row.total_attempts,
                successCount  = row.success_count,
                failCount     = row.fail_count,
                cancelCount   = row.cancel_count,
                totalTimeMs   = row.total_time_ms,
            }
            local avgTime = (stats.successCount > 0) and (stats.totalTimeMs / stats.successCount) or 0
            players[#players + 1] = {
                source  = nil, -- offline player, no source
                name    = row.identifier,
                stats   = stats,
                avgTime = avgTime,
            }
        end
    end

    table.sort(players, function(a, b)
        if sortBy == 'avgTime' then return a.avgTime < b.avgTime end
        return (a.stats[sortBy] or 0) > (b.stats[sortBy] or 0)
    end)
    local out = {}
    for i = 1, math.min(limit, #players) do out[i] = players[i] end
    return out
end

exports('GetPlayerStats',   GetPlayerStats)
exports('GetActiveSession', GetActiveSession)
exports('ClearPlayerStats', ClearPlayerStats)
exports('GetTopPlayers',    GetTopPlayers)

VZUCircuitHack = VZUCircuitHack or {}
VZUCircuitHack.GetPlayerStats   = GetPlayerStats
VZUCircuitHack.GetActiveSession = GetActiveSession
VZUCircuitHack.ClearPlayerStats = ClearPlayerStats
VZUCircuitHack.GetTopPlayers    = GetTopPlayers

-- ─────────────────────────────────────────────────────────────────────
-- Persistence wiring (only effective when Config.Persistence.Enabled and
-- oxmysql is started — VZUCircuitHackPersistence's no-ops handle the
-- rest).
-- ─────────────────────────────────────────────────────────────────────

---Hydrate a connecting player's stats and active cooldowns from the DB.
---Does nothing if persistence is off; the player just starts with a
---blank stats record like before.
AddEventHandler('playerJoining', function()
    local src = source
    if not VZUCircuitHackPersistence then return end

    local persisted = VZUCircuitHackPersistence.loadStats(src)
    if persisted then
        PlayerStats[src] = persisted
        debug(('hydrated stats for src=%d (attempts=%d)'):format(src, persisted.totalAttempts or 0))
    end

    local persistedCD = VZUCircuitHackPersistence.loadCooldowns(src)
    if persistedCD and next(persistedCD) and VZUCircuitHackCD then
        VZUCircuitHackCD.seed(src, persistedCD)
        debug(('hydrated cooldowns for src=%d (count=%d)'):format(src, (function()
            local n = 0; for _ in pairs(persistedCD) do n = n + 1 end; return n
        end)()))
    end
end)

---Auto-save thread. Writes every active player's stats every N minutes.
---Off when AutoSaveIntervalMin <= 0 (only saves on player drop / stop).
CreateThread(function()
    while true do
        local minutes = (Config.Persistence and Config.Persistence.AutoSaveIntervalMin) or 0
        if minutes <= 0 or not VZUCircuitHackPersistence or not VZUCircuitHackPersistence.enabled then
            Wait(60000) -- recheck once a minute in case the config flips at runtime
        else
            Wait(minutes * 60 * 1000)
            local n = 0
            for src, stats in pairs(PlayerStats) do
                VZUCircuitHackPersistence.saveStats(src, stats)
                n = n + 1
            end
            if Config.Debug then
                print(('[VZU/CircuitHack] auto-saved stats for %d active player(s)'):format(n))
            end
        end
    end
end)

-- ─────────────────────────────────────────────────────────────────────
-- Cleanup
-- ─────────────────────────────────────────────────────────────────────
AddEventHandler('playerDropped', function()
    local src = source

    -- Save BEFORE clearing in-memory state so we don't drop final stats.
    if VZUCircuitHackPersistence and PlayerStats[src] then
        VZUCircuitHackPersistence.saveStats(src, PlayerStats[src])
    end

    ActiveSessions[src] = nil
    PlayerStats[src]    = nil
    if VZUCircuitHackCD then VZUCircuitHackCD.clear(src) end
    VZUCircuitHackAC.cleanup(src)
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    -- Final flush of every connected player's stats so the server-owner
    -- doesn't lose progress when restarting the resource mid-session.
    if VZUCircuitHackPersistence then
        for src, stats in pairs(PlayerStats) do
            VZUCircuitHackPersistence.saveStats(src, stats)
        end
    end
    ActiveSessions = {}
    PlayerStats    = {}
end)
