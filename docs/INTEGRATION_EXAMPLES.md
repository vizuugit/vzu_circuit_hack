# Integration Examples

Patterns and recipes for integrating VZU Circuit Hack in common
gameplay scenarios.

The five ready-to-use examples in `examples/` cover the most frequent
shapes (ATM, lockpick, door, PC, safe). This doc collects **patterns
that span multiple scenarios** — read it after you've skimmed the
example files.

> **Canonical reference:** every pattern below is informed by what
> shipped in `examples/02_vehicle_lockpick.lua` and the test-zone
> walkthrough. The lockpick is the most exercised integration in this
> codebase — when in doubt, mirror it.

## Pattern 0 — The lockpick blueprint (read first)

Every solid integration in this codebase follows the same bones. Map
each piece to your scenario:

```lua
-- 1. Detect / pick a target (vehicle, prop, coord zone)
-- 2. Check pre-conditions (item required? not on cooldown?)
-- 3. Register an ox_target prompt that triggers the hack
-- 4. In the trigger handler, call StartAdvanced
-- 5. In onSuccess, reclaim network ownership of the target if needed,
--    then apply the state change through MULTIPLE channels
-- 6. In onFail/onCancel, decide whether to consume items and/or alert
-- 7. Always pcall calls into other resources (qbx_*, ox_*, etc.)
```

The five gotchas the lockpick saga surfaced — apply to ANY scenario:

| # | Gotcha | Mitigation |
|---|---|---|
| 1 | `ox_target.addLocalEntity` on a vehicle conflicts with bone-targeted options from vehicle-keys mods | Use `addBoxZone` at the entity's coords instead |
| 2 | `SetVehicleDoorsLocked(...)` silently fails if you don't own the network | `NetworkRequestControlOfEntity` in a retry loop before applying state |
| 3 | One unlock channel isn't enough across all clients | Apply through 4-5 channels in sequence (`...ForAllPlayers`, `...ForPlayer`, `NeedsToBeHotwired`, `Alarm`) |
| 4 | Door opens but engine won't start (Qbox keys are separate from lock) | After unlock, `TriggerServerEvent` to give keys via `qbx_vehiclekeys.GiveKeys` (with `qb-vehiclekeys` fallback) |
| 5 | `onSuccess` from another resource silently no-ops | Update `vzu_circuit_hack` to v2.0+ — the `callIfFn` cross-resource fix is in place |

## Pattern 1 — Per-target cooldown

Different ATMs / safes / doors should have **independent** cooldowns.

```lua
-- Define a unique id per location
local atms = {
    { id = 'atm_pacific_01', coords = vec3(...) },
    { id = 'atm_pacific_02', coords = vec3(...) },
}

exports.vzu_circuit_hack:StartAdvanced({
    difficulty = 'medium',
    context = {
        type     = ('atm_%s'):format(currentAtm.id),  -- per-atm context
        targetId = currentAtm.id,
    },
    callbacks = { ... },
})
```

Then per-target cooldown in `Config`:

```lua
Config.Cooldown.ByType['atm_pacific_01'] = 600
Config.Cooldown.ByType['atm_pacific_02'] = 300
```

## Pattern 2 — Tier-based reward with speed bonus

```lua
AddEventHandler('vzu-circuit-hack:onSuccess', function(source, data)
    local base = ({ easy = 250, medium = 800, hard = 2500 })[data.difficulty] or 250

    -- Speed bonus: faster = up to 50% extra
    local speedBonus = math.max(0, 1 - (data.timeMs / 30000))
    local final      = math.floor(base * (1 + speedBonus * 0.5))

    -- Click penalty: thrashing the rotate button reduces payout
    local expected = ({ easy = 5, medium = 8, hard = 10 })[data.difficulty] or 5
    if data.clickCount > expected * 1.5 then
        final = math.floor(final * 0.9)
    end

    if GetResourceState('qbx_core') == 'started' then
        local p = exports.qbx_core:GetPlayer(source)
        if p then p.Functions.AddMoney('cash', final, 'circuit-hack') end
    end
end)
```

## Pattern 3 — Cascading hack chain

Player hacks the front door, success unlocks alarm, success unlocks
vault.

```lua
-- Server-side conductor
local function nextStage(source, stage)
    if stage > 3 then
        TriggerEvent('myheist:rewardFinal', source)
        return
    end
    local difficulty = ({ 'medium', 'medium', 'hard' })[stage]
    TriggerClientEvent('myheist:hackStage', source, stage, difficulty)
end

-- Client-side dispatch
RegisterNetEvent('myheist:hackStage', function(stage, difficulty)
    exports.vzu_circuit_hack:StartAdvanced({
        difficulty = difficulty,
        context    = { type = ('chain_%d'):format(stage) },
        callbacks  = {
            onSuccess = function()
                TriggerServerEvent('myheist:stageDone', stage)
            end,
            onFail = function()
                TriggerServerEvent('myheist:abort', stage)
            end,
        },
    })
end)

-- Server reacts
RegisterNetEvent('myheist:stageDone', function(stage)
    nextStage(source, stage + 1)
end)
```

## Pattern 4 — Time-pressure with consequences

Hack in N seconds, OR the alarm triggers anyway.

```lua
exports.vzu_circuit_hack:StartAdvanced({
    difficulty = 'medium',
    context    = { type = 'safe' },
    callbacks  = {
        onStart = function()
            -- Schedule alarm at 25s regardless of completion
            SetTimeout(25000, function()
                if exports.vzu_circuit_hack:IsActive() then
                    -- Player is still solving → alarm goes off
                    TriggerServerEvent('police:vaultBreach')
                end
            end)
        end,
        onSuccess = function(data)
            if data.timeMs < 20000 then
                TriggerServerEvent('myheist:cleanReward')   -- beat the alarm
            else
                TriggerServerEvent('myheist:dirtyReward')   -- police already alerted
            end
        end,
    },
})
```

## Pattern 5 — Cooperative hack (two players)

Both must complete their own puzzle within a window.

```lua
-- Each client triggers their own hack, passing the partner's source
exports.vzu_circuit_hack:StartAdvanced({
    difficulty = 'medium',
    context    = {
        type     = 'coop',
        metadata = { partner = playerBSource, role = 'A' },
    },
    callbacks = {
        onSuccess = function(d)
            TriggerServerEvent('coop:partnerComplete', d.context.metadata.partner, 'A')
        end,
    },
})

-- Server-side
local pairs_state = {}
RegisterNetEvent('coop:partnerComplete', function(partner, role)
    local me  = source
    local key = ('%d_%d'):format(math.min(me, partner), math.max(me, partner))

    pairs_state[key] = pairs_state[key] or {}
    pairs_state[key][role] = true

    if pairs_state[key].A and pairs_state[key].B then
        TriggerClientEvent('coop:bothCompleted', me)
        TriggerClientEvent('coop:bothCompleted', partner)
        pairs_state[key] = nil
    end
end)
```

## Pattern 6 — Item-gated hack with pcall'd item check

Hack requires a specific item; item is consumed only on success
(or fail, depending on the scenario).

```lua
local function tryHack(itemRequired, consumeOnFail)
    -- Server-side check via lib.callback
    local ok = lib.callback.await('myresource:hasItem', false, itemRequired)
    if not ok then
        lib.notify({
            description = ('You need a %s'):format(itemRequired),
            type = 'error',
        })
        return
    end

    exports.vzu_circuit_hack:StartAdvanced({
        difficulty = 'medium',
        callbacks = {
            onSuccess = function()
                TriggerServerEvent('myresource:consumeAndReward', itemRequired)
            end,
            onFail = function()
                if consumeOnFail then
                    TriggerServerEvent('myresource:consumeItem', itemRequired)
                end
            end,
        },
    })
end
```

Server side, ALWAYS `pcall` the inventory call (the lockpick saga
showed why — `qbx_vehiclekeys` errored on wild-spawned vehicles, but
the `pcall` let us fall back to `qb-vehiclekeys`):

```lua
RegisterNetEvent('myresource:consumeAndReward', function(item)
    local src = source
    if GetResourceState('ox_inventory') ~= 'started' then return end

    local ok, err = pcall(function()
        exports.ox_inventory:RemoveItem(src, item, 1)
    end)
    if not ok then
        print(('[myresource] consume failed: %s'):format(tostring(err)))
        return
    end
    GiveReward(src)
end)
```

## Pattern 7 — Vehicle lockpick chained with hotwire (canonical)

Real-world flow: lockpick → drive in. Mirrors what's in the test_zone.

```lua
local function unlockVehicle(vehicle)
    if not DoesEntityExist(vehicle) then return false end

    -- Reclaim network ownership with retries
    NetworkRequestControlOfEntity(vehicle)
    local deadline = GetGameTimer() + 2000
    while GetGameTimer() < deadline do
        if NetworkHasControlOfEntity(vehicle) then break end
        NetworkRequestControlOfEntity(vehicle)
        Wait(100)
    end

    -- Apply unlock through every channel
    SetEntityAsMissionEntity(vehicle, true, true)
    SetVehicleDoorsLocked(vehicle, 1)
    SetVehicleDoorsLockedForAllPlayers(vehicle, false)
    SetVehicleDoorsLockedForPlayer(vehicle, PlayerId(), false)
    SetVehicleNeedsToBeHotwired(vehicle, false)
    SetVehicleAlarm(vehicle, false)

    -- Visual cue: pop the driver door
    SetVehicleDoorOpen(vehicle, 0, false, false)
    CreateThread(function()
        Wait(1500)
        if DoesEntityExist(vehicle) then
            SetVehicleDoorShut(vehicle, 0, false)
        end
    end)

    -- Issue keys server-side (Qbox/QBCore separate the lock from the key)
    local plate = GetVehicleNumberPlateText(vehicle)
    TriggerServerEvent('myresource:giveVehicleKeys', plate)

    return true
end

exports.vzu_circuit_hack:StartAdvanced({
    difficulty = 'medium',
    context    = { type = 'vehicle', metadata = { plate = plate } },
    callbacks = {
        onSuccess = function()
            unlockVehicle(vehicle)
        end,
        onFail = function()
            -- Optional: break the lockpick item
            TriggerServerEvent('myresource:breakLockpick')
        end,
    },
})
```

Server side:

```lua
RegisterNetEvent('myresource:giveVehicleKeys', function(plate)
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

## Pattern 8 — Adaptive difficulty using stats

Difficulty scales with the player's existing success rate.

```lua
-- server.lua
local function adaptiveDifficulty(source)
    local stats = exports.vzu_circuit_hack:GetPlayerStats(source)
    if not stats or stats.totalAttempts < 5 then
        return 'easy'   -- onboarding
    end
    local successRate = stats.successCount / stats.totalAttempts
    if successRate > 0.8 then return 'hard'   end
    if successRate > 0.5 then return 'medium' end
    return 'easy'
end

RegisterNetEvent('myresource:requestHack', function()
    local src        = source
    local difficulty = adaptiveDifficulty(src)
    TriggerClientEvent('myresource:adaptiveHack', src, difficulty)
end)

-- client.lua
RegisterNetEvent('myresource:adaptiveHack', function(difficulty)
    exports.vzu_circuit_hack:Start(difficulty, function(success)
        -- ...
    end)
end)
```

## Pattern 9 — Discord webhook on hard hacks

```lua
local DISCORD_WEBHOOK = 'https://discord.com/api/webhooks/...'

AddEventHandler('vzu-circuit-hack:onSuccess', function(source, data)
    if data.difficulty ~= 'hard' then return end

    local timeStr = string.format('%.1fs', data.timeMs / 1000)
    PerformHttpRequest(DISCORD_WEBHOOK, function() end, 'POST',
        json.encode({
            embeds = {{
                title  = 'High-difficulty hack completed',
                color  = 65281,
                fields = {
                    { name = 'Player',  value = GetPlayerName(source),                  inline = true },
                    { name = 'Type',    value = data.context.type or 'default',         inline = true },
                    { name = 'Time',    value = timeStr,                                inline = true },
                    { name = 'Clicks',  value = tostring(data.clickCount),              inline = true },
                    { name = 'Target',  value = data.context.targetId or 'n/a',         inline = false },
                },
                timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ'),
            }},
        }),
        { ['Content-Type'] = 'application/json' }
    )
end)
```

## Pattern 10 — Anti-spam progressive penalty

Three fails inside 5 minutes → all hack types locked for 30 minutes.

```lua
local recentFails = {}    -- table<source, list<unix_seconds>>

AddEventHandler('vzu-circuit-hack:onFail', function(source)
    recentFails[source] = recentFails[source] or {}
    table.insert(recentFails[source], os.time())

    -- Trim to last 5 min
    local cutoff = os.time() - 300
    local kept   = {}
    for _, ts in ipairs(recentFails[source]) do
        if ts > cutoff then table.insert(kept, ts) end
    end
    recentFails[source] = kept

    if #kept >= 3 then
        for _, ctxType in ipairs({ 'atm', 'vehicle', 'door', 'computer', 'safe' }) do
            -- Stamp a fresh cooldown using the context's configured duration
            exports.vzu_circuit_hack:SetCooldown(source, ctxType, { result = 'fail' })
        end
        TriggerClientEvent('myresource:lockoutNotice', source)
        recentFails[source] = nil
    end
end)

AddEventHandler('vzu-circuit-hack:onSuccess', function(source)
    recentFails[source] = nil    -- streak resets on a clean success
end)
```

## Best practices recap

1. **Always set `context.type`** even if you don't have a specific
   cooldown for it. You'll thank yourself when you add per-target
   cooldowns later.
2. **Use `targetId`** for unique objects — enables per-target tracking
   without re-architecture.
3. **Validate on the server.** Never grant rewards purely on a client
   `onSuccess`. Use `vzu-circuit-hack:onSuccess` server-side or have
   the `onSuccess` client callback `TriggerServerEvent` into validated
   server logic.
4. **Handle `onCooldown`** explicitly — better UX than the default
   silent gate-block.
5. **`pcall` every external resource export.** Inventory, keys,
   targeting — they all error on edge cases. The lockpick saga is
   proof that `pcall` is the difference between a working integration
   and silent breakage.
6. **Update to v2.0+** before doing any cross-resource integration.
   Older `callIfFn` rejects CFX function references.

## Need a pattern not covered?

Open an issue describing your scenario. If it's a common shape, we'll
add it here.
