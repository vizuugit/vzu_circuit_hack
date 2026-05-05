--[[
    VZU Circuit Hack - Client Dev Tools

    All commands are gated behind `Config.Debug = true`. They are NOT meant
    for production runtime — they exist to help server-owners verify their
    integration locally before shipping.

      /circuithackbench               -- run the NUI's bundled benchmark
      /circuithackdebug               -- print the last session's payload
      /circuithacktest <diff> [count] -- chain N hacks back-to-back
]]

local function notifyDebugDisabled()
    if lib and lib.notify then
        lib.notify({ title = 'Circuit Hack', description = 'Debug mode disabled', type = 'error' })
    end
end

-- ─────────────────────────────────────────────────────────────────────
-- /circuithackbench
-- Forwards a `runBenchmark` action to the NUI. The NUI either ignores it
-- (production builds) or runs an internal generator-stress probe (dev
-- builds). Harmless either way.
-- ─────────────────────────────────────────────────────────────────────
RegisterCommand('circuithackbench', function()
    if not Config.Debug then return notifyDebugDisabled() end
    SendNUIMessage({ action = 'runBenchmark' })
    print('[VZU/CircuitHack] benchmark requested')
end, false)

-- ─────────────────────────────────────────────────────────────────────
-- /circuithackdebug
-- Dumps the last session payload to console. `LastSessionDebugInfo` is
-- written by client/main.lua on every submit.
-- ─────────────────────────────────────────────────────────────────────
RegisterCommand('circuithackdebug', function()
    if not Config.Debug then return notifyDebugDisabled() end
    if not LastSessionDebugInfo then
        if lib and lib.notify then
            lib.notify({ title = 'Circuit Hack', description = 'No session info yet', type = 'inform' })
        end
        return
    end
    print('═══ VZU Circuit Hack Debug Info ═══')
    print(json.encode(LastSessionDebugInfo, { indent = true, sort_keys = true }))
    print('═══════════════════════════════════')
    if lib and lib.notify then
        lib.notify({ title = 'Circuit Hack', description = 'Debug info logged to F8 console', type = 'success' })
    end
end, false)

-- ─────────────────────────────────────────────────────────────────────
-- /circuithacktest [args...]
-- Runs a sequence of hacks consecutively, printing per-iteration outcomes.
-- Three input formats are accepted (auto-detected):
--
--   1. "<diff> <count>"          → `medium 3`     = 3 × medium
--   2. "<diff> <diff> ..."       → `easy medium hard`
--                                                 = 1 each in order
--   3. "<diff>:<n> <diff>:<n>"   → `easy:2 hard:3`
--                                                 = 2 easy then 3 hard
--
-- Behaviour:
--   • Pre-clears all server-side cooldowns for THIS player so the chain
--     isn't silently blocked by the 'stresstest' context cooldown.
--   • 500 ms breath between iterations so the previous NUI close settles.
--   • If the player cancels mid-test, the chain STOPS — manual ESC means
--     "I'm done", not "skip this one".
--   • If a cooldown leaks through, waits remainingMs + breath then retries
--     the SAME iteration.
-- ─────────────────────────────────────────────────────────────────────

---Parse the raw `/circuithacktest` args into a flat run sequence.
---@param args string[]|nil
---@return string[] difficulties  flat list, one per iteration
local function parseStressSequence(args)
    if not args or #args == 0 then
        return { Config.DefaultDifficulty }
    end

    -- Format 1: <diff> <number> (backward-compat)
    if #args == 2 and Config.Difficulties[args[1]] and tonumber(args[2]) then
        local diff  = args[1]
        local count = math.max(1, math.floor(tonumber(args[2]) or 1))
        local out   = {}
        for i = 1, count do out[i] = diff end
        return out
    end

    -- Format 2 / 3: each arg is `diff` or `diff:N`
    local out = {}
    for _, raw in ipairs(args) do
        local diff, countStr = raw:match('^([^:]+):(%d+)$')
        local count
        if diff then
            count = math.max(1, tonumber(countStr) or 1)
        else
            diff  = raw
            count = 1
        end
        for _ = 1, count do
            out[#out + 1] = diff
        end
    end
    return out
end

RegisterCommand('circuithacktest', function(_, args)
    if not Config.Debug then return notifyDebugDisabled() end

    local sequence = parseStressSequence(args)
    if #sequence == 0 then
        print('[VZU/CircuitHack] stress test: empty sequence (nothing to run)')
        return
    end

    -- Validate every difficulty in the sequence up front so we fail fast.
    for i, diff in ipairs(sequence) do
        if not Config.Difficulties[diff] then
            print(('[VZU/CircuitHack] invalid difficulty %q at slot %d (valid: %s)')
                :format(diff, i, table.concat({ 'easy', 'medium', 'hard' }, ', ')))
            return
        end
    end

    -- Build a tally for the start-of-test summary line.
    local tally = {}
    for _, diff in ipairs(sequence) do tally[diff] = (tally[diff] or 0) + 1 end
    local tallyParts = {}
    for diff, n in pairs(tally) do
        tallyParts[#tallyParts + 1] = ('%d×%s'):format(n, diff)
    end
    print(('[VZU/CircuitHack] stress test: %d total (%s)')
        :format(#sequence, table.concat(tallyParts, ' + ')))

    -- Wipe pending cooldowns BEFORE the chain starts. Belt-and-suspenders
    -- alongside the server's NO_COOLDOWN_CONTEXTS guard for 'stresstest'.
    TriggerServerEvent('vzu-circuit-hack:devtools:clearCooldownsForTest')

    local total     = #sequence
    local completed = 0
    local results   = { success = 0, fail = 0, cancel = 0, cooldown = 0 }
    local breathMs  = 500

    local function runNext()
        if completed >= total then
            print(('[VZU/CircuitHack] stress test done — success=%d fail=%d cancel=%d cooldown=%d')
                :format(results.success, results.fail, results.cancel, results.cooldown))
            if lib and lib.notify then
                lib.notify({
                    title       = 'Circuit Hack',
                    description = ('Stress test done: %d/%d'):format(completed, total),
                    type        = 'success',
                })
            end
            return
        end
        completed = completed + 1
        local diff = sequence[completed]
        print(('[VZU/CircuitHack] [%d/%d] starting %s'):format(completed, total, diff))

        VZUCircuitHack.StartAdvanced({
            difficulty = diff,
            context    = { type = 'stresstest', metadata = { iteration = completed, difficulty = diff } },
            callbacks  = {
                onSuccess = function()
                    results.success = results.success + 1
                    print(('[VZU/CircuitHack] [%d/%d] SUCCESS (%s)'):format(completed, total, diff))
                    SetTimeout(breathMs, runNext)
                end,
                onFail = function(d)
                    results.fail = results.fail + 1
                    print(('[VZU/CircuitHack] [%d/%d] FAIL %s (%s)')
                        :format(completed, total, (d and d.reason) or '?', diff))
                    SetTimeout(breathMs, runNext)
                end,
                onCancel = function()
                    results.cancel = results.cancel + 1
                    print(('[VZU/CircuitHack] [%d/%d] CANCEL — stress test interrupted')
                        :format(completed, total))
                end,
                onCooldown = function(d)
                    results.cooldown = results.cooldown + 1
                    local wait = (d and d.remainingMs or 0) + breathMs
                    print(('[VZU/CircuitHack] [%d/%d] BLOCKED by cooldown — waiting %dms then retrying')
                        :format(completed, total, wait))
                    completed = completed - 1
                    SetTimeout(wait, runNext)
                end,
            },
        })
    end

    runNext()
end, false)
