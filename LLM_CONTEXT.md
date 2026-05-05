# VZU Circuit Hack — AI Integration Context

> Optimized reference for AI assistants (Claude, Cursor, Copilot, Codex) integrating VZU Circuit Hack into a FiveM server.
> Paste this file's content into the AI conversation as context. The AI will produce production-ready code without hallucinating non-existent exports or events.

## What this is

VZU Circuit Hack is a Pipe-Dream-style hacking minigame for FiveM (GTA V multiplayer mod). MIT licensed, framework-agnostic.

| | |
|---|---|
| **Resource name** | `vzu_circuit_hack` |
| **Version** | 2.0.0 |
| **Repository** | https://github.com/vizuugit/vzu_circuit_hack |
| **Required dep** | `ox_lib` |
| **Optional deps** | `oxmysql` (persistence), `ox_target` (examples), `ox_inventory` (examples) |
| **Frameworks** | Qbox / QBCore / ESX / standalone — all auto-detected |

## Architecture at a glance

- **NUI** — React 18 + TypeScript + Tailwind, built with Vite, served from `nui/dist/`
- **Lua client** — UI bridge, animation, public exports
- **Lua server** — validation, cooldowns, stats, optional persistence
- **Locale** — `en` default, `pt-BR` included, full strings table sent to NUI on every open

## The complete public API

There are **2 client APIs** + **9 server helpers** + **4 server events**. Nothing else is public. **Do not invent additional exports.**

### Client exports

```lua
-- v1: simple, success-only callback
exports['vzu_circuit_hack']:Start(difficulty, callback)

-- v2: full callbacks, context, custom configs (RECOMMENDED for new code)
exports['vzu_circuit_hack']:StartAdvanced(options)

-- Utility
exports['vzu_circuit_hack']:IsActive()           -- returns boolean
exports['vzu_circuit_hack']:GetCurrentSession()  -- returns table | nil
```

### Server exports

```lua
-- Stats
exports['vzu_circuit_hack']:GetPlayerStats(source)
exports['vzu_circuit_hack']:GetActiveSession(source)
exports['vzu_circuit_hack']:ClearPlayerStats(source)
exports['vzu_circuit_hack']:GetTopPlayers(limit, sortBy)

-- Cooldown helpers
exports['vzu_circuit_hack']:GetCooldownRemaining(source, contextType)
exports['vzu_circuit_hack']:CanStartHack(source, contextType)
exports['vzu_circuit_hack']:SetCooldown(source, contextType, lastAttempt)
exports['vzu_circuit_hack']:ClearCooldowns(source)
exports['vzu_circuit_hack']:ClearCooldownType(source, contextType)
```

### Server events (listen via `AddEventHandler`)

```lua
AddEventHandler('vzu-circuit-hack:onStart',   function(source, data) end)
AddEventHandler('vzu-circuit-hack:onSuccess', function(source, data) end)
AddEventHandler('vzu-circuit-hack:onFail',    function(source, data) end)
AddEventHandler('vzu-circuit-hack:onCancel',  function(source, data) end)
```

Event names are **hyphenated**, lowercase, prefixed `vzu-circuit-hack:`. **Not** `vzu_circuit_hack:`. **Not** `vzu:`. **Not** capitalised.

## Detailed API

### `Start(difficulty, callback)` — v1

```lua
---@param difficulty 'easy' | 'medium' | 'hard'
---@param callback   fun(success: boolean, reason: string|nil) | nil
exports['vzu_circuit_hack']:Start(difficulty, callback)
```

Use when: quick integration, don't need rich data. Cooldown context defaults to `'default'`.

```lua
exports['vzu_circuit_hack']:Start('medium', function(success, reason)
    if success then
        TriggerServerEvent('myresource:rewardPlayer')
    elseif reason == 'cooldown' then
        -- handled internally by notifyCooldown if no callback provided
    end
end)
```

### `StartAdvanced(options)` — v2

```lua
---@class StartAdvancedOptions
---@field difficulty?   'easy' | 'medium' | 'hard' | 'custom'  -- default 'medium'
---@field customConfig? CustomConfig                           -- required if difficulty == 'custom'
---@field context?      Context                                -- metadata + cooldown bucket
---@field callbacks?    Callbacks
---
---@class CustomConfig
---@field gridSize    number  -- 4-10
---@field timeLimitMs number
---@field minClicks   number
---@field maxClicks   number
---@field label?      string
---
---@class Context
---@field type?        string   -- cooldown bucket; see Config.Cooldown.ByType
---@field targetId?    string
---@field description? string
---@field metadata?    table
---
---@class Callbacks
---@field onStart?    fun(data: SessionData)
---@field onSuccess?  fun(data: ResultData)
---@field onFail?     fun(data: ResultData)
---@field onCancel?   fun(data: ResultData)
---@field onCooldown? fun(data: { remainingMs: number })
---
---@class SessionData
---@field sessionId  string  -- 16-char alnum nonce
---@field difficulty string
---@field context    Context
---
---@class ResultData : SessionData
---@field timeMs     number
---@field clickCount number
---@field reason?    string  -- on fail only

exports['vzu_circuit_hack']:StartAdvanced(options) -- returns boolean
```

Returns `true` if the hack was opened, `false` if it bailed (disabled, already-active, invalid difficulty, missing custom config).

Complete example:

```lua
exports['vzu_circuit_hack']:StartAdvanced({
    difficulty = 'hard',
    context = {
        type        = 'safe',
        targetId    = 'safe_pacific_vault',
        description = 'Pacific Standard vault',
        metadata    = { tier = 'high', cashValue = 250000 },
    },
    callbacks = {
        onStart = function(data)
            SetTimeout(15000, function()
                TriggerServerEvent('police:silentAlarm', data.context.targetId)
            end)
        end,
        onSuccess = function(data)
            TriggerServerEvent('myheist:rewardVault', data.context.metadata.cashValue)
        end,
        onFail = function(data)
            TriggerServerEvent('police:dispatch', GetEntityCoords(PlayerPedId()))
        end,
        onCancel = function() end,  -- ESC → no penalty by default
        onCooldown = function(cd)
            local mins = math.ceil(cd.remainingMs / 60000)
            lib.notify({ description = ('Vault on cooldown: ~%d min'):format(mins), type = 'error' })
        end,
    },
})
```

### Event firing order (success path)

```
1. (client callback)     onStart
2. (server event)        vzu-circuit-hack:onStart
3. — player solves the puzzle —
4. (server event)        vzu-circuit-hack:onSuccess
5. (client callback)     onSuccess
```

Server events fire BEFORE client callbacks — server-side state is updated first.

### Result reasons (`data.reason` on fail / `Start`'s second arg)

| Reason | Meaning |
|---|---|
| `disabled` | `Config.Enabled = false` |
| `already_active` | Another hack is already open for this player |
| `invalid_difficulty` | Bad `difficulty` arg, not in `Config.Difficulties` |
| `missing_custom_config` | `difficulty = 'custom'` without `customConfig` |
| `cooldown` | Cooldown gate refused (only via `Start` cb's reason; `StartAdvanced` calls `onCooldown`) |
| `timeout` | Puzzle timer expired |
| `escape` | Player pressed ESC AND `Config.EscapeCountsAsFail = true` |
| `too_fast` | Submit faster than `Config.AntiCheat.minTimeMs` |
| `rate_limited` | Hit `Config.AntiCheat.maxAttemptsPerMinute` |
| `bad_payload` | Malformed submit |
| `session_mismatch` | Submit for a sessionId that doesn't belong to this player |

## Configuration (real defaults from `shared/config.lua`)

```lua
Config.Enabled = true
Config.Debug   = false
Config.Locale  = 'en'    -- 'en' | 'pt-BR'

Config.Difficulties = {
    easy   = { gridSize = 4, timeLimitMs = 45000, minClicks = 2, maxClicks = 5,  label = 'EASY'   },
    medium = { gridSize = 6, timeLimitMs = 30000, minClicks = 4, maxClicks = 8,  label = 'MEDIUM' },
    hard   = { gridSize = 8, timeLimitMs = 25000, minClicks = 5, maxClicks = 10, label = 'HARD'   },
}
Config.DefaultDifficulty       = 'medium'
Config.LockInDuration          = 1500           -- ms; path must hold this long to win
Config.AllowEscape             = true
Config.EscapeCountsAsFail      = false
Config.AllowRightClickReverse  = true

Config.Animation = {
    Enabled       = true,
    Dict          = 'amb@code_human_in_bus_passenger_idles@female@tablet@base',
    Name          = 'base',
    Flag          = 49,                          -- looped + upper-body only
    PreUIDelay    = 600,                         -- ms between anim start and NUI open
    UseTabletProp = true,
    PropModel     = 'prop_cs_tablet',
    PropOffset    = vector3(0.03, 0.002, -0.0),
    PropRotation  = vector3(10.0, 160.0, 0.0),
}

Config.Sounds = {
    Enabled      = true,
    MasterVolume = 0.6,
    Volumes = {
        tile_rotate   = 0.5,
        path_partial  = 1.0,
        path_complete = 0.8,
        lock_in_loop  = 0.4,
        success       = 0.9,
        fail          = 0.7,
    },
    AllowMute = true,
}

Config.Cooldown = {
    Enabled            = true,
    DefaultSeconds     = 30,
    ByType = {
        atm = 60, vehicle = 15, door = 45, computer = 90, safe = 120, default = 30,
    },
    ReductionOnSuccess = 0,    -- 0..1; multiply next cooldown by (1 - this) after a success
    PenaltyOnFail      = 0,    -- 0..1; multiply next cooldown by (1 + this) after a fail
    BypassForAdmins    = true, -- group.admin ACE skips cooldowns
}

Config.Persistence = {
    Enabled              = false,
    PersistStats         = true,
    PersistCooldowns     = true,
    PersistHistory       = true,
    AutoSaveIntervalMin  = 5,
    HistoryRetentionDays = 30,
}

Config.AntiCheat = {
    minTimeMs            = 2000,   -- reject sub-2s submits
    maxAttemptsPerMinute = 10,     -- per source
    logSuspicious        = true,
}
```

> **IMPORTANT:** these are the REAL field names. Common mistakes:
> - It is `minTimeMs` (NOT `MinSolveTimeMs`)
> - It is `maxAttemptsPerMinute` (NOT `RateLimitPerMinute`)
> - There is NO `MaxConcurrentSessions` — concurrency is enforced via the client-side `currentSessionId` guard
> - It is `PersistHistory` (NOT `PersistTopPlayers`)

## Integration patterns

### Pattern 1 — Trigger near coords with key prompt

```lua
local INTERACTION_DISTANCE = 1.5
local COORDS = vec3(-1413.66, -212.55, 46.20)

CreateThread(function()
    while true do
        local sleep = 1500
        local pos = GetEntityCoords(PlayerPedId())

        if #(pos - COORDS) < INTERACTION_DISTANCE then
            sleep = 5
            BeginTextCommandDisplayHelp('STRING')
            AddTextComponentSubstringPlayerName('~r~[E]~w~ Hack')
            EndTextCommandDisplayHelp(0, false, true, -1)

            if IsControlJustPressed(0, 38) then  -- E
                exports['vzu_circuit_hack']:StartAdvanced({
                    difficulty = 'medium',
                    context = { type = 'atm', targetId = 'atm_01' },
                    callbacks = {
                        onSuccess = function(d) TriggerServerEvent('mysrc:reward', d) end,
                        onCooldown = function(cd)
                            lib.notify({ description = ('Wait %ds'):format(math.ceil(cd.remainingMs/1000)), type = 'error' })
                        end,
                    },
                })
            end
        end

        Wait(sleep)
    end
end)
```

### Pattern 2 — Trigger via `ox_target` (preferred)

```lua
exports.ox_target:addBoxZone({
    coords = vec3(-1413.66, -212.55, 46.20),
    size   = vec3(1, 1, 2),
    options = {
        {
            label    = 'Hack ATM',
            icon     = 'fa-solid fa-laptop',
            distance = 2.5,
            onSelect = function()
                exports['vzu_circuit_hack']:StartAdvanced({
                    difficulty = 'medium',
                    context    = { type = 'atm' },
                    callbacks = {
                        onSuccess  = function() TriggerServerEvent('mysrc:atmReward') end,
                        onCooldown = function(cd)
                            lib.notify({ description = ('Wait %ds'):format(math.ceil(cd.remainingMs/1000)), type = 'error' })
                        end,
                    },
                })
            end,
        },
    },
})
```

> **For vehicles:** use `addBoxZone` at the vehicle coords, NOT `addLocalEntity` on the vehicle entity. `addLocalEntity` competes with bone-targeted options that vehicle-keys resources register, often hiding the prompt entirely. See **Common mistakes → ox_target on vehicles**.

### Pattern 3 — Server-side reward via public event (preferred for production)

Client triggers, server validates and rewards:

```lua
-- Client (any resource)
exports['vzu_circuit_hack']:StartAdvanced({
    difficulty = 'medium',
    context    = { type = 'atm', metadata = { value = 1500 } },
    -- callbacks optional here; server reacts to the public event
})

-- Server (any resource)
AddEventHandler('vzu-circuit-hack:onSuccess', function(source, data)
    if data.context.type ~= 'atm' then return end
    local reward = data.context.metadata.value or 1000

    if GetResourceState('qbx_core') == 'started' then
        local p = exports.qbx_core:GetPlayer(source)
        if p then p.Functions.AddMoney('cash', reward) end
    elseif GetResourceState('qb-core') == 'started' then
        local p = exports['qb-core']:GetCoreObject().Functions.GetPlayer(source)
        if p then p.Functions.AddMoney('cash', reward) end
    elseif GetResourceState('es_extended') == 'started' then
        local p = exports.es_extended:getSharedObject().GetPlayerFromId(source)
        if p then p.addMoney(reward) end
    end
end)
```

### Pattern 4 — Multi-stage hack chain

```lua
local function nextStage(stage)
    local difficulties = { 'easy', 'medium', 'hard' }
    local difficulty   = difficulties[stage]
    if not difficulty then
        TriggerServerEvent('myheist:complete')
        return
    end
    exports['vzu_circuit_hack']:StartAdvanced({
        difficulty = difficulty,
        context    = { type = ('heist_stage_%d'):format(stage) },
        callbacks  = {
            onSuccess = function() nextStage(stage + 1) end,
            onFail    = function() TriggerServerEvent('myheist:abort') end,
        },
    })
end

nextStage(1)
```

### Pattern 5 — Item-gated hack

```lua
local function tryHack(itemRequired)
    local hasItem = lib.callback.await('mysrc:checkItem', false, itemRequired)
    if not hasItem then
        lib.notify({ description = ('Need %s'):format(itemRequired), type = 'error' })
        return
    end
    exports['vzu_circuit_hack']:StartAdvanced({
        difficulty = 'medium',
        context    = { type = 'atm', metadata = { item = itemRequired } },
        callbacks  = {
            onFail = function()
                TriggerServerEvent('mysrc:consumeItem', itemRequired)
            end,
        },
    })
end
```

### Pattern 6 — Vehicle lockpick (canonical reference)

The bundled `examples/02_vehicle_lockpick.lua` is the **most exercised
integration**. Mirror it for any "interact with vehicle" scenario.

```lua
local function unlockVehicle(vehicle)
    if not DoesEntityExist(vehicle) then return false end

    -- Reclaim network ownership (CRITICAL — silently fails otherwise)
    NetworkRequestControlOfEntity(vehicle)
    local deadline = GetGameTimer() + 2000
    while GetGameTimer() < deadline do
        if NetworkHasControlOfEntity(vehicle) then break end
        NetworkRequestControlOfEntity(vehicle)
        Wait(100)
    end

    -- Apply unlock through every channel
    SetEntityAsMissionEntity(vehicle, true, true)
    SetVehicleDoorsLocked(vehicle, 1)                          -- 1 = unlocked
    SetVehicleDoorsLockedForAllPlayers(vehicle, false)
    SetVehicleDoorsLockedForPlayer(vehicle, PlayerId(), false)
    SetVehicleNeedsToBeHotwired(vehicle, false)
    SetVehicleAlarm(vehicle, false)

    -- Issue keys server-side (Qbox/QBCore separate lock from key system)
    local plate = GetVehicleNumberPlateText(vehicle)
    TriggerServerEvent('mysrc:giveVehicleKeys', plate)
    return true
end

exports['vzu_circuit_hack']:StartAdvanced({
    difficulty = 'medium',
    context    = { type = 'vehicle', metadata = { plate = plate } },
    callbacks = {
        onSuccess = function() unlockVehicle(vehicle) end,
    },
})
```

Server side, with `pcall` around the keys export (it errors on
"wild" spawned vehicles that lack a statebag):

```lua
RegisterNetEvent('mysrc:giveVehicleKeys', function(plate)
    local src = source
    if not plate then return end
    local delivered = false

    if GetResourceState('qbx_vehiclekeys') == 'started' then
        local ok = pcall(function() exports.qbx_vehiclekeys:GiveKeys(src, plate) end)
        delivered = ok
    end
    if not delivered and GetResourceState('qb-vehiclekeys') == 'started' then
        TriggerClientEvent('vehiclekeys:client:SetOwner', src, plate)
    end
end)
```

## Common mistakes — DO NOT DO

### ❌ Inventing exports that don't exist

```lua
-- WRONG — these are NOT real
exports['vzu_circuit_hack']:Cancel()
exports['vzu_circuit_hack']:GetDifficulties()
exports['vzu_circuit_hack']:SetTheme()
exports['vzu_circuit_hack']:Stop(source)
```

```lua
-- CORRECT — only the 11 listed in the API section above are real
```

### ❌ Wrong event names

```lua
-- WRONG
AddEventHandler('vzu_circuit_hack:success', ...)        -- underscore + lowercase
AddEventHandler('vzu-circuit-hack:complete', ...)       -- 'complete' is not an event
AddEventHandler('vzu:onHackSuccess', ...)               -- wrong prefix
AddEventHandler('vzu-circuit-hack:OnSuccess', ...)      -- wrong case
```

```lua
-- CORRECT — hyphen-separated, lowercase, fixed names
AddEventHandler('vzu-circuit-hack:onStart',   function(source, data) end)
AddEventHandler('vzu-circuit-hack:onSuccess', function(source, data) end)
AddEventHandler('vzu-circuit-hack:onFail',    function(source, data) end)
AddEventHandler('vzu-circuit-hack:onCancel',  function(source, data) end)
```

### ❌ Treating `Start` as synchronous

```lua
-- WRONG — Start returns nil, work happens via callback
local success = exports['vzu_circuit_hack']:Start('medium')
if success then ... end
```

```lua
-- CORRECT
exports['vzu_circuit_hack']:Start('medium', function(success)
    if success then ... end
end)

-- OR wrap in promise for sync-style:
local function hackAwait(difficulty)
    local p = promise.new()
    exports['vzu_circuit_hack']:Start(difficulty, function(s) p:resolve(s) end)
    return Citizen.Await(p)
end
local success = hackAwait('medium')
```

### ❌ Rewarding on the client

```lua
-- WRONG — client can spoof, money can be duped
exports['vzu_circuit_hack']:Start('medium', function(success)
    if success then
        local p = exports['qb-core']:GetCoreObject().Functions.GetPlayerData()
        -- DO NOT manipulate money client-side
    end
end)
```

```lua
-- CORRECT — server validates and rewards
exports['vzu_circuit_hack']:Start('medium', function(success)
    if success then TriggerServerEvent('mysrc:hackSuccess') end
end)

-- Server validates the active session before rewarding:
RegisterNetEvent('mysrc:hackSuccess', function()
    local src = source
    local session = exports['vzu_circuit_hack']:GetActiveSession(src)
    -- session may be nil here if the client called the event without
    -- actually completing — defensive check is recommended
    -- ... reward logic
end)
```

### ❌ Ignoring `onCooldown`

The cooldown gate fires before the hack opens. Without `onCooldown`, the
caller still gets a generic notification (4-channel fallback), but it's
better UX to handle it explicitly.

```lua
-- WRONG — caller has no chance to customise the response
exports['vzu_circuit_hack']:StartAdvanced({
    callbacks = {
        onSuccess = function() ... end,
        onFail    = function() ... end,
    },
})
```

```lua
-- CORRECT
exports['vzu_circuit_hack']:StartAdvanced({
    callbacks = {
        onSuccess  = function() ... end,
        onFail     = function() ... end,
        onCooldown = function(cd)
            lib.notify({
                description = ('Wait %ds before trying again'):format(math.ceil(cd.remainingMs / 1000)),
                type = 'error',
            })
        end,
    },
})
```

### ❌ Triggering without `context.type`

```lua
-- WRONG — cooldown applies as 'default' (30s) for ATMs, lockpicks, safes alike
exports['vzu_circuit_hack']:Start('medium', cb)
```

```lua
-- CORRECT — drives the right cooldown bucket
exports['vzu_circuit_hack']:StartAdvanced({
    difficulty = 'medium',
    context    = { type = 'atm' },     -- now uses Config.Cooldown.ByType.atm = 60s
    callbacks  = { ... },
})
```

### ❌ Calling client export from server code

```lua
-- WRONG — Start is client-side; calling from server returns nil
RegisterNetEvent('mysrc:triggerHack', function()
    exports['vzu_circuit_hack']:Start('medium', cb)
end)
```

```lua
-- CORRECT — server triggers a client event, the client resource calls the export
-- server.lua
RegisterNetEvent('mysrc:triggerHack', function()
    TriggerClientEvent('mysrc:doHack', source)
end)

-- client.lua
RegisterNetEvent('mysrc:doHack', function()
    exports['vzu_circuit_hack']:Start('medium', function(success)
        if success then TriggerServerEvent('mysrc:hackSuccess') end
    end)
end)
```

### ❌ Misusing `SetCooldown`

```lua
-- WRONG — SetCooldown does NOT change the duration; it stamps a cooldown
exports['vzu_circuit_hack']:SetCooldown('atm', 30)
```

```lua
-- CORRECT — SetCooldown(source, contextType, lastAttempt?) APPLIES the configured
-- cooldown to the given player/context. To CHANGE the duration, edit
-- Config.Cooldown.ByType in shared/config.lua and restart.
exports['vzu_circuit_hack']:SetCooldown(source, 'atm')

-- For per-call custom values, use difficulty='custom' + customConfig:
exports['vzu_circuit_hack']:StartAdvanced({
    difficulty   = 'custom',
    customConfig = { gridSize = 5, timeLimitMs = 20000, minClicks = 3, maxClicks = 6 },
    callbacks    = { ... },
})
```

### ❌ ox_target on vehicles via `addLocalEntity`

```lua
-- WRONG — competes with bone-targeted options from qbx_vehiclekeys etc;
-- the prompt often disappears at the door bone
exports.ox_target:addLocalEntity(vehicle, {
    { label = 'Hack', onSelect = ... },
})
```

```lua
-- CORRECT — register a box zone at the vehicle's coords; independent of bone targeting
local zoneId = exports.ox_target:addBoxZone({
    coords   = GetEntityCoords(vehicle),
    size     = vec3(5.5, 2.6, 2.0),
    rotation = GetEntityHeading(vehicle),
    options = {
        {
            name  = 'mysrc_hack_vehicle',
            label = 'Hack',
            icon  = 'fa-solid fa-key',
            onSelect = function()
                exports.ox_target:removeZone(zoneId)
                triggerLockpickHack(vehicle)
            end,
        },
    },
})
```

### ❌ Not reclaiming network ownership before vehicle ops

```lua
-- WRONG — silently fails if another client owns the vehicle
SetVehicleDoorsLocked(vehicle, 1)
```

```lua
-- CORRECT
NetworkRequestControlOfEntity(vehicle)
local deadline = GetGameTimer() + 2000
while GetGameTimer() < deadline do
    if NetworkHasControlOfEntity(vehicle) then break end
    NetworkRequestControlOfEntity(vehicle)
    Wait(100)
end
SetVehicleDoorsLocked(vehicle, 1)
SetVehicleDoorsLockedForAllPlayers(vehicle, false)
```

### ❌ Forgetting `pcall` around third-party exports

The lockpick saga showed that `qbx_vehiclekeys.GiveKeys` errors on
"wild" spawned vehicles. Without `pcall`, the whole flow aborts.

```lua
-- WRONG
exports.qbx_vehiclekeys:GiveKeys(source, plate)  -- raises on wild vehicles
```

```lua
-- CORRECT
local ok, err = pcall(function()
    exports.qbx_vehiclekeys:GiveKeys(source, plate)
end)
if not ok and GetResourceState('qb-vehiclekeys') == 'started' then
    TriggerClientEvent('vehiclekeys:client:SetOwner', source, plate)
end
```

### ❌ Calling `nui_devtools` in production mode

```
nui_devtools vzu_circuit_hack
> Command nui_devtools is disabled in production mode.
```

To unlock: set `set sv_master1 ""` in `misc.cfg` (marks server private,
unlocks dev console). Restart the server (not just the resource).

For diagnostics WITHOUT devtools, the resource mirrors NUI logs
(e.g. `[VZU SFX] play tile_rotate vol=0.30`) to the F8 client console
prefixed `[VZU/SFX/log]`.

## Cross-resource note (function references)

When `StartAdvanced({callbacks = { onSuccess = function ... end }})` is
called from another resource via `exports`, FiveM serialises the table
across the resource boundary. Lua functions inside become CFX *function
references* — `type()` returns `'table'` (with `__call` metamethod), NOT
`'function'`.

Versions of `vzu_circuit_hack` < 2.0 had a strict
`type(fn) == 'function'` check inside `callIfFn` that silently no-op'd
refs. Every external integration appeared to "succeed" server-side
(`[SUCCESS]` logged) but the client `onSuccess` never fired.

**v2.0 fixed this.** Just `pcall(fn, ...)` directly, which works for
both plain functions and refs:

```lua
-- The shape inside vzu_circuit_hack/client/main.lua:
local function callIfFn(fn, ...)
    if fn == nil then return end
    local ok, err = pcall(fn, ...)
    if not ok then print('callback error:', err) end
end
```

If you fork this resource, **keep this shape**.

## Bundled examples

`examples/` contains 5 production-ready integrations. Reference these
when building similar features.

| File | Scenario |
|---|---|
| `01_atm_robbery.lua` | ATM hack medium, payout cash + marked bills, optional Discord webhook, optional police alert |
| `02_vehicle_lockpick.lua` | **Canonical reference.** Lockpick with difficulty modulated by vehicle class. Demonstrates `addBoxZone`, network ownership reclaim, multi-channel unlock, keys delivery fallback chain |
| `03_door_breach.lua` | Doors with optional keycard skip path |
| `04_computer_hack.lua` | 3 tiers (residential/corporate/military) with payouts + items |
| `05_safe_crack.lua` | Safes with low/mid/high tier loot pools |

Each example is one file with `if not IsDuplicityVersion()` (client) and
`if IsDuplicityVersion()` (server) guards. Framework detection is
**inlined per-file** via a local `getPlayer(src)` helper — there is **no
shared `_bridge.lua`** in the resource.

## Test zone

`examples/_test_zone/` is a drop-in test rig. Copy as a separate resource:

```bash
cp -r resources/[vzu]/vzu_circuit_hack/examples/_test_zone \
      resources/[vzu]/vzu_circuit_hack_test_zone
```

`server.cfg`:

```cfg
ensure ox_lib
ensure vzu_circuit_hack
ensure vzu_circuit_hack_test_zone
```

In-game:

```
/vzutest list                   list scenarios
/vzutest atm                    TP to ATM, trigger hack
/vzutest lockpick               TP downtown, spawn car, lockpick (canonical reference)
/vzutest door                   TP to alley door, breach
/vzutest pc residential|corporate|military
/vzutest safe low|mid|high
/vzutest cycle                  run all 5 with 35s gap
/vzutest god                    invincibility toggle
/vzutest revive                 heal + revive (qbx_medical-aware)
/vzutest clear                  cleanup props + cooldowns
```

Useful for reproducing integration scenarios without writing custom triggers.

## Difficulty / cooldown reference tables

```
DIFFICULTY    GRID    TIMER    CLICK TARGET
easy          4×4     45s      2-5 rotations
medium        6×6     30s      4-8 rotations
hard          8×8     25s      5-10 rotations
```

```
COOLDOWN CONTEXT    DURATION  TYPICAL USE
atm                 60s       ATMs
vehicle             15s       Vehicle lockpicks
door                45s       Electronic doors
computer            90s       Computer hacks
safe                120s      Safes
default             30s       Fallback / custom
```

## Resource state guard

When integrating, guard against the resource not being started:

```lua
if GetResourceState('vzu_circuit_hack') ~= 'started' then
    print('vzu_circuit_hack not started; skipping integration')
    return
end
```

## Persistence (optional, requires `oxmysql`)

Enable via `Config.Persistence.Enabled = true`. Tables auto-create:

| Table | Purpose |
|---|---|
| `vzu_circuit_hack_stats` | Per-identifier aggregates |
| `vzu_circuit_hack_cooldowns` | Per-identifier × context_type |
| `vzu_circuit_hack_history` | Audit row per attempt |

Identifier resolution: `license:...` from `GetPlayerIdentifierByType(src, 'license')`.

> **Build note:** the persistence module ships in `server/vzu_persistence.lua` but its slot in `fxmanifest.lua` is currently parked behind a TODO due to a CFX script-loader skip on the May 2026 test bench. All consumers gracefully degrade to in-memory mode. See the `fxmanifest.lua` comment for re-enabling guidance.

## Anti-cheat surface

- **Session nonce** — every hack has a unique server-issued sessionId; submits must match
- **Min solve time** — `Config.AntiCheat.minTimeMs` (default **2000ms**); faster submits are rejected as `too_fast`
- **Rate limit** — `Config.AntiCheat.maxAttemptsPerMinute` (default **10**); rejected as `rate_limited`
- **Suspicious logging** — `[VZU/CircuitHack/SUSPICIOUS]` console line per rejection when `logSuspicious = true`

**Do not** disable anti-cheat in production. The minigame state lives client-side; without server validation, "success" can be trivially spoofed.

## Cooldown helpers — common usage

```lua
-- Server-side
local remaining = exports['vzu_circuit_hack']:GetCooldownRemaining(source, 'atm')
if remaining > 0 then
    print(('Player %d still on cooldown for %dms'):format(source, remaining))
end

local canStart = exports['vzu_circuit_hack']:CanStartHack(source, 'atm')

-- Stamp a cooldown manually
exports['vzu_circuit_hack']:SetCooldown(source, 'atm')

-- Wipe one type
exports['vzu_circuit_hack']:ClearCooldownType(source, 'atm')

-- Wipe all types
exports['vzu_circuit_hack']:ClearCooldowns(source)
```

## Stats helpers — common usage

```lua
local stats = exports['vzu_circuit_hack']:GetPlayerStats(source)
-- {
--     totalAttempts = 47,
--     successCount  = 32,
--     failCount     = 12,
--     cancelCount   = 3,
--     totalTimeMs   = 854000,
--     lastAttempt   = { result = 'success', timeMs = 18000, timestamp = 1730000000 },
-- }

local successRate = stats.totalAttempts > 0
    and stats.successCount / stats.totalAttempts
    or 0

-- Leaderboard
local top10 = exports['vzu_circuit_hack']:GetTopPlayers(10, 'successCount')
-- sortBy: 'successCount' | 'totalAttempts' | 'avgTime'
for i, entry in ipairs(top10) do
    print(('%d. %s — %d successes'):format(i, entry.name, entry.stats.successCount))
end
```

## Quick "I want to..." reference

| Task | Solution |
|---|---|
| Hack at a specific location | Pattern 1 (key prompt) or Pattern 2 (ox_target) |
| Integrate with my heist script | Pattern 3 (server event) + Pattern 4 (multi-stage) |
| Require an item to start | Pattern 5 (item gating) |
| Discord webhook on success | `AddEventHandler('vzu-circuit-hack:onSuccess', ...)` + `PerformHttpRequest` |
| Block other interactions during hack | `exports['vzu_circuit_hack']:GetActiveSession(source) ~= nil` |
| Per-target cooldown (specific ATM) | Use a unique `context.type = 'atm_pacific_main'` + `Config.Cooldown.ByType['atm_pacific_main'] = 600` |
| Adaptive difficulty | Read `GetPlayerStats(source)` server-side, pick difficulty by success rate |
| Custom inventory | Examples inline framework detection per-file (`getPlayer(src)`); copy that pattern into your wrapper |
| Custom difficulty values | `difficulty = 'custom'` + `customConfig = { gridSize, timeLimitMs, minClicks, maxClicks }` |
| Migrate from `mhacking` | `exports['vzu_circuit_hack']:Start('medium', cb)` — full guide in `docs/MIGRATION.md` |

## When to ask the user vs. assume defaults

**Assume defaults when:**
- "Add hacking to my ATM" → `difficulty = 'medium'`, `context.type = 'atm'`
- "Make a basic heist hack" → `medium`, no custom config

**Ask the user when:**
- Difficulty for a flagship feature ("hard" implies tier-based design)
- Reward amounts (depends on server economy)
- Cooldown timings (depends on server pacing)
- Discord webhook URL
- Whether to enable persistence (depends on whether `oxmysql` is in their stack)

## Pre-submission checklist (for AI assistants)

Before producing final code for the user, verify:

- [ ] Used real exports (none invented)
- [ ] Used hyphenated event names (`vzu-circuit-hack:onSuccess`)
- [ ] Server-side reward logic, NOT client-side
- [ ] Handled `onCooldown` with a user-facing notification
- [ ] Set `context.type` for proper cooldown bucket
- [ ] Used framework auto-detection if reward involves money
- [ ] `pcall` around third-party exports that may error on edge cases
- [ ] For vehicles: `addBoxZone` + network ownership reclaim + multi-channel unlock + keys delivery
- [ ] Validated session in server-side handler when applicable
- [ ] Referenced real `Config.AntiCheat` keys (`minTimeMs`, `maxAttemptsPerMinute`, `logSuspicious`) — not invented ones

## Compatibility matrix

| VZU Circuit Hack | FXServer build | Game build | Notes |
|---|---|---|---|
| 2.0.x | 7290+ | b2944+ | Recommended |
| 2.0.x | 6500+ | b2845+ | Should work, untested edge cases |

## Where to find more

- [README.md](README.md) — overview, features
- [docs/INSTALL.md](docs/INSTALL.md) — installation, dependencies, persistence, test zone
- [docs/CONFIGURATION.md](docs/CONFIGURATION.md) — every option in `shared/config.lua`
- [docs/API.md](docs/API.md) — fuller API reference (this doc is the condensed AI version)
- [docs/EVENTS.md](docs/EVENTS.md) — event reference with integration patterns
- [docs/INTEGRATION_EXAMPLES.md](docs/INTEGRATION_EXAMPLES.md) — 10 integration patterns
- [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) — common issues + lockpick lessons
- [docs/MIGRATION.md](docs/MIGRATION.md) — migrating from `mhacking`, `qb-skillbar`, etc.
- [docs/FAQ.md](docs/FAQ.md) — quick answers
- [examples/](examples/) — 5 ready-to-use integrations
- [examples/_test_zone/](examples/_test_zone/) — `/vzutest` test rig

## Versioning of this document

This `LLM_CONTEXT.md` mirrors **v2.0.0** of `vzu_circuit_hack`. If the
resource on disk has a different version (check `fxmanifest.lua`),
**prefer values from `shared/config.lua` and the source files over this
document**.

---

This document is intentionally dense and technical. It assumes the AI
assistant has basic FiveM/Lua knowledge. If the user is integrating in
a non-FiveM context, this resource doesn't apply.
