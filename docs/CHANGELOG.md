# Changelog

All notable changes to VZU Circuit Hack are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] — 2026 (Initial Public Release)

First public release. Established Pipe Dream visual paradigm and the
premium API. The minigame is no longer the original hexagonal-circuit
prototype — see the v1.x section below for the design history.

### Added — gameplay

- **Pipe Dream visual paradigm** — square 4-edge grid, thick green pipes
  with circular endpoints fused tile-to-tile, three-tier connection
  hierarchy (`idle` / `partial` / `connected`)
- **Three difficulty tiers** (in `Config.Difficulties`):
  - `easy`   — 4×4 grid, 45s, click target 2-5
  - `medium` — 6×6 grid, 30s, click target 4-8
  - `hard`   — 8×8 grid, 25s, click target 5-10
- **Lock-in window** (`Config.LockInDuration`, default 1500ms) — path
  must remain valid before the success branch fires
- **Custom difficulty** support via `StartAdvanced({ difficulty='custom', customConfig=... })`

### Added — API

- **`exports.vzu_circuit_hack:Start(difficulty, callback)`** — v1
  backwards-compatible simple API
- **`exports.vzu_circuit_hack:StartAdvanced(options)`** — v2 with five
  callbacks (`onStart` / `onSuccess` / `onFail` / `onCancel` / `onCooldown`),
  `context` table, and per-call `customConfig`
- **`IsActive()`** + **`GetCurrentSession()`** client globals
- **Server exports:** `GetPlayerStats`, `GetActiveSession`,
  `ClearPlayerStats`, `GetTopPlayers`, plus cooldown helpers
  (`GetCooldownRemaining`, `CanStartHack`, `SetCooldown`,
  `ClearCooldowns`, `ClearCooldownType`)
- **Public server events:** `vzu-circuit-hack:onStart`, `:onSuccess`,
  `:onFail`, `:onCancel` for cross-resource integration

### Added — systems

- **Cooldown system** (`Config.Cooldown`) — per-context cooldowns
  (`atm: 60s`, `vehicle: 15s`, `door: 45s`, `computer: 90s`, `safe: 120s`)
  with `ReductionOnSuccess` / `PenaltyOnFail` modifiers and admin bypass
- **Anti-cheat** (`Config.AntiCheat`) — `minTimeMs`, `maxAttemptsPerMinute`,
  `logSuspicious`. Server-side validation, session nonce, suspicious
  submission logging
- **Tablet animation** (`Config.Animation`) — player ped raises a tablet
  (`amb@code_human_in_bus_passenger_idles@female@tablet@base/base`,
  `prop_cs_tablet` attached to right-hand bone 60309) before the NUI
  opens. Configurable `PreUIDelay` lets the anim settle.
- **6 SFX** (`Config.Sounds`) — `tile_rotate`, `path_partial`,
  `path_complete`, `lock_in_loop`, `success`, `fail`. Master volume +
  per-event volume + `[M]` toggle mute
- **Locale system** — English default, PT-BR included. Full string
  table sent to NUI on open; locale changes are atomic.
- **Optional persistence layer** — `oxmysql`-backed stats, cooldowns,
  history (`vzu_circuit_hack_stats`, `vzu_circuit_hack_cooldowns`,
  `vzu_circuit_hack_history`)

### Added — examples

- **`examples/01_atm_robbery.lua`** — ATM hack with cooldown, marked
  bills payout, optional Discord webhook, optional police alert
- **`examples/02_vehicle_lockpick.lua`** — Vehicle lockpick with
  difficulty modulated by vehicle class. **Canonical reference
  integration** — see [API.md](API.md#canonical-reference-vehicle-lockpick)
- **`examples/03_door_breach.lua`** — Electronic doors with optional
  keycard skip path
- **`examples/04_computer_hack.lua`** — 3-tier PC hacking
  (residential/corporate/military)
- **`examples/05_safe_crack.lua`** — Safes with low/mid/high tier loot pools
- **`examples/_test_zone/`** — drop-in test rig exposing `/vzutest <scenario>`
  for QA passes and promo capture, including `/vzutest god` and
  `/vzutest revive` (qbx_medical-aware)

### Added — documentation

- `README.md` (root + `docs/README.md`)
- `docs/INSTALL.md`, `docs/CONFIGURATION.md`, `docs/API.md`,
  `docs/EVENTS.md` (Batch 1)
- `docs/FAQ.md`, `docs/TROUBLESHOOTING.md`, `docs/MIGRATION.md`,
  `docs/INTEGRATION_EXAMPLES.md`, `docs/CONTRIBUTING.md` (Batch 2)
- `examples/README.md`, `examples/TEST_ZONE.md`

### Fixed — critical pre-release fixes

- **Cross-resource function references** (`callIfFn`) — when the API was
  called from another resource via `exports`, callbacks were silently
  no-op'd because their `type()` was `'table'` (CFX function ref) not
  `'function'`. The strict type check rejected them. Now `pcall` is
  attempted on any non-nil value, so plain functions and refs both
  work. **This bug affected every external integration**, including all
  five bundled examples — none of them would have fired their
  `onSuccess` from another resource. Discovered via the lockpick
  test-zone walkthrough.
- **Tile rotation off-centre** — switched to `transformBox: view-box`
  with an invisible 100×100 anchor rect; rotation now pivots on the
  tile centre in CEF
- **Grid pre-solved bug** — generator's parity-aware neighbour walk now
  produces only valid 4-edge transitions; smoke test 0/300 pre-solved
- **Sum-of-rotations metric overcounted clicks** — replaced with
  Dijkstra cheapest-path attack, click ranges now represent true
  minimum rotations (fixing the original "advertised 25 clicks but
  solvable in 3" hard-mode regression)
- **Generator endpoint inset** — paths now reach 0 / 100 grid coords
  (no gap at IN/OUT)
- **Animation prop dangling on resource stop** — `onResourceStop` now
  clears tasks AND deletes any orphan tablet prop
- **NUI lock-in loop leaking past result screen** — `useSound` cleanup
  triggers on `PlayingShell` unmount; `ResultScreen` also calls
  defensive `stopLoop()` on mount

### Internal architecture

- React 18 + TypeScript (strict) + Tailwind 3 + Framer Motion + Vite NUI
- Lua 5.4 client / server
- ox_lib for callbacks, notifications, NUI focus
- Multi-difficulty grid generator with bottleneck-attack retry walk
- Pathfinder unit-tested via `/circuithackbench` smoke command (300
  grids per difficulty, validates no presolved + click ranges)

## [v1.x] — Pre-release iterations

Internal development rounds, not publicly released. Listed for context
on terminology that may appear in older code or screenshots.

### Round 1-3 — Foundation
Hexagonal grid prototype, basic minigame loop, ox_lib integration.
Original visual paradigm: cyan source / magenta sink / hex tiles.

### Round 4 — Balancing
Click count balancing for easy/medium/hard, smoke testing across 100
grids per difficulty.

### Round 5-6 — UX polish
IN/OUT direction labels, subtle anchor visuals, scan-line CRT effect.

### Round 7 — Tablet container
4-panel terminal hacker layout (LeftPanel + Grid + RightPanel +
BottomBar). Adopted tablet bezel as the NUI frame.

### Round 8 — Pathfinder fix
Edge-to-edge SVG paths, `getEdges(type, rotation)` rotation correctness,
unit-test coverage via the bench command.

### Round 9 — Pipe Dream redesign
**Switched paradigm.** Adopted the 1989 Pipe Dream gameplay with thick
green pipes and circular endpoints fused tile-to-tile. The hexagonal /
cyan-magenta theme was retired in this round.

### Round 10 — Centre rotation fix
`transformBox: view-box` + invisible anchor rect resolved the
off-centre rotation bug in CEF.

### Round 11 — Final polish
Directional IN/OUT pipes, full-width progress bar, energy flow effects
on the connected path.

### Round 12 — Premium API backend
`StartAdvanced` with five callbacks, server hooks, cooldown system,
dev tools (`/circuithackbench`, `/circuithacktest`, `/circuithackdebug`,
`/circuithackstats`, `/circuithacktop`), telemetry.

### Round 13.1 — Examples + i18n + Animation
Five example resources, locale default flipped to EN, NUI i18n via
locale-prop pattern, tablet animation + prop attachment.

### Round 14 — Documentation Batch 1
README, INSTALL, API, CONFIGURATION, EVENTS in English.

### Round 14.2 — Documentation Batch 2
FAQ refresh, TROUBLESHOOTING, MIGRATION, INTEGRATION_EXAMPLES,
CONTRIBUTING, CHANGELOG refresh.

### Round 15 — SFX integration
6 sounds, master volume, mute, autoplay defenses, F8-mirrored
diagnostics for sound debugging without `nui_devtools`.

---

[2.0.0]: https://github.com/vizuugit/vzu_circuit_hack/releases/tag/v2.0.0
