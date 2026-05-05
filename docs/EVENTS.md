# Events & Hooks

Public events fired by VZU Circuit Hack on the **server**. Listen to
these from any resource to wire the minigame into your gameplay.

## Lifecycle

```
StartAdvanced is called
        │
        ▼
[ onStart ]                      → optional pre-flight (alarm timer, analytics)
        │
        ▼
   Player plays the minigame
        │
        ├── Success ──► [ onSuccess ]   → reward, persist, log
        │
        ├── Fail ─────► [ onFail ]      → consume items, alert police, penalty
        │
        └── Cancel ───► [ onCancel ]    → no-op or refund
```

Order within a successful run:

```
1. (client callback) onStart
2. (server event)    vzu-circuit-hack:onStart
3. — player solves the puzzle —
4. (server event)    vzu-circuit-hack:onSuccess
5. (client callback) onSuccess
```

> Server events fire BEFORE the corresponding client callback completes,
> so server-side state (stats, cooldown, persistence) is updated first.

## Public events

### `vzu-circuit-hack:onStart`

Fires when a hack session begins.

```lua
AddEventHandler('vzu-circuit-hack:onStart', function(source, data)
    -- data: { sessionId, difficulty, context }
end)
```

Use cases:

```lua
-- 1. Heist alarm timer
AddEventHandler('vzu-circuit-hack:onStart', function(source, data)
    if data.context.type == 'safe' then
        SetTimeout(15000, function()
            local coords = GetEntityCoords(GetPlayerPed(source))
            TriggerClientEvent('police:alarm', -1, coords)
        end)
    end
end)

-- 2. Discord webhook for high-value attempts
AddEventHandler('vzu-circuit-hack:onStart', function(source, data)
    if data.difficulty ~= 'hard' then return end
    PerformHttpRequest('https://discord.com/api/webhooks/...', function() end, 'POST',
        json.encode({
            content = ('**%s** initiated %s hack (`%s`)'):format(
                GetPlayerName(source), data.difficulty,
                (data.context and data.context.targetId) or 'unknown'
            ),
        }),
        { ['Content-Type'] = 'application/json' }
    )
end)

-- 3. Block other interactions while hacking
local hackingPlayers = {}
AddEventHandler('vzu-circuit-hack:onStart',   function(src) hackingPlayers[src] = true end)
AddEventHandler('vzu-circuit-hack:onSuccess', function(src) hackingPlayers[src] = nil end)
AddEventHandler('vzu-circuit-hack:onFail',    function(src) hackingPlayers[src] = nil end)
AddEventHandler('vzu-circuit-hack:onCancel',  function(src) hackingPlayers[src] = nil end)

-- elsewhere:
local function canPlayerInteract(src)
    return not hackingPlayers[src]
end
```

### `vzu-circuit-hack:onSuccess`

Fires on validated success.

```lua
AddEventHandler('vzu-circuit-hack:onSuccess', function(source, data)
    -- data: { sessionId, timeMs, clickCount, difficulty, context }
end)
```

Use cases:

```lua
-- 1. Tier-based reward with speed bonus
AddEventHandler('vzu-circuit-hack:onSuccess', function(source, data)
    local base = ({ easy = 250, medium = 800, hard = 2500 })[data.difficulty] or 0
    local speedBonus = math.max(0, 1 - data.timeMs / 30000)  -- 0..1 scaling
    local payout = math.floor(base * (1 + speedBonus * 0.5))

    if GetResourceState('qbx_core') == 'started' then
        local p = exports.qbx_core:GetPlayer(source)
        if p then p.Functions.AddMoney('cash', payout, 'circuit-hack') end
    end
end)

-- 2. Per-context routing
AddEventHandler('vzu-circuit-hack:onSuccess', function(source, data)
    local ctx = data.context.type
    if ctx == 'atm' then
        TriggerClientEvent('myresource:atmCracked', source, data.context.targetId)
    elseif ctx == 'vehicle' then
        TriggerClientEvent('myresource:carUnlocked', source, data.context.metadata.plate)
    elseif ctx == 'safe' then
        TriggerClientEvent('myresource:safeOpened', source, data.context.targetId)
    end
end)

-- 3. XP / skill system with speed bonus
AddEventHandler('vzu-circuit-hack:onSuccess', function(source, data)
    local xp = ({ easy = 5, medium = 20, hard = 50 })[data.difficulty] or 0
    if data.timeMs < 10000 then xp = xp * 2 end
    exports.myskillsystem:AddXP(source, 'hacking', xp)
end)
```

### `vzu-circuit-hack:onFail`

Fires on rejection (timeout, anti-cheat, escape-as-fail).

```lua
AddEventHandler('vzu-circuit-hack:onFail', function(source, data)
    -- data: { sessionId, reason, timeMs, context }
    -- reason: 'timeout' | 'too_fast' | 'rate_limited' | 'escape'
    --       | 'bad_payload' | 'session_mismatch'
end)
```

Use cases:

```lua
-- 1. Police silent alert on safe/door fail
AddEventHandler('vzu-circuit-hack:onFail', function(source, data)
    if data.context.type == 'safe' or data.context.type == 'door' then
        TriggerClientEvent('police:silentAlert', -1, GetEntityCoords(GetPlayerPed(source)))
    end
end)

-- 2. Consume items on fail (lockpick breaks, thermal charge wasted)
AddEventHandler('vzu-circuit-hack:onFail', function(source, data)
    if not (GetResourceState('ox_inventory') == 'started') then return end

    if data.context.type == 'vehicle' then
        exports.ox_inventory:RemoveItem(source, 'lockpick', 1)
    elseif data.context.type == 'safe' and data.context.metadata.thermal_charge_used then
        exports.ox_inventory:RemoveItem(source, 'thermal_charge', 1)
    end
end)

-- 3. Streak penalty: 3 fails in a row → all hack types on cooldown for an hour
local failStreaks = {}
AddEventHandler('vzu-circuit-hack:onFail', function(source, data)
    failStreaks[source] = (failStreaks[source] or 0) + 1
    if failStreaks[source] < 3 then return end
    for _, ctx in ipairs({'atm', 'vehicle', 'door', 'safe', 'computer'}) do
        exports.vzu_circuit_hack:SetCooldown(source, ctx)
    end
end)

AddEventHandler('vzu-circuit-hack:onSuccess', function(source)
    failStreaks[source] = 0
end)
```

### `vzu-circuit-hack:onCancel`

Fires when the player presses ESC and `Config.EscapeCountsAsFail = false`.

```lua
AddEventHandler('vzu-circuit-hack:onCancel', function(source, data)
    -- data: { sessionId, context }
end)
```

Common pattern: refund items the caller consumed pre-hack but shouldn't
charge for if the player aborted.

```lua
AddEventHandler('vzu-circuit-hack:onCancel', function(source, data)
    if data.context.type == 'safe' and data.context.metadata.thermal_charge_used then
        exports.ox_inventory:AddItem(source, 'thermal_charge', 1)
    end
end)
```

## Internal events (do NOT trigger manually)

These exist for the internal client→server pipeline and are **not** part
of the public API.

| Event | Purpose |
|---|---|
| `vzu-circuit-hack:server:registerSession` | Anti-cheat session handshake |
| `vzu-circuit-hack:server:onStart` | Internal hook trigger |
| `vzu-circuit-hack:server:onSuccess` | Internal hook trigger |
| `vzu-circuit-hack:server:onFail` | Internal hook trigger |
| `vzu-circuit-hack:server:onCancel` | Internal hook trigger |
| `vzu-circuit-hack:result` (client) | UI feedback channel |

The public `vzu-circuit-hack:onStart` etc. are emitted by the server
inside the matching internal handlers.

## Server events vs. client callbacks

The same lifecycle is exposed two ways. Pick based on scope.

| Aspect | Server events | Client callbacks (`StartAdvanced.callbacks`) |
|---|---|---|
| Where | Server-side `AddEventHandler` | Client-side, scoped to the StartAdvanced call |
| Receives | `(source, data)` | `(data)` |
| Use case | Cross-resource integration, persistence, cross-cutting logic | Localised response — UI feedback, notifications, the specific gameplay action |
| Stability | Public, stable | Public, stable |

**Recommended split:**
- Things that should happen **regardless of which resource called the hack** → server event
- Things that are **specific to this hack call** (e.g. unlock the specific car the player just lockpicked) → client callback

## Performance notes

```lua
-- ❌ Heavy work blocks the event loop
AddEventHandler('vzu-circuit-hack:onSuccess', function(source, data)
    local rows = MySQL.query.await('SELECT * FROM big_table')  -- blocks
    -- ...
end)

-- ✅ Defer to a thread
AddEventHandler('vzu-circuit-hack:onSuccess', function(source, data)
    CreateThread(function()
        local rows = MySQL.query.await('SELECT * FROM big_table')
        -- ...
    end)
end)
```

- Each handler runs synchronously in registration order.
- Avoid registering the same event in 50+ resources — every dispatch
  iterates all handlers.
- For high-volume integrations, prefer one consolidator resource that
  fans out to your subsystems.

## Result reason cheat sheet

When `onFail.data.reason` is set, possible values:

| Reason | Meaning |
|---|---|
| `timeout` | Puzzle timer expired |
| `too_fast` | Submit faster than `Config.AntiCheat.minTimeMs` |
| `rate_limited` | Player hit `Config.AntiCheat.maxAttemptsPerMinute` |
| `escape` | ESC pressed AND `EscapeCountsAsFail = true` |
| `bad_payload` | Malformed submit (likely tampering) |
| `session_mismatch` | Submit for a sessionId that doesn't belong to this player |
| `disabled` | Server has `Config.Enabled = false` |
| `fail` | Generic fallback when none of the above match |

The full list is also in [API.md → Result reasons](API.md#result-reasons).
