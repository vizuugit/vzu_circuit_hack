# Configuration

Complete reference for `shared/config.lua`. Every option is documented
inline in the source file too — this page is the navigable summary.

## Quick reference

| Section | Purpose |
|---|---|
| [`Config.Enabled`](#configenabled) | Master kill-switch |
| [`Config.Debug`](#configdebug) | Verbose logging + dev commands |
| [`Config.Locale`](#configlocale) | UI language |
| [`Config.Difficulties`](#configdifficulties) | Per-tier grid / time / clicks |
| [`Config.DefaultDifficulty`](#configdefaultdifficulty) | Picked when called without args |
| [`Config.LockInDuration`](#configlockinduration) | Lock-in window before submit |
| [`Config.AllowEscape`](#configallowescape) / `EscapeCountsAsFail` | ESC behaviour |
| [`Config.AllowRightClickReverse`](#configallowrightclickreverse) | Right-click counter-rotate |
| [`Config.Animation`](#configanimation) | Tablet animation + prop |
| [`Config.Sounds`](#configsounds) | SFX system |
| [`Config.AntiCheat`](#configanticheat) | Server-side validation thresholds |
| [`Config.Cooldown`](#configcooldown) | Per-context cooldowns |
| [`Config.Persistence`](#configpersistence) | Optional MySQL persistence |
| [`Config.Events`](#configevents) | Public event names |

## Config.Enabled

```lua
Config.Enabled = true
```

| Type | Default |
|---|---|
| `boolean` | `true` |

When `false`, every `StartAdvanced` call returns `false` immediately and
fires `onFail` with `reason = 'disabled'`.

## Config.Debug

```lua
Config.Debug = false
```

| Type | Default |
|---|---|
| `boolean` | `false` |

Enables verbose `[VZU/CircuitHack/...]` console prints AND unlocks the
`/circuithackbench`, `/circuithackdebug`, `/circuithacktest` commands.
Set to `false` in production.

## Config.Locale

```lua
Config.Locale = 'en'
```

| Type | Range |
|---|---|
| `string` | `'en'` &#124; `'pt-BR'` |

To add a new language:

1. Create `shared/locales/<code>.lua` mirroring `en.lua` (keep every key).
2. Set `Config.Locale = '<code>'`.
3. Restart the resource.

The full strings table is shipped to the NUI on every `open` payload, so
locale changes are atomic — no need to rebuild the NUI bundle.

## Config.Difficulties

```lua
Config.Difficulties = {
    easy   = { gridSize = 4, timeLimitMs = 45000, minClicks = 2, maxClicks = 5,  label = 'EASY'   },
    medium = { gridSize = 6, timeLimitMs = 30000, minClicks = 4, maxClicks = 8,  label = 'MEDIUM' },
    hard   = { gridSize = 8, timeLimitMs = 25000, minClicks = 5, maxClicks = 10, label = 'HARD'   },
}
```

| Field | Type | Description |
|---|---|---|
| `gridSize` | `number` | NxN grid (4-10 supported by the generator) |
| `timeLimitMs` | `number` | Hard timer in **milliseconds** |
| `minClicks` | `number` | Lower bound for the *cheapest-path* click target |
| `maxClicks` | `number` | Upper bound for the *cheapest-path* click target |
| `label` | `string` | UI label (overridden by locale `difficulty_<key>` if present) |

> **About click ranges:** "clicks" here means the minimum number of
> rotations along the cheapest IN→OUT path — NOT the sum across every
> tile. The numbers are intentionally low (2-10) because the generator
> uses a Dijkstra bottleneck attack that hits the target precisely.
> Earlier rounds advertised 5-25 / 25-40 but those were summing rotation
> distance over all tiles; the puzzle could actually be solved in 1-3
> rotations because filler tiles weren't on the cheapest path.

## Config.DefaultDifficulty

```lua
Config.DefaultDifficulty = 'medium'
```

Used when `/circuithack` is invoked without args, or when
`StartAdvanced({})` is called with no `difficulty`.

## Config.LockInDuration

```lua
Config.LockInDuration = 1500
```

| Type | Range | Default |
|---|---|---|
| `number` (ms) | 500-5000 | 1500 |

How long the IN→OUT path must remain valid before the success branch
fires. Prevents accidental wins from a glance rotation that passes
through a complete state.

## Config.AllowEscape

```lua
Config.AllowEscape = true
Config.EscapeCountsAsFail = false
```

| Field | Type | Default | Description |
|---|---|---|---|
| `AllowEscape` | `boolean` | `true` | Allow the player to ESC out |
| `EscapeCountsAsFail` | `boolean` | `false` | Treat ESC as a fail (fires `onFail`) instead of a cancel |

## Config.AllowRightClickReverse

```lua
Config.AllowRightClickReverse = true
```

When `true`, right-click rotates a tile counter-clockwise (-90°). When
`false`, both buttons rotate +90°.

## Config.Animation

```lua
Config.Animation = {
    Enabled       = true,
    Dict          = 'amb@code_human_in_bus_passenger_idles@female@tablet@base',
    Name          = 'base',
    Flag          = 49,
    PreUIDelay    = 600,
    UseTabletProp = true,
    PropModel     = 'prop_cs_tablet',
    PropOffset    = vector3(0.03, 0.002, -0.0),
    PropRotation  = vector3(10.0, 160.0, 0.0),
}
```

| Field | Type | Default | Notes |
|---|---|---|---|
| `Enabled` | `boolean` | `true` | Master toggle. When `false`, NUI opens with no anim/prop. |
| `Dict` | `string` | tablet idle | Any valid anim dict |
| `Name` | `string` | `'base'` | Clip name within the dict |
| `Flag` | `number` | `49` | TaskPlayAnim flags (49 = looped + upper-body only) |
| `PreUIDelay` | `number` (ms) | `600` | Gap between anim start and NUI open. 0 = open immediately. |
| `UseTabletProp` | `boolean` | `true` | Attach a prop to the right-hand bone (60309) |
| `PropModel` | `string` &#124; `hash` | `'prop_cs_tablet'` | Any valid object model |
| `PropOffset` | `vector3` | `(0.03, 0.002, 0)` | Position relative to the bone |
| `PropRotation` | `vector3` | `(10.0, 160.0, 0)` | Rotation relative to the bone (degrees) |

## Config.Sounds

```lua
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
```

| Field | Type | Default | Description |
|---|---|---|---|
| `Enabled` | `boolean` | `true` | Master switch for the NUI SFX layer |
| `MasterVolume` | `number` | `0.6` | Multiplier applied on top of every per-event volume |
| `Volumes.<name>` | `number` | varies | Per-event volume (`0.0` to `1.0`). Final = `MasterVolume × Volumes[name]`. Missing keys default to `0.5`. |
| `AllowMute` | `boolean` | `true` | Allow `[M]` toggle while NUI is open |

**Replacing sounds:** drop your own MP3 files in `sounds/` keeping the
filenames (`tile_rotate.mp3`, `path_partial.mp3`, etc.). No code change
required.

## Config.AntiCheat

```lua
Config.AntiCheat = {
    minTimeMs            = 2000,
    maxAttemptsPerMinute = 10,
    logSuspicious        = true,
}
```

| Field | Type | Default | Description |
|---|---|---|---|
| `minTimeMs` | `number` (ms) | `2000` | Reject submits faster than this — the NUI lock-in alone takes 1.5s, so a sub-2s solve is not human |
| `maxAttemptsPerMinute` | `number` | `10` | Hard cap on submits per source per minute. Eleventh attempt returns `rate_limited`. |
| `logSuspicious` | `boolean` | `true` | Print `[VZU/CircuitHack] suspicious submit ...` on the server console for every rejection |

> Disabling anti-cheat is **strongly discouraged** in production. The
> minigame state lives client-side; without server-side validation,
> "success" can be spoofed.

## Config.Cooldown

```lua
Config.Cooldown = {
    Enabled            = true,
    DefaultSeconds     = 30,
    ByType = {
        atm      = 60,
        vehicle  = 15,
        door     = 45,
        computer = 90,
        safe     = 120,
        default  = 30,
    },
    ReductionOnSuccess = 0,
    PenaltyOnFail      = 0,
    BypassForAdmins    = true,
}
```

| Field | Type | Default | Description |
|---|---|---|---|
| `Enabled` | `boolean` | `true` | Master cooldown switch |
| `DefaultSeconds` | `number` | `30` | Fallback when `context.type` is missing or unknown |
| `ByType.<type>` | `number` | varies | Per-context cooldown in seconds |
| `ReductionOnSuccess` | `number` | `0` | `0..1`. After a success, multiply the next cooldown by `(1 - this)`. |
| `PenaltyOnFail` | `number` | `0` | `0..1`. After a fail, multiply the next cooldown by `(1 + this)`. |
| `BypassForAdmins` | `boolean` | `true` | Players with the `group.admin` ACE skip cooldowns entirely |

**Adding a context type:** just include a key in `ByType` (e.g.
`bank_safe = 300`) and pass `context = { type = 'bank_safe' }` in
`StartAdvanced`. No other changes needed.

## Config.Persistence

```lua
Config.Persistence = {
    Enabled              = false,
    PersistStats         = true,
    PersistCooldowns     = true,
    PersistHistory       = true,
    AutoSaveIntervalMin  = 5,
    HistoryRetentionDays = 30,
}
```

| Field | Type | Default | Description |
|---|---|---|---|
| `Enabled` | `boolean` | `false` | Master switch. Requires `oxmysql` started. |
| `PersistStats` | `boolean` | `true` | Save aggregate per-player stats |
| `PersistCooldowns` | `boolean` | `true` | Save active cooldowns so they survive restart |
| `PersistHistory` | `boolean` | `true` | Append every attempt to the history table |
| `AutoSaveIntervalMin` | `number` (min) | `5` | `0` = save only on disconnect / resource stop |
| `HistoryRetentionDays` | `number` | `30` | Trim history rows older than N days at boot. `0` = keep forever. |

Identifier resolution is `license:...` from `GetPlayerIdentifierByType`.
See [INSTALL.md → Optional persistence](INSTALL.md#optional--enable-persistence)
for the full setup.

## Config.Events

```lua
Config.Events = {
    onStart   = 'vzu-circuit-hack:onStart',
    onResult  = 'vzu-circuit-hack:onResult',
    onSuccess = 'vzu-circuit-hack:onSuccess',
    onFail    = 'vzu-circuit-hack:onFail',
}
```

Public event names dispatched on the SERVER for every hack lifecycle
event. Override only if a name collision exists in your stack.

See [EVENTS.md](EVENTS.md) for full payloads and integration patterns.

## Best practices

### Roleplay servers

```lua
Config.Cooldown.ByType.atm = 1800   -- 30 min between ATM hacks
Config.Cooldown.PenaltyOnFail = 0.5 -- +50% cooldown on fail
Config.Animation.Enabled = true     -- always show anim for immersion
Config.AntiCheat.maxAttemptsPerMinute = 5
```

### PvP / action servers

```lua
Config.Cooldown.ByType.atm = 30
Config.Animation.PreUIDelay = 200   -- snappier transition
Config.Difficulties.medium.timeLimitMs = 20000
```

### Performance

```lua
Config.Persistence.AutoSaveIntervalMin = 15  -- fewer DB writes
Config.Sounds.Enabled = false                -- e.g. on a 128-slot server
```

## Validating your config

After editing:

```
restart vzu_circuit_hack
```

Common error patterns:

| Error in console | Cause |
|---|---|
| `attempt to index a nil value (field 'Sounds')` | Old `shared/config.lua` shipped without `Config.Sounds`. Add the block from this doc. |
| `attempt to call a nil value (global 'vector3')` | `vector3(...)` was used outside an FXServer context. Stay inside the resource — don't `require` it from another runtime. |
| `Invalid difficulty` on `/circuithack` | Typo in difficulty key. Must match a key under `Config.Difficulties`. |
