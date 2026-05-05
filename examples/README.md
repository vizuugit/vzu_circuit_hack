# VZU Circuit Hack — Examples

Production-ready integration examples for the most common Circuit Hack
scenarios. Every file is **copy-paste ready** — pick one, split it into
`client.lua` + `server.lua`, drop a tiny `fxmanifest.lua` next to them,
and you have a working resource.

## How to Use

Each `.lua` file in this folder is a single document with two halves
clearly separated by `===== CLIENT =====` and `===== SERVER =====`
banners. To turn it into a working resource:

1. Create a new resource folder, e.g. `[vzu]/my_atm_robbery/`.
2. Copy the **CLIENT** block (everything inside `if IsDuplicityVersion() == false then ... end`) into `client.lua`.
3. Copy the **SERVER** block (everything inside `if IsDuplicityVersion() then ... end`) into `server.lua`.
4. Add a `fxmanifest.lua`:

   ```lua
   fx_version 'cerulean'
   game 'gta5'
   lua54 'yes'                   -- required for backtick hash literals
   shared_scripts { '@ox_lib/init.lua' }
   client_scripts { 'client.lua' }
   server_scripts { 'server.lua' }
   dependencies   { 'vzu_circuit_hack', 'ox_lib' }
   ```

5. Tune the `CONFIG` block at the top of each split file.
6. `ensure my_atm_robbery` in `server.cfg`.

> Tip: the file as-shipped also runs as-is if you keep both halves in a
> single `client.lua` — the `IsDuplicityVersion()` guards make sure each
> half only executes on the right side. Splitting is cleaner for diffing
> and review, not strictly required.

## Examples

| # | File | Scenario | Default Difficulty |
|---|------|----------|---------------------|
| 01 | `01_atm_robbery.lua`     | Hack ATMs, cash + marked-bills payout, optional Discord webhook log | medium |
| 02 | `02_vehicle_lockpick.lua`| Lockpick locked vehicles, difficulty modulated by vehicle class      | varies |
| 03 | `03_door_breach.lua`     | Electronic doors with optional keycard skip path                     | medium / hard |
| 04 | `04_computer_hack.lua`   | PC hacking with three tiers (residential / corporate / military)     | varies |
| 05 | `05_safe_crack.lua`      | Safes with a tiered loot table (low / mid / high)                    | medium / hard |

## Compatibility

All five examples auto-detect the framework via `GetResourceState`:

- **Qbox** (`qbx_core`)
- **QBCore** (`qb-core`)
- **ESX** (`es_extended`)
- **Standalone** — falls back to chat messages and console logs

## Optional Dependencies

| Dep | What it adds | Behaviour without it |
|-----|--------------|----------------------|
| `ox_inventory` | Item checks (e.g. `lockpick`, `hacking_device`) and item rewards | Item logic skipped, cash payouts still work |
| `ox_target` | Hold-to-interact targeting on props and zones | Falls back to a `RegisterCommand` (e.g. `/atmhack`, `/lockpick`, `/cracksafe <id>`) |

## Common Patterns

Every example uses the same shape:

```lua
exports.vzu_circuit_hack:StartAdvanced({
    difficulty = 'medium',
    context    = {
        type     = 'atm',                 -- maps to Config.Cooldown.ByType
        metadata = { ... },
    },
    callbacks = {
        onStart    = function(d) ... end,
        onSuccess  = function(d) ... end,
        onFail     = function(d) ... end,
        onCancel   = function(d) ... end,
        onCooldown = function(d) ... end, -- d.remainingMs available
    },
})
```

The `context.type` key drives which cooldown bucket the attempt is
charged against. Set up the per-context cooldowns in
`vzu_circuit_hack/shared/config.lua → Config.Cooldown.ByType`.

## Testing

See [`TEST_ZONE.md`](./TEST_ZONE.md) for a step-by-step test plan that
walks through firing each example in a controlled spot, ideal for promo
captures.
