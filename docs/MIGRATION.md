# Migration Guide

Migrating to VZU Circuit Hack from another minigame.

## What you gain

| Feature | mhacking | qb-skillbar | ox_lib skillCheck | VZU Circuit Hack |
|---|---|---|---|---|
| Server-side validation | No | No | Partial | **Yes** |
| Cooldown system | No | No | No | **Yes (per-context)** |
| Player stats | No | No | No | **Yes (+ leaderboard)** |
| Persistence | No | No | No | **Optional (oxmysql)** |
| Tablet animation | No | No | No | **Yes** |
| Configurable SFX | No | No | No | **Yes (6 cues + mute)** |
| 5 example resources | No | No | No | **Yes** |
| Complexity per hack | Low (5-15s) | Trivial (<2s) | Trivial (<2s) | Substantial (10-30s) |

VZU is for moments where the player should feel like they're actually
hacking. For 2-second reaction-timing skill checks, stick with
`ox_lib skillCheck` — different tool, different job.

## From `mhacking`

[mhacking](https://github.com/Mobius1/mhacking) is the most common
incumbent.

### API differences

```lua
-- mhacking
mhacking:Start(letters, time, function(success)
    -- ...
end)

-- VZU
exports.vzu_circuit_hack:Start('medium', function(success, reason)
    -- ...
end)
```

### Difficulty mapping

mhacking is letter-count + seconds. VZU is grid-size + click-target.
Rough equivalence:

| mhacking params | VZU equivalent |
|---|---|
| `letters: 5,  time: 30` | `'easy'`   (4×4, 45s, click 2-5) |
| `letters: 8,  time: 25` | `'medium'` (6×6, 30s, click 4-8) |
| `letters: 12, time: 20` | `'hard'`   (8×8, 25s, click 5-10) |

For exact parity, use `'custom'`:

```lua
exports.vzu_circuit_hack:StartAdvanced({
    difficulty = 'custom',
    customConfig = {
        gridSize    = 6,
        timeLimitMs = 25000,
        minClicks   = 5,
        maxClicks   = 8,
        label       = 'CUSTOM',
    },
    callbacks = { ... },
})
```

### Find / replace pass

```bash
grep -rn "mhacking:Start" your_resources/
```

For each match:

```diff
- mhacking:Start(8, 25, function(success)
+ exports.vzu_circuit_hack:Start('medium', function(success)
```

## From `qb-skillbar` / `ox_lib skillCheck`

These are timing-based. Migrating to VZU means **changing the gameplay
paradigm** from "hit the timing window" to "solve a puzzle" — make sure
that's what you want.

```lua
-- ox_lib skillCheck
local success = lib.skillCheck({'easy', 'easy', 'easy'}, {'w', 'a', 's'})
if success then ... end

-- VZU equivalent (callback-based)
exports.vzu_circuit_hack:Start('easy', function(success)
    if success then ... end
end)
```

### Want a synchronous wrapper?

VZU is callback-based. If you have a sync-style codebase, wrap with a
promise:

```lua
function CircuitHackAwait(difficulty)
    local p = promise.new()
    exports.vzu_circuit_hack:Start(difficulty, function(success)
        p:resolve(success)
    end)
    return Citizen.Await(p)
end

-- Usage
local success = CircuitHackAwait('medium')
if success then ... end
```

## From `ps-hacking` / `qb-hacking`

Typing-based skill checks; same pattern as `mhacking`.

```lua
-- ps-hacking
ps_hacking.start({ duration = 5000, blocks = 5 }, function(result)
    if result then ... end
end)

-- VZU
exports.vzu_circuit_hack:Start('easy', function(success)
    if success then ... end
end)
```

## From `okok` skill checks

```lua
-- okokScripts
exports.okokSkillcheck:start({...}, function(success) ... end)

-- VZU
exports.vzu_circuit_hack:Start('medium', function(success) ... end)
```

## From a custom in-house skill check

The simplest migration:

```diff
- local success = MyCustomHack()
- if success then GiveReward() end
+ exports.vzu_circuit_hack:StartAdvanced({
+     difficulty = 'medium',
+     context    = { type = 'mycustom' },
+     callbacks = {
+         onSuccess = function() GiveReward() end,
+     },
+ })
```

For server-authoritative rewards (recommended), move the reward to a
server event handler:

```lua
-- server.lua (anywhere, in any resource)
AddEventHandler('vzu-circuit-hack:onSuccess', function(source, data)
    if data.context.type == 'mycustom' then
        GivePlayerReward(source)
    end
end)
```

## Theming migration

If you'd themed your old skill check, the VZU palette is in CSS custom
properties at the top of `nui/src/index.css`:

```css
:root {
  --vzu-green:        #00FF41;
  --vzu-green-bright: #80FF80;
  --vzu-green-dim:    #006622;
  --vzu-bg:           #050A05;
  --vzu-surface:      #0B1B0B;
  --vzu-panel-border: rgba(0, 255, 65, 0.2);
  --vzu-text:         #B8FFB8;
  --vzu-text-dim:     #4A7A4A;
  /* ... */
}
```

Edit, then rebuild:

```bash
cd nui
npm run build
```

Restart the resource and the new theme is live.

## Cooldown migration

Most legacy minigames have no cooldown system. VZU adds one — review
**before** rolling out:

```lua
Config.Cooldown = {
    Enabled        = true,
    DefaultSeconds = 30,
    ByType = {
        atm      = 60,
        vehicle  = 15,
        door     = 45,
        computer = 90,
        safe     = 120,
        default  = 30,
    },
    BypassForAdmins = true,
}
```

To match legacy "no cooldown" behaviour:

```lua
Config.Cooldown.Enabled = false
```

## Stats / leaderboard migration

If you had homegrown stats, move them under VZU's stats system:

```lua
-- Old custom stats
function recordHackResult(source, success) ... end

-- Now exposed via the resource:
local stats = exports.vzu_circuit_hack:GetPlayerStats(source)
local top   = exports.vzu_circuit_hack:GetTopPlayers(10, 'successCount')
```

If you want both in parallel (e.g. you have non-hack skill checks
tracking the same metric), keep your custom system — VZU's stats are
opt-in via `Config.Persistence.PersistStats`.

## Migration checklist

- [ ] Audit every `Start` call in your codebase — replace with the VZU
      export
- [ ] Map old difficulty params to VZU's `easy` / `medium` / `hard` (or
      use `'custom'` for exact parity)
- [ ] Add `context.type` to every `StartAdvanced` call so cooldowns can
      be tuned per-scenario
- [ ] Move reward logic to `onSuccess` callback (or to a server event
      handler if you want it cross-resource)
- [ ] Playtest each difficulty — VZU's spatial puzzle feels different
      from typing / timing skill checks; re-tune time limits if needed
- [ ] Decide on cooldowns (`Config.Cooldown.Enabled`, per-context durations)
- [ ] Decide on persistence (`Config.Persistence.Enabled`)
- [ ] Update your server's resource manifest to include `vzu_circuit_hack`
- [ ] Remove the old minigame resource once all callers are migrated

## Need help migrating?

Open a [GitHub issue](https://github.com/vizuugit/vzu_circuit_hack/issues)
describing your current minigame and use case. We'll suggest the
cleanest VZU equivalent.
