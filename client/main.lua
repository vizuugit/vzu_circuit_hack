--[[
    VZU Circuit Hack - Client Main
    Owns the NUI bridge and the public Start / StartAdvanced API.

    Two entry points:

      1. Start(difficulty, callback)             -- v1, kept for compatibility
         callback signature: fun(success: boolean, reason: string|nil)

      2. StartAdvanced(options) -> boolean        -- v2, recommended
         options = {
             difficulty   = 'easy' | 'medium' | 'hard' | 'custom',
             customConfig = { ... },              -- only if difficulty == 'custom'
             context      = {                      -- arbitrary, opaque to us
                 type     = 'atm' | 'door' | ...,  -- drives Config.Cooldown.ByType
                 metadata = { ... },
             },
             callbacks    = {
                 onStart    = fun(data),
                 onSuccess  = fun(data),
                 onFail     = fun(data),
                 onCancel   = fun(data),
                 onCooldown = fun({ remainingMs }),
             },
         }
         Returns true if the hack was opened, false if it bailed (cooldown,
         disabled, already active, invalid difficulty).
]]

local activeSessions       = {} ---@type table<string, table>
local currentSessionId     = nil ---@type string|nil
local activeTabletProp     = nil ---@type number|nil   -- entity id of the held prop, if any
LastSessionDebugInfo       = nil  -- read by /circuithackdebug

local function debug(...)
    if Config.Debug then
        print('[VZU/CircuitHack/client]', ...)
    end
end

local function generateSessionId()
    -- Random alnum, ~16 chars. Enough entropy for a per-player nonce.
    local chars = '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'
    local out = {}
    for i = 1, 16 do
        local r = math.random(1, #chars)
        out[i] = chars:sub(r, r)
    end
    return table.concat(out)
end

-- ─────────────────────────────────────────────────────────────────────
-- Hacking animation + tablet prop
-- The player holds a tablet and plays a tablet-idle anim while the NUI
-- is open. Both layers degrade gracefully:
--   * If the anim dict refuses to stream, we silently skip the anim and
--     still open the puzzle.
--   * If the prop model fails to load (or UseTabletProp is false) the
--     anim plays empty-handed.
-- ─────────────────────────────────────────────────────────────────────

local function loadAnimDict(dict)
    if HasAnimDictLoaded(dict) then return true end
    RequestAnimDict(dict)
    local timeout = 0
    while not HasAnimDictLoaded(dict) and timeout < 100 do
        Wait(50)
        timeout = timeout + 1
    end
    return HasAnimDictLoaded(dict)
end

local function loadModel(model)
    if HasModelLoaded(model) then return true end
    RequestModel(model)
    local timeout = 0
    while not HasModelLoaded(model) and timeout < 100 do
        Wait(50)
        timeout = timeout + 1
    end
    return HasModelLoaded(model)
end

local function attachTabletProp(ped)
    if activeTabletProp then return end
    local cfg = Config.Animation
    if not cfg or not cfg.UseTabletProp then return end

    local model = type(cfg.PropModel) == 'number' and cfg.PropModel
                  or GetHashKey(cfg.PropModel or 'prop_cs_tablet')
    if not loadModel(model) then
        debug('attachTabletProp: model load timed out')
        return
    end

    local prop = CreateObject(model, GetEntityCoords(ped), true, true, false)
    -- Right-hand bone. 60309 covers nearly every ped rig.
    local boneIndex = GetPedBoneIndex(ped, 60309)
    local off = cfg.PropOffset   or vector3(0.03, 0.002, 0.0)
    local rot = cfg.PropRotation or vector3(10.0, 160.0, 0.0)
    AttachEntityToEntity(
        prop, ped, boneIndex,
        off.x, off.y, off.z,
        rot.x, rot.y, rot.z,
        true, true, false, true, 1, true
    )
    activeTabletProp = prop
    SetModelAsNoLongerNeeded(model)
end

local function startHackingAnimation()
    local cfg = Config.Animation
    if not cfg or not cfg.Enabled then return end

    local ped = PlayerPedId()
    if not loadAnimDict(cfg.Dict) then
        debug('startHackingAnimation: anim dict load timed out, skipping anim')
        -- Still attach the prop — a held tablet without anim is better
        -- than nothing.
        if cfg.UseTabletProp then attachTabletProp(ped) end
        return
    end

    TaskPlayAnim(ped, cfg.Dict, cfg.Name or 'base',
                 8.0, -8.0, -1, cfg.Flag or 49,
                 0, false, false, false)

    if cfg.UseTabletProp then attachTabletProp(ped) end
end

local function stopHackingAnimation()
    if Config.Animation and Config.Animation.Enabled then
        local ped = PlayerPedId()
        ClearPedTasks(ped)
    end

    if activeTabletProp then
        if DoesEntityExist(activeTabletProp) then
            DeleteObject(activeTabletProp)
        end
        activeTabletProp = nil
    end
end

local function closeMinigame()
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    stopHackingAnimation()
    currentSessionId = nil
end

---Call a value if it's callable. Accepts plain functions AND CFX
---cross-resource function references (which arrive as `type == 'table'`
---with a `__call` metamethod when passed through `exports`). The earlier
---version rejected refs because of a strict `type(fn) == 'function'`
---check, which made every callback silently no-op when called from a
---sibling resource (e.g. the example folder, the test rig, third-party
---server-owner scripts). Now we just try to invoke it via pcall and
---surface any error.
local function callIfFn(fn, ...)
    if fn == nil then return end
    local ok, err = pcall(fn, ...)
    if not ok then
        print(('[VZU/CircuitHack] callback error: %s'):format(err))
    end
end

---Notify the player that they're on cooldown. Cascades through four
---channels so SOMETHING reaches the screen regardless of how the server
---owner has configured ox_lib / chat / HUD:
---  1. caller-supplied `onCooldown` callback (highest priority)
---  2. `lib.notify` with explicit position + duration
---  3. `chat:addMessage` (always available in FiveM)
---  4. native `DisplayHelpTextThisFrame` for the next 5 seconds
---
---The earlier round-12 implementation only fell back to a single
---`lib.notify`; if ox_lib's notify positioning or styling was off, the
---message could land off-screen and the player saw a silent no-op.
local function notifyCooldown(callbacks, remainingMs)
    local sec        = math.ceil((remainingMs or 0) / 1000)
    local locale     = (Locales and Locales[Config.Locale]) or {}
    local title      = locale.cooldown_title or 'Circuit Hack'
    local fmt        = locale.cooldown_wait or 'Wait %ds before trying again'
    local helpFmt    = locale.cooldown_help or 'CIRCUIT HACK ~r~Wait %ds'
    local message    = fmt:format(sec)
    local helpString = helpFmt:format(sec)

    -- 1. caller's own handler — they likely have a custom UI
    if callbacks and type(callbacks.onCooldown) == 'function' then
        callIfFn(callbacks.onCooldown, { remainingMs = remainingMs })
        return
    end

    -- 2. ox_lib notify — best-looking, requires ox_lib loaded + configured
    local notified = false
    pcall(function()
        if lib and lib.notify then
            lib.notify({
                id          = 'vzu_circuit_hack_cooldown',
                title       = title,
                description = message,
                type        = 'error',
                position    = 'top',
                duration    = 3000,
            })
            notified = true
        end
    end)

    -- 3. classic FiveM chat message — always present
    pcall(function()
        TriggerEvent('chat:addMessage', {
            color     = { 255, 51, 51 },
            multiline = true,
            args      = { '[VZU CIRCUIT HACK]', message },
        })
    end)

    -- 4. native help text — anchored to a fixed corner, can't be missed.
    --    Display for 5 seconds via a one-shot ticker so we don't leak
    --    a forever-thread.
    CreateThread(function()
        local until_ = GetGameTimer() + 5000
        while GetGameTimer() < until_ do
            BeginTextCommandDisplayHelp('STRING')
            AddTextComponentSubstringPlayerName(helpString)
            EndTextCommandDisplayHelp(0, false, true, -1)
            Wait(0)
        end
    end)

    -- 5. console log — gated by Config.Debug since this fires every time
    --    a player hits a cooldown; in production with many players the
    --    line spam isn't useful unless someone is actively diagnosing.
    if Config.Debug then
        print(('[VZU/CircuitHack] cooldown — %s (notified=%s)'):format(message, tostring(notified)))
    end
end

-- ─────────────────────────────────────────────────────────────────────
-- Public: StartAdvanced
-- ─────────────────────────────────────────────────────────────────────
---@param options table
---@return boolean opened
local function startAdvanced(options)
    options           = options or {}
    options.callbacks = options.callbacks or {}
    options.context   = options.context or {}
    local difficulty  = options.difficulty or Config.DefaultDifficulty
    local callbacks   = options.callbacks
    local context     = options.context

    if not Config.Enabled then
        callIfFn(callbacks.onFail, { reason = 'disabled' })
        return false
    end
    if currentSessionId then
        callIfFn(callbacks.onFail, { reason = 'already_active' })
        return false
    end

    local config = Config.Difficulties[difficulty]
    if difficulty == 'custom' then
        if type(options.customConfig) ~= 'table' then
            callIfFn(callbacks.onFail, { reason = 'missing_custom_config' })
            return false
        end
        config = options.customConfig
    elseif not config then
        callIfFn(callbacks.onFail, { reason = 'invalid_difficulty' })
        return false
    end

    -- Cooldown gate. Server is the source of truth.
    local contextType = (context and context.type) or 'default'
    local canStart, remainingMs = lib.callback.await('vzu-circuit-hack:checkCooldown', false, contextType)
    if not canStart then
        debug(('cooldown blocked: ctx=%s remaining=%dms'):format(contextType, remainingMs or 0))
        notifyCooldown(callbacks, remainingMs or 0)
        return false
    end

    -- Build session record.
    local sessionId = generateSessionId()
    local sessionData = {
        sessionId  = sessionId,
        difficulty = difficulty,
        config     = config,
        context    = context,
        startedAt  = GetGameTimer(),
        callbacks  = callbacks,
    }
    activeSessions[sessionId] = sessionData
    currentSessionId          = sessionId

    -- Anti-cheat handshake (existing) + new server hook event.
    TriggerServerEvent('vzu-circuit-hack:server:registerSession', {
        sessionId  = sessionId,
        difficulty = difficulty,
    })
    TriggerServerEvent('vzu-circuit-hack:server:onStart', {
        sessionId  = sessionId,
        difficulty = difficulty,
        context    = context,
    })

    -- Local onStart fires on the same tick.
    callIfFn(callbacks.onStart, { sessionId = sessionId, difficulty = difficulty, context = context })

    -- Kick off the hacking animation BEFORE opening the NUI. The
    -- `PreUIDelay` lets the anim settle so the puzzle doesn't pop in on
    -- the same frame the player raises the tablet — feels less abrupt.
    startHackingAnimation()

    -- Build the NUI payload now (config snapshot, fresh values).
    local locale = (Locales and Locales[Config.Locale]) or {}
    local nuiData = {
        sessionId           = sessionId,
        difficulty          = difficulty,
        difficultyData      = config,
        difficulties        = Config.Difficulties,
        allowDifficultyPick = false,
        context             = context,
        config = {
            colors           = Config.Colors,
            glowIntensity    = Config.GlowIntensity,
            particles        = Config.ParticlesEnabled,
            shake            = Config.ScreenShakeOnFail,
            hexagonStyle     = Config.HexagonStyle,
            showBranding     = Config.ShowBranding,
            soundsEnabled    = Config.SoundsEnabled,
            masterVolume     = Config.MasterVolume,
            lockInDuration   = Config.LockInDuration,
            allowEscape      = Config.AllowEscape,
            allowReverse     = Config.AllowRightClickReverse,
        },
        locale     = locale,
        localeKey  = Config.Locale,  -- for analytics / framework bridges
        sounds     = {
            -- Whole SFX subsystem can be killed with this single switch.
            enabled      = (Config.Sounds and Config.Sounds.Enabled) ~= false,
            masterVolume = (Config.Sounds and Config.Sounds.MasterVolume) or 0.6,
            volumes      = (Config.Sounds and Config.Sounds.Volumes) or {},
            allowMute    = (Config.Sounds and Config.Sounds.AllowMute) ~= false,
        },
    }

    local preDelay = (Config.Animation and Config.Animation.PreUIDelay) or 0
    local openSessionId = sessionId  -- closure-captured, prevents stale opens

    local function openNui()
        -- Guard: if the player closed the resource (or another flow ran)
        -- between us calling startAdvanced and the timer firing, the
        -- session id will have been cleared. Skip the focus grab.
        if currentSessionId ~= openSessionId then
            debug('NUI open aborted: session changed during pre-UI delay')
            return
        end
        SetNuiFocus(true, true)
        SendNUIMessage({ action = 'open', data = nuiData })
    end

    if preDelay > 0 then
        SetTimeout(preDelay, openNui)
    else
        openNui()
    end

    -- Legacy in-process event for server-owners that wired round-1 events.
    TriggerEvent(Config.Events.onStart, {
        sessionId  = sessionId,
        difficulty = difficulty,
        context    = context,
    })

    debug('started', difficulty, sessionId, contextType)
    return true
end

-- ─────────────────────────────────────────────────────────────────────
-- Public: Start (v1 compat shim)
-- ─────────────────────────────────────────────────────────────────────
---@param difficulty string
---@param callback fun(success:boolean, reason:string|nil)|nil
local function startMinigame(difficulty, callback)
    return startAdvanced({
        difficulty = difficulty,
        callbacks  = {
            onSuccess  = function() if callback then callback(true,  nil) end end,
            onFail     = function(d) if callback then callback(false, (d and d.reason) or 'fail') end end,
            onCancel   = function() if callback then callback(false, 'escape') end end,
            onCooldown = function() if callback then callback(false, 'cooldown') end end,
        },
    })
end

-- ─────────────────────────────────────────────────────────────────────
-- NUI callbacks
-- ─────────────────────────────────────────────────────────────────────
RegisterNUICallback('submit', function(payload, cb)
    cb({ ok = true })
    debug(('submit received. success=%s timeMs=%s clickCount=%s reason=%s'):format(
        tostring(payload and payload.success),
        tostring(payload and payload.timeMs),
        tostring(payload and payload.clickCount),
        tostring(payload and payload.reason)
    ))
    if not currentSessionId then
        debug('submit: currentSessionId is nil — aborting (likely already closed)')
        return
    end
    local session = activeSessions[currentSessionId]
    if not session then
        debug('submit: no active session for sessionId — closing minigame')
        closeMinigame()
        return
    end

    local data = {
        sessionId  = session.sessionId,
        difficulty = session.difficulty,
        timeMs     = tonumber(payload.timeMs) or 0,
        clickCount = tonumber(payload.clickCount) or 0,
        success    = payload.success and true or false,
        reason     = payload.reason or nil,
    }

    debug(('submit: posting validate callback to server. data.success=%s'):format(tostring(data.success)))

    lib.callback('vzu-circuit-hack:validate', false, function(accepted, reason)
        debug(('validate result: accepted=%s reason=%s'):format(tostring(accepted), tostring(reason)))
        local finalSuccess = (accepted == true) and data.success or false
        local result = {
            sessionId  = session.sessionId,
            difficulty = session.difficulty,
            context    = session.context,
            timeMs     = data.timeMs,
            clickCount = data.clickCount,
            reason     = (not finalSuccess) and (reason or data.reason or 'fail') or nil,
        }
        LastSessionDebugInfo = result

        if finalSuccess then
            debug('submit: firing onSuccess callback')
            callIfFn(session.callbacks.onSuccess, result)
            TriggerServerEvent('vzu-circuit-hack:server:onSuccess', result)
        else
            debug(('submit: firing onFail callback. reason=%s'):format(tostring(result.reason)))
            callIfFn(session.callbacks.onFail, result)
            TriggerServerEvent('vzu-circuit-hack:server:onFail', result)
        end

        activeSessions[session.sessionId] = nil
        closeMinigame()
    end, data)
end)

RegisterNUICallback('cancel', function(payload, cb)
    cb({ ok = true })
    if not currentSessionId then return end
    local session = activeSessions[currentSessionId]
    if not session then closeMinigame(); return end
    if not Config.AllowEscape then return end

    local result = {
        sessionId  = session.sessionId,
        difficulty = session.difficulty,
        context    = session.context,
        timeMs     = tonumber(payload and payload.timeMs) or 0,
    }

    if Config.EscapeCountsAsFail then
        local validateData = {
            sessionId = session.sessionId, success = false,
            reason    = 'escape', timeMs = result.timeMs,
        }
        lib.callback('vzu-circuit-hack:validate', false, function()
            result.reason = 'escape'
            callIfFn(session.callbacks.onFail, result)
            TriggerServerEvent('vzu-circuit-hack:server:onFail', result)
            activeSessions[session.sessionId] = nil
            closeMinigame()
        end, validateData)
    else
        callIfFn(session.callbacks.onCancel, result)
        TriggerServerEvent('vzu-circuit-hack:server:onCancel', result)
        activeSessions[session.sessionId] = nil
        closeMinigame()
    end
end)

-- ─────────────────────────────────────────────────────────────────────
-- NUI → Lua bridge for SFX diagnostic logging
-- The NUI's useSound module fire-and-forgets a POST whenever it loads,
-- plays, or fails to play a sound. We mirror those events to the F8
-- console so the dev/QA can diagnose audio without enabling NUI devtools
-- (which is gated by `set sv_master1 ""` in the server cfg).
-- ─────────────────────────────────────────────────────────────────────
RegisterNUICallback('sfxLog', function(payload, cb)
    cb({})
    if not Config.Debug then return end
    local msg   = (payload and payload.msg) or ''
    local level = (payload and payload.level) or 'log'
    print(('[VZU/SFX/%s] %s'):format(level, msg))
end)

-- ─────────────────────────────────────────────────────────────────────
-- /circuithack [difficulty]  — manual test entry, uses v1 API
-- ─────────────────────────────────────────────────────────────────────
RegisterCommand('circuithack', function(_, args)
    local difficulty = (args and args[1]) or Config.DefaultDifficulty
    startMinigame(difficulty, function(success, reason)
        if lib and lib.notify then
            lib.notify({
                title       = 'Circuit Hack',
                description = success and 'Success' or ('Fail: ' .. tostring(reason or '?')),
                type        = success and 'success' or 'error',
            })
        end
    end)
end, false)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    if currentSessionId then
        closeMinigame()  -- handles SetNuiFocus + stopHackingAnimation
    else
        -- Defensive: clear any orphaned anim/prop even when no session
        -- is active (covers the rare case where the player despawned
        -- mid-anim or PreUIDelay was firing).
        stopHackingAnimation()
    end
end)

-- ─────────────────────────────────────────────────────────────────────
-- Exports
-- ─────────────────────────────────────────────────────────────────────
exports('Start',         startMinigame)
exports('StartAdvanced', startAdvanced)

VZUCircuitHack                = VZUCircuitHack or {}
VZUCircuitHack.Start          = startMinigame
VZUCircuitHack.StartAdvanced  = startAdvanced
VZUCircuitHack.IsActive       = function() return currentSessionId ~= nil end
VZUCircuitHack.GetCurrentSession = function()
    if not currentSessionId then return nil end
    return activeSessions[currentSessionId]
end
