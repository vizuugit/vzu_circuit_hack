--[[
    VZU Circuit Hack - Persistence (oxmysql)

    Optional. Enabled via `Config.Persistence.Enabled = true` AND the
    `oxmysql` resource being started. When either is false, every function
    here returns nil / empty / no-ops, and the rest of the resource keeps
    running fully in-memory — no behaviour change.

    Three tables, created on first start if missing:

      vzu_circuit_hack_stats
        identifier      VARCHAR(100) PK    license: identifier
        total_attempts  INT
        success_count   INT
        fail_count      INT
        cancel_count    INT
        total_time_ms   BIGINT
        last_attempt    JSON              recently {result, timeMs?, reason?, timestamp}
        updated_at      TIMESTAMP

      vzu_circuit_hack_cooldowns
        identifier      VARCHAR(100)       license: identifier
        context_type    VARCHAR(50)        atm/door/etc.
        expires_at      BIGINT             ms epoch
        PRIMARY KEY (identifier, context_type)

      vzu_circuit_hack_history
        id              INT AUTO_INCREMENT PK
        identifier      VARCHAR(100) idx
        session_id      VARCHAR(100)
        difficulty      VARCHAR(20)
        context_type    VARCHAR(50)
        result          VARCHAR(20) idx    success/fail/cancel
        time_ms         INT
        click_count     INT
        metadata        JSON
        created_at      TIMESTAMP idx

    Loaded BEFORE main.lua per fxmanifest order so main.lua can call into
    it during `playerJoining`.
]]

VZUCircuitHackPersistence = {
    enabled = false,  -- true once init() has confirmed oxmysql is up
}
local self = VZUCircuitHackPersistence

local function persistOn()
    return Config.Persistence and Config.Persistence.Enabled and self.enabled
end

---license identifier is the most stable per-player key on FiveM. Falls
---back to a `source:N` synthetic id only if the player is offline.
local function getIdentifier(source)
    return GetPlayerIdentifierByType(source, 'license') or ('source:' .. tostring(source))
end

-- ─────────────────────────────────────────────────────────────────────
-- Init: create tables, prune expired cooldowns & old history.
-- ─────────────────────────────────────────────────────────────────────

local function init()
    if not Config.Persistence or not Config.Persistence.Enabled then
        if Config.Debug then
            print('[VZU/CircuitHack] persistence DISABLED (in-memory only)')
        end
        return
    end

    if GetResourceState('oxmysql') ~= 'started' then
        print('[VZU/CircuitHack] WARN: Config.Persistence.Enabled but oxmysql is not started — staying in-memory')
        return
    end

    local ok = pcall(function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS vzu_circuit_hack_stats (
                identifier      VARCHAR(100) NOT NULL,
                total_attempts  INT          NOT NULL DEFAULT 0,
                success_count   INT          NOT NULL DEFAULT 0,
                fail_count      INT          NOT NULL DEFAULT 0,
                cancel_count    INT          NOT NULL DEFAULT 0,
                total_time_ms   BIGINT       NOT NULL DEFAULT 0,
                last_attempt    JSON         NULL,
                updated_at      TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
                PRIMARY KEY (identifier)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
        ]])
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS vzu_circuit_hack_cooldowns (
                identifier   VARCHAR(100) NOT NULL,
                context_type VARCHAR(50)  NOT NULL,
                expires_at   BIGINT       NOT NULL,
                PRIMARY KEY (identifier, context_type)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
        ]])
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS vzu_circuit_hack_history (
                id           INT          NOT NULL AUTO_INCREMENT,
                identifier   VARCHAR(100) NOT NULL,
                session_id   VARCHAR(100) NOT NULL,
                difficulty   VARCHAR(20)  NOT NULL,
                context_type VARCHAR(50)  NOT NULL,
                result       VARCHAR(20)  NOT NULL,
                time_ms      INT          NOT NULL DEFAULT 0,
                click_count  INT          NOT NULL DEFAULT 0,
                metadata     JSON         NULL,
                created_at   TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
                PRIMARY KEY (id),
                KEY idx_identifier (identifier),
                KEY idx_created   (created_at),
                KEY idx_result    (result)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
        ]])
    end)

    if not ok then
        print('[VZU/CircuitHack] ERROR: persistence schema creation failed — staying in-memory')
        return
    end

    self.enabled = true
    print('[VZU/CircuitHack] persistence ENABLED (oxmysql)')

    -- Drop expired cooldowns at boot so we don't carry stale rows.
    pcall(function()
        MySQL.query('DELETE FROM vzu_circuit_hack_cooldowns WHERE expires_at < ?', { os.time() * 1000 })
    end)

    -- Trim old history rows.
    local retentionDays = Config.Persistence.HistoryRetentionDays or 0
    if retentionDays > 0 then
        pcall(function()
            MySQL.query(
                'DELETE FROM vzu_circuit_hack_history WHERE created_at < (NOW() - INTERVAL ? DAY)',
                { retentionDays }
            )
        end)
    end
end

-- ─────────────────────────────────────────────────────────────────────
-- Stats
-- ─────────────────────────────────────────────────────────────────────

---@param source number
---@return table|nil
function self.loadStats(source)
    if not persistOn() or not Config.Persistence.PersistStats then return nil end

    local id = getIdentifier(source)
    local row = MySQL.single.await(
        'SELECT total_attempts, success_count, fail_count, cancel_count, total_time_ms, last_attempt FROM vzu_circuit_hack_stats WHERE identifier = ?',
        { id }
    )
    if not row then return nil end

    return {
        totalAttempts = row.total_attempts,
        successCount  = row.success_count,
        failCount     = row.fail_count,
        cancelCount   = row.cancel_count,
        totalTimeMs   = row.total_time_ms,
        lastAttempt   = row.last_attempt and json.decode(row.last_attempt) or nil,
    }
end

---@param source number
---@param stats table
function self.saveStats(source, stats)
    if not persistOn() or not Config.Persistence.PersistStats then return end
    if type(stats) ~= 'table' then return end

    local id = getIdentifier(source)
    MySQL.query([[
        INSERT INTO vzu_circuit_hack_stats
            (identifier, total_attempts, success_count, fail_count, cancel_count, total_time_ms, last_attempt)
        VALUES (?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE
            total_attempts = VALUES(total_attempts),
            success_count  = VALUES(success_count),
            fail_count     = VALUES(fail_count),
            cancel_count   = VALUES(cancel_count),
            total_time_ms  = VALUES(total_time_ms),
            last_attempt   = VALUES(last_attempt)
    ]], {
        id,
        stats.totalAttempts or 0,
        stats.successCount  or 0,
        stats.failCount     or 0,
        stats.cancelCount   or 0,
        stats.totalTimeMs   or 0,
        stats.lastAttempt and json.encode(stats.lastAttempt) or nil,
    })
end

-- ─────────────────────────────────────────────────────────────────────
-- Cooldowns
-- ─────────────────────────────────────────────────────────────────────

---@param source number
---@return table<string, number>  context_type → expires_at_ms
function self.loadCooldowns(source)
    if not persistOn() or not Config.Persistence.PersistCooldowns then return {} end

    local id  = getIdentifier(source)
    local now = os.time() * 1000
    local rows = MySQL.query.await(
        'SELECT context_type, expires_at FROM vzu_circuit_hack_cooldowns WHERE identifier = ? AND expires_at > ?',
        { id, now }
    )

    local out = {}
    for _, r in ipairs(rows or {}) do
        out[r.context_type] = r.expires_at
    end
    return out
end

---@param source number
---@param contextType string
---@param expiresAtMs number
function self.saveCooldown(source, contextType, expiresAtMs)
    if not persistOn() or not Config.Persistence.PersistCooldowns then return end

    local id = getIdentifier(source)
    MySQL.query([[
        INSERT INTO vzu_circuit_hack_cooldowns (identifier, context_type, expires_at)
        VALUES (?, ?, ?)
        ON DUPLICATE KEY UPDATE expires_at = VALUES(expires_at)
    ]], { id, contextType, expiresAtMs })
end

---@param source number
---@param contextType string|nil  if nil, clears all cooldowns for this player
function self.clearCooldown(source, contextType)
    if not persistOn() then return end
    local id = getIdentifier(source)
    if contextType then
        MySQL.query('DELETE FROM vzu_circuit_hack_cooldowns WHERE identifier = ? AND context_type = ?',
                    { id, contextType })
    else
        MySQL.query('DELETE FROM vzu_circuit_hack_cooldowns WHERE identifier = ?', { id })
    end
end

-- ─────────────────────────────────────────────────────────────────────
-- History
-- ─────────────────────────────────────────────────────────────────────

---Append a row describing the just-finished attempt.
---@param source number
---@param data table     payload from onSuccess/onFail/onCancel
---@param result string  'success' | 'fail' | 'cancel'
function self.logHistory(source, data, result)
    if not persistOn() or not Config.Persistence.PersistHistory then return end
    if type(data) ~= 'table' then return end

    local id = getIdentifier(source)
    MySQL.query([[
        INSERT INTO vzu_circuit_hack_history
            (identifier, session_id, difficulty, context_type, result, time_ms, click_count, metadata)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    ]], {
        id,
        tostring(data.sessionId  or ''),
        tostring(data.difficulty or ''),
        (data.context and data.context.type) or 'default',
        result,
        tonumber(data.timeMs)     or 0,
        tonumber(data.clickCount) or 0,
        data.context and json.encode(data.context) or nil,
    })
end

-- ─────────────────────────────────────────────────────────────────────
-- Top players (DB-backed, used as fallback when in-memory has nothing
-- because all known players have logged off).
-- ─────────────────────────────────────────────────────────────────────

---@param limit number
---@param sortBy string  'success_count' | 'total_attempts' | 'avg_time_ms'
---@return table[] rows  raw DB rows
function self.getTopPlayers(limit, sortBy)
    if not persistOn() then return {} end

    sortBy = sortBy or 'success_count'
    limit  = math.max(1, math.min(tonumber(limit) or 10, 100))

    local validColumn = ({
        success_count = 'success_count DESC',
        total_attempts = 'total_attempts DESC',
        -- avg = total_time / success_count, but only meaningful when successes>0
        avg_time_ms = '(total_time_ms / GREATEST(success_count, 1)) ASC',
    })[sortBy] or 'success_count DESC'

    return MySQL.query.await(
        ('SELECT identifier, total_attempts, success_count, fail_count, cancel_count, total_time_ms FROM vzu_circuit_hack_stats ORDER BY %s LIMIT ?')
            :format(validColumn),
        { limit }
    ) or {}
end

-- ─────────────────────────────────────────────────────────────────────
-- Boot
--
-- Two-phase to handle every load order:
--   1. Run init() immediately when this script loads. Catches the case
--      where oxmysql was already started earlier in server.cfg (the
--      typical setup).
--   2. ALSO listen for `onResourceStart` for ourselves AND for oxmysql
--      so we retry init if oxmysql comes up later (e.g. it was ensured
--      after us, or restarted by hand mid-session).
--
-- The earlier round-12.2 build only listened on `onResourceStart` for
-- self, which is a known FiveM gotcha — that event for the resource
-- doing the loading sometimes fires BEFORE script handlers are wired,
-- so init() never ran. Adding the immediate call AND broadening the
-- listener covers both cases.
-- ─────────────────────────────────────────────────────────────────────

init()

AddEventHandler('onResourceStart', function(name)
    if VZUCircuitHackPersistence.enabled then return end
    if name == GetCurrentResourceName() or name == 'oxmysql' then
        init()
    end
end)
