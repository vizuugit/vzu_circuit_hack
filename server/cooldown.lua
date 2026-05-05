--[[
    VZU Circuit Hack - Cooldown
    Owns the per-source / per-context-type cooldown bookkeeping and the
    ox_lib callback the client polls before opening the NUI.

    Loaded BEFORE server/main.lua per fxmanifest order so `VZUCircuitHackCD`
    is in scope when main.lua's onSuccess / onFail handlers fire.
]]

VZUCircuitHackCD = {}

local cooldowns = {} ---@type table<number, table<string, number>>  -- [source][type] = expiresAtMs

local function nowMs() return os.time() * 1000 end

local function isAdmin(source)
    if not Config.Cooldown or not Config.Cooldown.BypassForAdmins then return false end
    return IsPlayerAceAllowed(source, 'group.admin')
end

---Compute how long the cooldown should be for a given context type.
---Honours `ReductionOnSuccess` / `PenaltyOnFail` based on the player's last
---attempt — passed in EXPLICITLY by the caller (typically server/main.lua
---after it has updated `stats.lastAttempt`). The earlier round-12 version
---reached for `_G.PlayerStats` directly, which both leaked PlayerStats to
---other resources and coupled this module to main.lua's internals.
---@param contextType string
---@param lastAttempt table|nil  { result = 'success' | 'fail' | 'cancel', ... }
---@return number ms
local function computeDurationMs(contextType, lastAttempt)
    local seconds = (Config.Cooldown.ByType and Config.Cooldown.ByType[contextType])
                    or Config.Cooldown.DefaultSeconds
                    or 30

    if lastAttempt then
        if lastAttempt.result == 'success' and (Config.Cooldown.ReductionOnSuccess or 0) > 0 then
            seconds = seconds * (1 - Config.Cooldown.ReductionOnSuccess)
        elseif lastAttempt.result == 'fail' and (Config.Cooldown.PenaltyOnFail or 0) > 0 then
            seconds = seconds * (1 + Config.Cooldown.PenaltyOnFail)
        end
    end

    return math.max(0, math.floor(seconds * 1000))
end

---Stamp the cooldown for `source × contextType`.
---@param source number
---@param contextType string|nil  default 'default'
---@param lastAttempt table|nil   optional, drives reduction/penalty modifiers
function VZUCircuitHackCD.set(source, contextType, lastAttempt)
    if not Config.Cooldown or not Config.Cooldown.Enabled then return end
    if isAdmin(source) then return end
    contextType = contextType or 'default'

    cooldowns[source] = cooldowns[source] or {}
    local expiresAt = nowMs() + computeDurationMs(contextType, lastAttempt)
    cooldowns[source][contextType] = expiresAt

    if VZUCircuitHackPersistence and VZUCircuitHackPersistence.saveCooldown then
        VZUCircuitHackPersistence.saveCooldown(source, contextType, expiresAt)
    end
end

---Replace the in-memory cooldown table for a source. Used at playerJoining
---to restore the cooldowns persistence loaded from the DB.
---@param source number
---@param restored table<string, number>|nil
function VZUCircuitHackCD.seed(source, restored)
    if type(restored) ~= 'table' then return end
    cooldowns[source] = {}
    local now = nowMs()
    for ctx, expiresAt in pairs(restored) do
        if type(expiresAt) == 'number' and expiresAt > now then
            cooldowns[source][ctx] = expiresAt
        end
    end
end

---Get remaining ms for `source × contextType`. Returns 0 if no cooldown.
function VZUCircuitHackCD.remaining(source, contextType)
    if not Config.Cooldown or not Config.Cooldown.Enabled then return 0 end
    if isAdmin(source) then return 0 end
    contextType = contextType or 'default'

    local row = cooldowns[source]
    if not row or not row[contextType] then return 0 end

    local remaining = row[contextType] - nowMs()
    if remaining <= 0 then
        row[contextType] = nil
        return 0
    end
    return remaining
end

---True if the player can start a hack for this context right now.
function VZUCircuitHackCD.canStart(source, contextType)
    return VZUCircuitHackCD.remaining(source, contextType) == 0
end

---Wipe all cooldowns for a given source (used on player drop / reset).
function VZUCircuitHackCD.clear(source)
    cooldowns[source] = nil
    if VZUCircuitHackPersistence and VZUCircuitHackPersistence.clearCooldown then
        VZUCircuitHackPersistence.clearCooldown(source, nil)
    end
end

---Wipe one (source, type) pair. Useful for "you got a cooldown clear"
---server-owner perks.
function VZUCircuitHackCD.clearType(source, contextType)
    if not cooldowns[source] then return end
    cooldowns[source][contextType or 'default'] = nil
    if VZUCircuitHackPersistence and VZUCircuitHackPersistence.clearCooldown then
        VZUCircuitHackPersistence.clearCooldown(source, contextType or 'default')
    end
end

-- ─────────────────────────────────────────────────────────────────────
-- Callback the client polls right before opening the NUI.
-- Returns (canStart: boolean, remainingMs: number)
-- ─────────────────────────────────────────────────────────────────────
lib.callback.register('vzu-circuit-hack:checkCooldown', function(source, contextType)
    local remaining = VZUCircuitHackCD.remaining(source, contextType)
    return remaining == 0, remaining
end)

-- ─────────────────────────────────────────────────────────────────────
-- Exports for server-owner scripts
-- ─────────────────────────────────────────────────────────────────────
exports('GetCooldownRemaining', VZUCircuitHackCD.remaining)
exports('CanStartHack',         VZUCircuitHackCD.canStart)
exports('SetCooldown',          VZUCircuitHackCD.set)
exports('ClearCooldowns',       VZUCircuitHackCD.clear)
exports('ClearCooldownType',    VZUCircuitHackCD.clearType)
