# Installation

Step-by-step setup for VZU Circuit Hack.

## Prerequisites

### Server

- **FXServer build:** 7290 or higher
- **Game build:** any (b2944+ recommended for cleanest tablet animation streaming)
- **OS:** Windows or Linux
- **Lua:** 5.4 (`lua54 'yes'` is set in `fxmanifest.lua`)

### Required dependency

- [**ox_lib**](https://github.com/overextended/ox_lib/releases) — callbacks, notifications, NUI bridge

### Optional dependencies

| Resource | What it adds |
|---|---|
| [oxmysql](https://github.com/overextended/oxmysql/releases) | Persistence for stats, cooldowns, history |
| [ox_inventory](https://github.com/overextended/ox_inventory) | Item checks/give/remove in the bundled examples |
| [ox_target](https://github.com/overextended/ox_target) | Hold-to-interact prompts in the examples |
| Qbox / QBCore / ESX | Money + identity. None of them are required — the resource and examples auto-detect via `GetResourceState`. |

## Installation

### 1. Drop the resource in place

```bash
cd resources/[vzu]/        # create the [vzu] folder if it doesn't exist
git clone https://github.com/vizuugit/vzu_circuit_hack.git
```

The folder structure should end up looking like:

```
resources/
└── [vzu]/
    └── vzu_circuit_hack/
        ├── client/
        ├── server/
        ├── shared/
        ├── nui/
        ├── examples/
        ├── sounds/
        ├── docs/
        └── fxmanifest.lua
```

### 2. Add to `server.cfg`

```cfg
ensure ox_lib
ensure vzu_circuit_hack
```

`ox_lib` MUST be ensured before `vzu_circuit_hack`.

### 3. Restart the resource

```
restart vzu_circuit_hack
```

### 4. Verify the install

In-game:

```
/circuithack medium
```

The hacking minigame opens, the player ped raises a tablet, and SFX cues
play during interaction. Run through the **Verification checklist** below.

## Verification checklist

- [ ] UI displays in English (`CIRCUIT HACK`, `OBJECTIVE`, `STATUS`, `ACTIVE NODES`, ...)
- [ ] Player ped plays a tablet idle animation
- [ ] Tablet prop is attached to the right hand
- [ ] Click on a circuit tile rotates it and plays `tile_rotate.mp3`
- [ ] Connecting a new tile plays `path_partial.mp3`
- [ ] Closing the IN→OUT path plays `path_complete.mp3` and starts a `lock_in_loop.mp3`
- [ ] `[M]` toggles a `SOUND OFF` / `SOUND ON` toast
- [ ] Holding the path through the lock-in bar shows `ACCESS GRANTED` + plays `success.mp3`
- [ ] Letting the timer run out shows `ACCESS DENIED` + plays `fail.mp3`
- [ ] After the result screen closes, ped tasks clear and the prop is removed

If anything fails, check the FiveM client console (`F8`) for `[VZU/CircuitHack/...]` lines.

## Optional — enable persistence

To carry stats and cooldowns across server restarts:

### 1. Install `oxmysql`

```bash
cd resources/
git clone https://github.com/overextended/oxmysql.git
```

### 2. Configure DB in `server.cfg`

```cfg
set mysql_connection_string "mysql://user:password@localhost/vzu_db"
ensure oxmysql
ensure vzu_circuit_hack
```

### 3. Flip the switch in `shared/config.lua`

```lua
Config.Persistence = {
    Enabled              = true,
    PersistStats         = true,
    PersistCooldowns     = true,
    PersistHistory       = true,
    AutoSaveIntervalMin  = 5,
    HistoryRetentionDays = 30,
}
```

### 4. Restart and verify

The first start auto-creates these tables:

- `vzu_circuit_hack_stats` — per-identifier aggregates
- `vzu_circuit_hack_cooldowns` — per-identifier × context_type
- `vzu_circuit_hack_history` — audit row per attempt

> **Note (CFX build May 2026):** the persistence module ships with the
> resource but the `server/vzu_persistence.lua` slot in `fxmanifest.lua`
> is currently parked behind a TODO. The rest of the codebase falls back
> to in-memory mode gracefully. See the comment in `fxmanifest.lua` for
> details and how to re-enable in your own build.

## Optional — install the test zone

The bundled `_test_zone` resource exposes one command (`/vzutest`) that
chains every example scenario from a single entry point. Built for QA
passes and promo screenshots.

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

In-game commands:

```
/vzutest list                    list all scenarios
/vzutest atm                     ATM, medium difficulty
/vzutest lockpick                vehicle lockpick (canonical reference example)
/vzutest door                    electronic door
/vzutest pc <residential|corporate|military>
/vzutest safe <low|mid|high>
/vzutest god                     toggle invincibility
/vzutest revive                  heal + revive (qbx_medical-aware)
/vzutest clear                   wipe spawned props + reset cooldowns
```

See [`examples/TEST_ZONE.md`](../examples/TEST_ZONE.md) for the full walkthrough.

## Updating

```bash
cd resources/[vzu]/vzu_circuit_hack
git pull origin main
```

Then:

```
restart vzu_circuit_hack
```

Always check `CHANGELOG.md` for breaking changes.

## Uninstalling

```bash
# 1. Remove from server.cfg (delete or comment `ensure vzu_circuit_hack`).
# 2. Restart the server.
# 3. Optional — drop the persistence tables:
#    DROP TABLE IF EXISTS vzu_circuit_hack_stats;
#    DROP TABLE IF EXISTS vzu_circuit_hack_cooldowns;
#    DROP TABLE IF EXISTS vzu_circuit_hack_history;
# 4. Delete the folder.
rm -rf resources/[vzu]/vzu_circuit_hack
```

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| `/circuithack` not registered | Resource didn't start. Check `ensure ox_lib` is BEFORE `ensure vzu_circuit_hack`. |
| UI is blank / black | NUI bundle missing. Check `nui/dist/index.html` exists. Rebuild with `cd nui && npm run build` if you edited the NUI. |
| No sound | NUI devtools is gated in production. Set `set sv_master1 ""` in your `misc.cfg` to mark the server as private — then `nui_devtools vzu_circuit_hack` works. The F8 console also receives `[VZU/SFX/...]` mirrored logs. |
| Cooldown silent-blocks every retry | `Config.Cooldown.ByType.<ctx>` too high. Lower it, or call `exports.vzu_circuit_hack:ClearCooldowns(source)` server-side. |
| `[VZU/CircuitHack] callback error: ...` | Runtime error inside your `onSuccess` / `onFail` body. The `callIfFn` wrapper surfaces them but doesn't re-throw. |
| `onSuccess` never fires when called from another resource | (Fixed in v1.0) — older builds rejected CFX cross-resource function references in `callIfFn`. Update to latest. |

Bugs and feature requests:
[github.com/vizuugit/vzu_circuit_hack/issues](https://github.com/vizuugit/vzu_circuit_hack/issues)
