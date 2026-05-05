--[[
    VZU Circuit Hack - Anti-Cheat
    Server-side validation of submitted hack results.
    Exposes a single module table on the global VZUCircuitHackAC namespace.
]]

VZUCircuitHackAC = {}

local rateLimits = {} -- [source] = { count = number, windowStart = epoch ms }

local function nowMs()
    return GetGameTimer() -- monotonic ms since server start
end

---@param source number
---@param reason string
---@param data table|nil
function VZUCircuitHackAC.logSuspicious(source, reason, data)
    if not Config.AntiCheat.logSuspicious then return end
    local name = GetPlayerName(source) or '<unknown>'
    print(('[VZU/CircuitHack] suspicious submit | src=%s name=%s reason=%s payload=%s')
        :format(source, name, reason, json.encode(data or {})))
end

---Slide a 60s window per source. Returns true if attempt is allowed.
---@param source number
---@return boolean ok, string|nil reason
local function checkRateLimit(source)
    local entry = rateLimits[source]
    local t = nowMs()
    if not entry or (t - entry.windowStart) > 60000 then
        rateLimits[source] = { count = 1, windowStart = t }
        return true
    end
    entry.count = entry.count + 1
    if entry.count > Config.AntiCheat.maxAttemptsPerMinute then
        return false, 'rate_limited'
    end
    return true
end

---Validate a hack submission.
---@param source number
---@param data table { timeMs:number, sessionId:string, success:boolean }
---@return boolean ok
---@return string|nil reason
function VZUCircuitHackAC.validateAttempt(source, data)
    if not GetPlayerName(source) then
        return false, 'invalid_source'
    end
    if type(data) ~= 'table' then
        VZUCircuitHackAC.logSuspicious(source, 'non_table_payload', { raw = tostring(data) })
        return false, 'bad_payload'
    end

    if type(data.timeMs) ~= 'number' then
        VZUCircuitHackAC.logSuspicious(source, 'timeMs_not_number', data)
        return false, 'bad_payload'
    end

    if type(data.sessionId) ~= 'string' or #data.sessionId < 8 then
        VZUCircuitHackAC.logSuspicious(source, 'bad_session_id', data)
        return false, 'bad_payload'
    end

    -- Only enforce minimum solve time on success submissions; failure submits
    -- (timeout / escape) are allowed to be near-zero from the player's clock.
    if data.success and data.timeMs < Config.AntiCheat.minTimeMs then
        VZUCircuitHackAC.logSuspicious(source, 'sub_min_time', data)
        return false, 'too_fast'
    end

    local ok, reason = checkRateLimit(source)
    if not ok then
        VZUCircuitHackAC.logSuspicious(source, 'rate_limit', data)
        return false, reason
    end

    return true
end

---Drop bookkeeping entries when a player leaves.
---@param source number
function VZUCircuitHackAC.cleanup(source)
    rateLimits[source] = nil
end
