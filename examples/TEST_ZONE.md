# VZU Circuit Hack — Test Zone

A drop-in test resource that fires every example scenario from a single
command. Built for QA passes and promo captures.

## Install

```bash
# from your server resources root
cp -r [vzu]/vzu_circuit_hack/examples/_test_zone [vzu]/vzu_circuit_hack_test_zone
```

Then in `server.cfg`:

```cfg
ensure ox_lib
ensure vzu_circuit_hack
ensure vzu_circuit_hack_test_zone
```

> The test zone resource depends only on `ox_lib` and `vzu_circuit_hack`.
> No framework is required — payouts are stub chat messages so you can
> capture clean shots without your econ side-effects firing.

## Commands

| Command | What it does |
|---------|--------------|
| `/vzutest list` | Print every scenario + the spot it teleports to |
| `/vzutest atm` | TP to a Pacific Bank ATM, fire the medium hack |
| `/vzutest lockpick` | TP downtown, spawn a `sultanrs`, fire the medium hack (sports class) |
| `/vzutest door` | TP to the Mission Row alley door, fire medium |
| `/vzutest pc <tier>` | TP to a hangar, spawn a laptop, fire `easy` / `medium` / `hard` (tier = residential / corporate / military) |
| `/vzutest safe <tier>` | TP to the jewelry store safe, fire `medium` / `hard` (tier = low / mid / high) |
| `/vzutest cycle` | Run all 5 scenarios back-to-back with a 35s gap |
| `/vzutest clear` | Delete spawned props + reset all your cooldowns |

Server-side admin convenience (Ace `group.admin` required):

```
vzutest:clearall      # wipe cooldowns for every online player
```

## Promo Capture Workflow

Recommended path for a clean five-shot promo set:

1. **F8** → `connect localhost` → join your local server.
2. Toggle freecam OFF, ensure the HUD overlay you want is visible.
3. `/vzutest clear` to start fresh.
4. For each scenario:
   - Run `/vzutest <scenario>` — you'll TP, see the tablet anim play,
     then the puzzle opens after the `Config.Animation.PreUIDelay`.
   - The tablet animation gives you a beat to capture the player's
     hands raising the device — perfect for a "process" shot.
   - Capture the hack panel mid-puzzle.
   - Capture the result screen.
5. `/vzutest clear` between scenarios so cooldowns don't block.

### Suggested Shot List

| Scenario | Capture moments |
|----------|-----------------|
| ATM | (a) approach + tablet raise (b) puzzle hero shot at ~50% solved (c) ACCESS GRANTED screen |
| Lockpick | (a) car spawned + tablet raise (b) puzzle (c) door pops open animation |
| Door | (a) outdoor door + tablet raise (b) puzzle (c) door swings open |
| PC (corporate) | (a) laptop on the desk + tablet raise (b) puzzle hero shot — nice color contrast |
| Safe (mid) | (a) jewel shop interior + tablet raise (b) puzzle (c) loot chat line in the corner |

## Validation Checklist

Run this once to make sure everything is wired correctly. The chat
feedback line `[VZU Test] <scenario> — success/fail` will print after
every successful run.

- [ ] `/vzutest atm` opens the puzzle, success fires `[VZU Test] atm — success`
- [ ] `/vzutest lockpick` spawns a sports car, puzzle opens, on success the door pops
- [ ] `/vzutest door` opens, on success the door rotates 30° for 8 seconds
- [ ] `/vzutest pc residential` opens with `easy` (4×4 grid)
- [ ] `/vzutest pc corporate` opens with `medium` (6×6 grid)
- [ ] `/vzutest pc military` opens with `hard` (8×8 grid)
- [ ] `/vzutest safe low` opens with `medium`, `safe mid` and `safe high` open with `hard`
- [ ] Tablet anim plays during every scenario (visible to other players too)
- [ ] After a fail, the cooldown notice appears and a re-trigger is blocked
- [ ] `/vzutest clear` resets cooldowns and removes the spawned car / laptop

## Tuning the Spots

The five teleport anchors live at the top of `client.lua`:

```lua
local SPOTS = {
    atm      = { coord = vector3(149.5, -1041.6, 29.37), heading = 340.0, ... },
    lockpick = { coord = vector3(-46.0, -787.4, 44.22),  heading = 165.0, ... },
    door     = { coord = vector3(2547.6, -382.4, 92.99), heading = 90.0,  ... },
    pc       = { coord = vector3(-913.95, -2342.7, 8.44), heading = 240.0, ... },
    safe     = { coord = vector3(-630.4, -237.1, 38.0),  heading = 0.0,   ... },
}
```

Swap the coords to your own MLO if you have prettier set-dressing. The
spawn-time props (vehicle for lockpick, laptop for PC) self-destruct on
`/vzutest clear` and on resource stop.

## Troubleshooting

| Symptom | Cause / Fix |
|---------|-------------|
| `/vzutest` not registering | Resource didn't start. Check `ensure vzu_circuit_hack_test_zone` is below `vzu_circuit_hack` in your cfg. |
| Cooldown blocks every retry | Run `/vzutest clear`. If still blocked, run `vzutest:clearall` from the server console. |
| Tablet anim never plays | `Config.Animation.Enabled = false` in `vzu_circuit_hack/shared/config.lua`. |
| Door doesn't open | `door.doorHash` in `03_door_breach.lua` doesn't match the prop at the test coord. Ground-level coords vary by MLO — adjust the SPOTS table. |
| Laptop ends up underground | Test coords are vanilla; if your map has elevation overrides, use `/coords` to grab fresh ones and update `SPOTS.pc.coord`. |
