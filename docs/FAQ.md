# Frequently Asked Questions

Common questions about VZU Circuit Hack.

## General

### Is this really free?

Yes. **MIT licensed** — free to use, modify, and distribute, including
for commercial server projects. VZU Studio's revenue comes from premium
scripts (heists, apps); Circuit Hack is the calling-card free product.

### Is the source available?

Yes. The full source ships with the resource — no obfuscation, no
escrow. Read it in `resources/[vzu]/vzu_circuit_hack/`. The NUI source
is in `nui/src/` and rebuilds via `cd nui && npm run build`.

### What's coming next?

- **VZU Heist Pack** — yacht, bank, casino vault heists
- **VZU Underground Apps** — drug dealer, stock trading, marketplace
  apps for LB Phone
- **Circuit Hack PRO** — themed variants (cyberpunk, retro, military),
  cinematic camera system, advanced callbacks

PRO will not be required to use Circuit Hack — the free version is a
complete product on its own.

## Compatibility

### Does it work with Qbox / QBCore / ESX / standalone?

Yes to all four. The minigame itself has zero framework dependencies.
The bundled examples auto-detect via `GetResourceState('qbx_core')`,
`GetResourceState('qb-core')`, `GetResourceState('es_extended')` and
fall back to chat-message stubs when none of them are running.

### Does it require ox_inventory?

No. `ox_inventory` is **recommended** for the example integrations
(item checks / give / remove). Without it, the examples skip item
logic and still pay out cash.

### Does it require oxmysql?

Only for persistence. The minigame, cooldown system, and stats all
work in-memory without a database. `Config.Persistence.Enabled` ships
as `false` by default.

### Does it work for roleplay servers?

Yes — the tablet animation + prop are designed for RP immersion.
Tune `Config.Animation.PreUIDelay` (default 600ms) up if you want a
longer "raise the device" beat before the puzzle pops.

### Does it work for action / pvp servers?

Yes. Drop `Config.Animation.PreUIDelay = 200` for a snappier transition,
shorten cooldowns in `Config.Cooldown.ByType`, and you're good.

## API

### Why are there two APIs (`Start` and `StartAdvanced`)?

`Start(difficulty, callback)` is a backwards-compat shim. **For new
integrations, always use `StartAdvanced`** — richer callbacks, context
tracking, cooldown handling, custom configs.

### What if I don't pass any callback?

`Start('medium')` works without a callback. The hack runs and the
server-side hooks (`vzu-circuit-hack:onSuccess`/`:onFail`/...) still
fire normally for any other resource that listens.

### Can a player run two hacks simultaneously?

No. The client-side `currentSessionId` is checked at the top of
`StartAdvanced`; a second call returns `false` with
`reason = 'already_active'`.

### What happens if the player disconnects mid-hack?

Server-side `playerDropped` clears the active session and persists the
final cooldown state (if persistence is enabled). No callback fires —
the session is treated as a silent cancel.

### Can I trigger the minigame purely server-side?

No. The NUI has to be opened on a specific player's client. Use
`TriggerClientEvent` to dispatch a wrapper that calls
`StartAdvanced` on the target client.

## Configuration

### How do I change the default difficulty?

```lua
Config.DefaultDifficulty = 'hard'
```

Used when `/circuithack` is invoked without args.

### How do I add a new difficulty?

```lua
Config.Difficulties.insane = {
    gridSize    = 9,
    timeLimitMs = 20000,
    minClicks   = 6,
    maxClicks   = 12,
    label       = 'INSANE',
}
```

Then call `StartAdvanced({ difficulty = 'insane', ... })` or
`/circuithack insane`. The UI picks up new tiers automatically.

### How do I disable the tablet animation?

```lua
Config.Animation.Enabled = false
```

Player no longer raises the tablet; NUI opens immediately.

### How do I disable specific sounds?

Per-event:

```lua
Config.Sounds.Volumes.tile_rotate = 0
```

Or kill the whole layer:

```lua
Config.Sounds.Enabled = false
```

### How do I retheme the colours?

The Matrix-green palette is defined as CSS custom properties in
`nui/src/index.css`:

```css
--vzu-green:        #00FF41;
--vzu-green-bright: #80FF80;
--vzu-green-dim:    #006622;
--vzu-bg:           #050A05;
--vzu-surface:      #0B1B0B;
```

Edit, then rebuild:

```bash
cd nui
npm run build
```

## Cooldowns

### Why is the cooldown blocking when I just want to test?

In dev, set `Config.Debug = true` and use the test zone:

```
/vzutest clear     # wipes spawned props + all cooldowns for you
```

In production, `Config.Cooldown.BypassForAdmins = true` (default) lets
players with the `group.admin` ACE skip cooldowns.

### How do I set a per-target cooldown (different ATM, different cooldown)?

Use a custom `context.type` that includes the target id:

```lua
exports.vzu_circuit_hack:StartAdvanced({
    context = { type = 'atm_pacific_01', targetId = 'pacific_01' },
    callbacks = { ... },
})
```

Then:

```lua
Config.Cooldown.ByType['atm_pacific_01'] = 600
```

See [INTEGRATION_EXAMPLES.md](INTEGRATION_EXAMPLES.md#pattern-1-per-target-cooldown).

### Cooldowns reset on server restart?

Yes by default (in-memory). Enable `Config.Persistence.Enabled = true`
+ `PersistCooldowns = true` to persist across restarts via `oxmysql`.

## Difficulty / balance

### How does the grid generator pick puzzles?

The generator does a Dijkstra "bottleneck attack": it generates a
solution path from IN to OUT, then walks the cheapest path and
rotates each tile by exactly the offset needed to put the click
target inside `[minClicks, maxClicks]`. If 10 retries fail to land in
range, the previous valid grid is reused.

You can sanity-check the generator locally:

```
/circuithackbench
```

This runs 300 grids per difficulty and reports `inRange/300`. A clean
build returns 300/300 across the three difficulties.

### Why do some puzzles look easier than others?

Random generation has variance. To eliminate easy seeds, raise the
floor of the click range:

```lua
Config.Difficulties.medium.minClicks = 6   -- was 4
```

The generator will reject simpler grids.

## Persistence

### Should I enable persistence?

**Yes if** you want stats / leaderboards / cooldowns across restarts,
or you're already using `oxmysql`. **No if** you don't need historical
data and want to avoid adding a database dependency.

> **Note:** the persistence module ships in `server/vzu_persistence.lua`
> but the slot in `fxmanifest.lua` is currently parked behind a TODO
> due to a CFX script-loader skip on the test bench (May 2026 build).
> All consumers gracefully degrade to in-memory mode. See the
> `fxmanifest.lua` comment for re-enabling guidance.

### Will it slow the server down?

Negligible. Auto-save runs every `AutoSaveIntervalMin` minutes
(default 5) using prepared statements. History inserts are async.

### Can I export the stats?

Yes — they're plain MySQL/MariaDB tables. Use any SQL client to query
or export `vzu_circuit_hack_stats`, `vzu_circuit_hack_cooldowns`,
`vzu_circuit_hack_history`.

## Sounds

### How do I replace a sound?

Drop your own MP3 in `sounds/` keeping the same filename
(`tile_rotate.mp3`, `path_partial.mp3`, etc.). No code change, no
NUI rebuild.

### Sounds aren't playing.

See [TROUBLESHOOTING.md → Sounds don't play](TROUBLESHOOTING.md#sounds-dont-play).
Common causes: NUI bundle not rebuilt after a NUI source change; old
NUI bundle cached; `Config.Sounds.Enabled = false`; per-event volume
set to 0.

### Why is `lock_in_loop` still playing after the puzzle ends?

Should not happen on v2.0+. The bug was fixed during the
`PlayingShell` unmount → `useSound` cleanup wiring. If reproducing,
file an issue with the F8 console log (`[VZU/SFX/...]` lines).

## Anti-cheat

### What does it actually check?

- **Session nonce** — every hack has a unique server-issued sessionId;
  the submit must match
- **Min solve time** (`Config.AntiCheat.minTimeMs`, default 2000) —
  hacks that submit faster than this are rejected as `too_fast`
- **Rate limit** (`Config.AntiCheat.maxAttemptsPerMinute`, default 10) —
  the eleventh attempt within 60s is rejected as `rate_limited`
- **Server-side validation** — submit fields are sanity-checked
  against the issued session

### Should I disable anti-cheat?

No. The minigame state lives client-side; without server validation,
"success" can be spoofed. The defaults are tuned to never reject
legitimate human play.

### What's logged when something looks suspicious?

When `Config.AntiCheat.logSuspicious = true` (default), the server
prints `[VZU/CircuitHack/SUSPICIOUS]` lines for every rejected
submit, including the player id, the session id, and the rejection
reason. Tail your server console or pipe to a log aggregator.

## Bug reports / contributing

### How do I report a bug?

See [CONTRIBUTING.md](CONTRIBUTING.md#reporting-bugs) for the
template.

### Are PRs welcome?

Yes — see [CONTRIBUTING.md](CONTRIBUTING.md). Open an issue first to
discuss the change before coding.

### Where's the Discord?

Linked in the root [README.md](../README.md). Bugs go to GitHub
Issues; chat / general help goes to Discord.
