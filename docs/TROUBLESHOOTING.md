# Troubleshooting

Common issues and how to fix them. Lessons learned from the lockpick
test-zone walkthrough are baked in (see the
**[Cross-resource integration](#cross-resource-integration)** section).

## Installation

### `Couldn't find dependency: ox_lib`

```bash
cd resources/[ox]/    # or any sibling folder
git clone https://github.com/overextended/ox_lib.git
```

`server.cfg`:

```cfg
ensure ox_lib
ensure vzu_circuit_hack    # MUST come AFTER ox_lib
```

### Resource starts but `/circuithack` does nothing

Check `client_scripts` includes both files:

```lua
client_scripts {
    'client/main.lua',
    'client/devtools.lua',
}
```

Restart with `restart vzu_circuit_hack`. If the command is still
unknown, `Config.Enabled = false` will silently bail in `startAdvanced`.

### NUI doesn't open / blank screen

The NUI bundle is missing:

```bash
ls resources/[vzu]/vzu_circuit_hack/nui/dist/
# Should show: index.html, assets/index-*.js, assets/index-*.css
```

If empty, build it:

```bash
cd resources/[vzu]/vzu_circuit_hack/nui
npm install
npm run build
```

### Bundle is there but UI still blank

Check `fxmanifest.lua` has all NUI files declared:

```lua
files {
    'nui/dist/index.html',
    'nui/dist/assets/*.js',
    'nui/dist/assets/*.css',
    'nui/dist/assets/*.png',
    'nui/dist/images/*.png',
    'sounds/*.mp3',
}

ui_page 'nui/dist/index.html'
```

## Runtime

### UI is in Portuguese

```lua
Config.Locale = 'en'    -- not 'pt-BR'
```

Restart the resource. The locale strings table is sent on every NUI
open, so no rebuild is needed — just edit + restart.

### Animation doesn't play

```lua
Config.Animation.Enabled = true
```

If still missing, the anim dict failed to stream. Try a different one:

```lua
Config.Animation.Dict = 'cellphone@'
Config.Animation.Name = 'cellphone_text_in'
```

Or disable: `Config.Animation.Enabled = false` (NUI still works fully
without the anim).

### Tablet prop doesn't appear in the player's hand

```lua
Config.Animation.UseTabletProp = true
```

If still missing, the model couldn't load. The animation continues
without prop (graceful degradation). Try a different model:

```lua
Config.Animation.PropModel = 'prop_phone_ig_3'
```

### Sounds don't play

In order of likelihood:

1. **Bundle not rebuilt** — if you edited the NUI source, run
   `cd nui && npm run build` and `restart vzu_circuit_hack`. The bundle
   is what ships the audio paths to the client.
2. **`Config.Sounds.Enabled = false`** — flip back to `true`.
3. **`MasterVolume = 0`** — bump it.
4. **Per-event volume = 0** — check `Config.Sounds.Volumes.<name>`.
5. **MP3 missing** — `ls sounds/` should show 6 files.
6. **`fxmanifest.files` missing the entry** — needs `'sounds/*.mp3'`.

### How do I see what the SFX system is actually doing?

Two options:

**Option A — `nui_devtools`:** Mark your local server as private to
unlock devtools (it's gated in production mode):

```cfg
# misc.cfg
set sv_master1 ""
```

Restart the SERVER (not just the resource). Then in F8:

```
nui_devtools vzu_circuit_hack
```

A Chrome DevTools window opens. The Console tab will show
`[VZU SFX] creating Audio for ... -> ...`,
`[VZU SFX] ready: ...`,
`[VZU SFX] play <name> vol=...`, and any rejection.

**Option B — F8 mirror (no devtools needed):** every SFX log line is
mirrored to the F8 client console as `[VZU/SFX/log] [VZU SFX] ...`.
Just open F8 and look.

### Lock-in sound keeps playing after hack ends

Should not happen on v2.0+. The fix is `useSound`'s unmount cleanup +
`ResultScreen`'s defensive `stopLoop()`. If reproducing, file an issue
with the F8 log starting from the puzzle open.

## API

### `attempt to call a nil value (method 'StartAdvanced')`

The resource hasn't started. Check status:

```
status vzu_circuit_hack
```

If "stopped" or "starting", restart:

```
restart vzu_circuit_hack
```

If still failing, check the server console for syntax errors during
resource start.

### Callbacks don't fire

Add prints to localise the break:

```lua
exports.vzu_circuit_hack:StartAdvanced({
    difficulty = 'medium',
    callbacks = {
        onStart    = function(d) print('onStart',    json.encode(d)) end,
        onSuccess  = function(d) print('onSuccess',  json.encode(d)) end,
        onFail     = function(d) print('onFail',     json.encode(d)) end,
        onCancel   = function(d) print('onCancel',   json.encode(d)) end,
        onCooldown = function(d) print('onCooldown', json.encode(d)) end,
    },
})
```

| What you see | What it tells you |
|---|---|
| Nothing at all | NUI never opened. Cooldown? Disabled? Wrong difficulty? |
| `onStart` only | Hack opened but submit/cancel didn't reach Lua. NUI bundle stale or NUI submit handler errored. Check F8. |
| `onSuccess` server [SUCCESS] but no client print | Cross-resource function-ref bug — see the next section. |
| `onCooldown` only | Player is on cooldown. Run `exports.vzu_circuit_hack:ClearCooldowns(source)` server-side. |

## Cross-resource integration

Most of the gotchas listed here came out of the lockpick test-zone
walkthrough.

### `onSuccess` never fires when called from another resource

**Most common cross-resource bug.** When you call
`exports.vzu_circuit_hack:StartAdvanced(...)` from a sibling resource,
FiveM serialises the table across the boundary. Lua functions inside
the table become CFX *function references* — `type()` returns
`'table'` (with a `__call` metamethod), NOT `'function'`.

Older versions of `callIfFn` had a strict `type(fn) == 'function'`
check that silently no-op'd refs. Fixed in v2.0 — `callIfFn` now does
`pcall(fn, ...)` directly, which works for both plain functions and
refs.

**If you're forking older code**, replace `callIfFn` with:

```lua
local function callIfFn(fn, ...)
    if fn == nil then return end
    local ok, err = pcall(fn, ...)
    if not ok then print('callback error:', err) end
end
```

### `ox_target` "Hack" prompt doesn't show on a vehicle

`addLocalEntity` on a vehicle entity competes with bone-targeted
options registered by other resources (e.g. the "toggle door" entry
from `qbx_vehiclekeys`). The cleaner pattern: register a **box zone**
around the vehicle's coords instead.

```lua
local zoneId = exports.ox_target:addBoxZone({
    coords   = GetEntityCoords(vehicle),
    size     = vec3(5.5, 2.6, 2.0),    -- car-sized footprint
    rotation = GetEntityHeading(vehicle),
    options  = {
        {
            name  = 'my_unique_name',
            icon  = 'fa-solid fa-key',
            label = 'Hack',
            distance = 3.0,
            onSelect = function()
                exports.ox_target:removeZone(zoneId)
                triggerHack()
            end,
        },
    },
})
```

This is the canonical pattern in `examples/02_vehicle_lockpick.lua`
and `examples/_test_zone/client.lua`.

### Vehicle unlock doesn't actually propagate

`SetVehicleDoorsLocked(vehicle, 1)` on a vehicle you don't own in the
network-sense silently fails. Reclaim ownership first:

```lua
NetworkRequestControlOfEntity(vehicle)
local deadline = GetGameTimer() + 2000
while GetGameTimer() < deadline do
    if NetworkHasControlOfEntity(vehicle) then break end
    NetworkRequestControlOfEntity(vehicle)
    Wait(100)
end
```

Then apply unlock through every channel:

```lua
SetVehicleDoorsLocked(vehicle, 1)
SetVehicleDoorsLockedForAllPlayers(vehicle, false)
SetVehicleDoorsLockedForPlayer(vehicle, PlayerId(), false)
SetVehicleNeedsToBeHotwired(vehicle, false)
SetVehicleAlarm(vehicle, false)
```

### Engine doesn't start after lockpick (Qbox)

Lock state and KEYS are separate systems in Qbox. After
`SetVehicleDoorsLocked(vehicle, 1)` the door opens, but
`qbx_vehiclekeys` still considers the player keyless and silently
re-stops the engine.

Issue keys server-side after a lockpick success:

```lua
-- server.lua
RegisterNetEvent('myresource:giveVehicleKeys', function(plate)
    local src = source
    if GetResourceState('qbx_vehiclekeys') == 'started' then
        pcall(function() exports.qbx_vehiclekeys:GiveKeys(src, plate) end)
    elseif GetResourceState('qb-vehiclekeys') == 'started' then
        TriggerClientEvent('vehiclekeys:client:SetOwner', src, plate)
    end
end)
```

`pcall` is important — `qbx_vehiclekeys` errors on "wild" spawned
vehicles that don't have a statebag set up. The `qb-vehiclekeys`
fallback works for that case.

### My event handler doesn't fire

| Possible cause | Fix |
|---|---|
| Wrong event name (case-sensitive) | `vzu-circuit-hack:onSuccess`, NOT `OnSuccess` or `onsuccess` |
| Handler registered too late | Register at top-level / resource start, not inside another callback |
| Wrong arg signature | Server events fire as `function(source, data)` — first arg is the player source |

Diagnostic:

```lua
AddEventHandler('vzu-circuit-hack:onStart', function(source, data)
    print('Got onStart for player', source, json.encode(data))
end)
```

## Performance

### Server resmon shows >1ms

Many concurrent hacks + persistence enabled. Mitigations:

- Bump `Config.Persistence.AutoSaveIntervalMin` from 5 → 15 (fewer
  DB writes)
- Set `Config.Persistence.PersistHistory = false` (skip per-attempt
  inserts, keep only aggregates)
- Set `Config.Persistence.HistoryRetentionDays = 7` (more aggressive
  cleanup at boot)

### Client resmon shows >0.5ms during hack

NUI rendering is the main cost. Acceptable up to ~1ms. If higher:

- Reduce `Config.Difficulties.<level>.gridSize` (smaller grid = less DOM)
- Disable the energy-flow animation in `nui/src/index.css` by removing
  the `.tile-connected-flow` keyframes, then `npm run build`

### NUI takes >1s to open

Not normal. Likely:

- `Config.Animation.PreUIDelay` is high (default 600ms — lower if
  needed)
- The dev `npm run dev` server is in use rather than `npm run build`
  output

## Database (persistence)

### Tables not created automatically

Pre-conditions:

- `oxmysql` is started **before** `vzu_circuit_hack`
- DB connection is healthy (`oxmysql` resource state is `started`,
  no errors in console at boot)
- The DB user has `CREATE TABLE` privilege

Manual fallback — DDL is in `server/vzu_persistence.lua`. Copy the
`CREATE TABLE` statements and run them in your SQL client.

### Stats not saving

- Verify `Config.Persistence.Enabled = true`
- Verify `Config.Persistence.PersistStats = true`
- Verify `oxmysql` is started

### Database growing too fast

`Config.Persistence.HistoryRetentionDays = N` — drop history rows
older than N days at boot. Default 30. Set to 7 for aggressive
cleanup, or `0` to retain forever.

Manual cleanup:

```sql
DELETE FROM vzu_circuit_hack_history
WHERE created_at < DATE_SUB(NOW(), INTERVAL 7 DAY);
```

## Examples folder

### Example doesn't deliver rewards

Each example expects a framework (Qbox/QBCore/ESX) for money. Without
one, the example falls back to chat messages — items go through
`ox_inventory` if it's started. Header comments at the top of each
file list the exact expectations.

### How do I make my own example?

Copy any of the 5 in `examples/`, edit the `CONFIG` block at the top,
adjust the reward logic in the SERVER block. The structure is
intentional:

- `CONFIG` block — all tunables in one place
- CLIENT block (guarded by `if not IsDuplicityVersion()`) — interaction
  trigger, ox_target wiring, `StartAdvanced` call
- SERVER block (guarded by `if IsDuplicityVersion()`) — validation,
  reward, persistence

See [INTEGRATION_EXAMPLES.md](INTEGRATION_EXAMPLES.md) for higher-level
patterns.

## Reporting bugs

If none of the above resolves your issue, see
[CONTRIBUTING.md → Reporting bugs](CONTRIBUTING.md#reporting-bugs)
for the full bug-report template.

The minimum we need:

- FXServer build, game build, framework
- `shared/config.lua` (sanitised)
- F8 console output starting from `restart vzu_circuit_hack`
- Reproduction steps
