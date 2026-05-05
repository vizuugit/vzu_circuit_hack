--[[
    VZU Circuit Hack - Configuration
    All options below are tunable. Defaults are tuned for a fair, fast skill check.
    Each entry documents Purpose, Type, Range, Default.
]]

Config = {}

-----------------------------------------------------------------------
-- General
-----------------------------------------------------------------------

-- Purpose: Master switch. When false, the resource refuses to start minigames.
-- Type:    boolean
-- Range:   true | false
-- Default: true
Config.Enabled = true

-- Purpose: Verbose logging on client + server console.
-- Type:    boolean
-- Range:   true | false
-- Default: false
Config.Debug = false

-- Purpose: Active locale key. Must match a file under shared/locales/.
--          English is the official product language; pt-BR is provided as
--          an alternative locale (full string parity is enforced).
-- Type:    string
-- Range:   'en' | 'pt-BR'
-- Default: 'en'
Config.Locale = 'en'

-----------------------------------------------------------------------
-- Difficulties
-- Each difficulty controls grid size, time limit and how many tiles
-- start already in the correct rotation.
-- gridSize: number of hexagons across the widest row
-- timeLimitMs: countdown duration in milliseconds
-- preRotatedPercent: % of tiles that begin solved (lower = harder)
-----------------------------------------------------------------------

-- Purpose: Tunable difficulty presets exposed to client + UI.
--
-- Each preset declares the puzzle dimensions plus the *click range* the
-- generator must hit. "Clicks" here means the sum across all non-anchor
-- tiles of the minimum rotation distance back to the solved state — i.e.
-- the fewest scrolls a perfect player needs. The generator distributes
-- exactly that many unit-rotations across tiles, so the felt difficulty
-- maps 1:1 to these numbers.
--
-- Tuning notes:
--   easy   — short solves, comfortable timer, suited to pickup play
--   medium — sweet spot for most heists / hacks
--   hard   — pressure mode, dense board, tight timer
--
-- Type: table<string, { gridSize, timeLimitMs, minClicks, maxClicks, label }>
-- Click ranges below were calibrated against the v2.0-r7 generator (Dijkstra
-- bottleneck attack on a 4-edge zigzag walk). The numbers describe TRUE
-- minimum clicks an optimal player needs — earlier rounds advertised
-- 5–10 / 15–25 / 25–40 but the puzzle could be solved in 1–3 clicks because
-- the metric was summing rotation distance over all tiles instead of along
-- the cheapest path. Adjust here if the generator is upgraded to produce
-- longer cheapest paths (e.g. via a snake walk + filler hardening).
Config.Difficulties = {
    easy = {
        gridSize    = 4,
        timeLimitMs = 45000,
        minClicks   = 2,
        maxClicks   = 5,
        label       = 'EASY',
    },
    medium = {
        gridSize    = 6,
        timeLimitMs = 30000,
        minClicks   = 4,
        maxClicks   = 8,
        label       = 'MEDIUM',
    },
    hard = {
        gridSize    = 8,
        timeLimitMs = 25000,
        minClicks   = 5,
        maxClicks   = 10,
        label       = 'HARD',
    },
}

-- Purpose: Default difficulty when /circuithack is invoked without args.
-- Type:    string
-- Range:   any key in Config.Difficulties
-- Default: 'medium'
Config.DefaultDifficulty = 'medium'

-----------------------------------------------------------------------
-- Gameplay
-----------------------------------------------------------------------

-- Purpose: Time the path must remain valid before a successful submit.
-- Type:    number (ms)
-- Range:   500 - 5000
-- Default: 1500
Config.LockInDuration = 1500

-- Purpose: Allow the player to cancel via ESC.
-- Type:    boolean
-- Default: true
Config.AllowEscape = true

-- Purpose: Treat an ESC cancel as a failure (fires onFail).
-- Type:    boolean
-- Default: false
Config.EscapeCountsAsFail = false

-- Purpose: Right-click rotates counter-clockwise (-60 deg).
-- Type:    boolean
-- Default: true
Config.AllowRightClickReverse = true

-----------------------------------------------------------------------
-- Visual
-----------------------------------------------------------------------

-- Purpose: Color palette consumed by the React UI through the open payload.
-- Type:    table<string, string (hex)>
Config.Colors = {
    primary    = '#00D9FF',
    accent     = '#FF00FF',
    success    = '#00FF88',
    fail       = '#FF0055',
    background = '#0A0A0F',
    surface    = '#13131A',
}

-- Purpose: Strength of neon glow on hex tiles (0 = none, 1 = max).
-- Type:    number
-- Range:   0.0 - 1.0
-- Default: 0.8
Config.GlowIntensity = 0.8

-- Purpose: Spawn animated electricity particles when a path is detected.
-- Type:    boolean
-- Default: true
Config.ParticlesEnabled = true

-- Purpose: Camera-style screen shake on failure.
-- Type:    boolean
-- Default: true
Config.ScreenShakeOnFail = true

-- Purpose: Visual style of the hexagon corners.
-- Type:    string
-- Range:   'rounded' | 'sharp'
-- Default: 'rounded'
Config.HexagonStyle = 'rounded'

-- Purpose: Show the VZU logo in the corner during play and on result.
-- Type:    boolean
-- Default: true
Config.ShowBranding = true

-----------------------------------------------------------------------
-- Audio
-----------------------------------------------------------------------

-- Purpose: Master toggle for all UI sounds.
-- Type:    boolean
-- Default: true
Config.SoundsEnabled = true

-- Purpose: Master volume multiplier sent to the NUI.
-- Type:    number
-- Range:   0.0 - 1.0
-- Default: 0.7
Config.MasterVolume = 0.7

-----------------------------------------------------------------------
-- SFX (per-event volume mix)
-- Volumes below are PER EVENT and multiplied by Config.Sounds.MasterVolume
-- before reaching the audio element. Tweak `tile_rotate` first if the
-- clicks feel too loud — it's the most frequent sound.
-----------------------------------------------------------------------

Config.Sounds = {
    -- Purpose: Master switch for the NUI SFX layer. When false, the audio
    --          system silently no-ops on every play call.
    -- Type:    boolean
    -- Default: true
    Enabled = true,

    -- Purpose: Final multiplier applied on top of every per-event volume.
    --          Lets a server-owner ride one knob to tone everything down.
    -- Type:    number (0.0 - 1.0)
    -- Default: 0.6
    MasterVolume = 0.6,

    -- Purpose: Per-event volume map. Missing keys default to 0.5.
    -- Type:    table<string, number (0.0 - 1.0)>
    Volumes = {
        tile_rotate   = 0.5,   -- most frequent, kept low
        path_partial  = 1.0,   -- bumped: source mp3 mixes lower than the others
        path_complete = 0.8,   -- big-moment cue
        lock_in_loop  = 0.4,   -- ambient, sits under VO/SFX
        success       = 0.9,   -- climax positive
        fail          = 0.7,   -- moderate punishment
    },

    -- Purpose: Allow the player to toggle mute via [M] while the NUI is
    --          open. Disable if you want the SFX to be unconditional.
    -- Type:    boolean
    -- Default: true
    AllowMute = true,
}

-----------------------------------------------------------------------
-- Animation
-- The player executes a "tablet hacking" animation while the NUI is open.
-- A small UI delay after the animation starts gives the player a beat to
-- read the action before the puzzle pops up — feels less abrupt and is
-- crucial for RP immersion.
-----------------------------------------------------------------------

Config.Animation = {
    -- Purpose: Master switch. When false, the NUI opens with no animation.
    -- Type:    boolean
    -- Default: true
    Enabled = true,

    -- Purpose: Animation dictionary. Default uses the in-bus tablet idle —
    --          plays cleanly upper-body-only and works on every ped.
    -- Type:    string (anim dict)
    Dict = 'amb@code_human_in_bus_passenger_idles@female@tablet@base',

    -- Purpose: Animation clip name within the dict.
    -- Type:    string
    Name = 'base',

    -- Purpose: TaskPlayAnim flag. 49 = looped + upper-body-only + allow
    --          player control of legs. See FiveM anim flag docs.
    -- Type:    integer
    Flag = 49,

    -- Purpose: Delay between starting the animation and opening the NUI,
    --          in milliseconds. Lets the anim "settle" before the puzzle
    --          appears so the moment doesn't feel jarring. 0 disables.
    -- Type:    number (ms)
    -- Range:   0 - 2000
    -- Default: 600
    PreUIDelay = 600,

    -- Purpose: Attach a tablet prop to the player's right hand while the
    --          animation plays. Disabling this still plays the anim,
    --          you just won't see the device in the player's hand.
    -- Type:    boolean
    -- Default: true
    UseTabletProp = true,

    -- Purpose: Tablet prop model. Default is the standard GTA tablet.
    -- Type:    string (object model)
    PropModel = 'prop_cs_tablet',

    -- Purpose: Offset relative to the right-hand bone (60309) when the
    --          prop is attached. Tweak if the tablet clips through the
    --          hand or floats away.
    -- Type:    vector3
    PropOffset = vector3(0.03, 0.002, -0.0),

    -- Purpose: Rotation relative to the right-hand bone when the prop is
    --          attached. Default points the screen at the player's face.
    -- Type:    vector3 (degrees)
    PropRotation = vector3(10.0, 160.0, 0.0),
}

-----------------------------------------------------------------------
-- Anti-Cheat
-----------------------------------------------------------------------

-- Purpose: Configurable validation thresholds enforced server-side.
-- Type:    table
Config.AntiCheat = {
    -- Purpose: Reject submits faster than this (impossible for a human).
    -- Type:    number (ms)
    -- Default: 2000
    minTimeMs = 2000,

    -- Purpose: Hard cap on attempts per source per minute.
    -- Type:    number
    -- Default: 10
    maxAttemptsPerMinute = 10,

    -- Purpose: Print [VZU/CircuitHack] warnings for suspicious submits.
    -- Type:    boolean
    -- Default: true
    logSuspicious = true,
}

-----------------------------------------------------------------------
-- Events
-- These are dispatched on the client. Server-owners can listen to wire
-- the minigame into their own heists, hacks or robbery flows.
-----------------------------------------------------------------------

-- Purpose: Server-owned event names. Override only if a collision exists.
-- Type:    table<string, string>
Config.Events = {
    onStart   = 'vzu-circuit-hack:onStart',
    onResult  = 'vzu-circuit-hack:onResult',
    onSuccess = 'vzu-circuit-hack:onSuccess',
    onFail    = 'vzu-circuit-hack:onFail',
}

-----------------------------------------------------------------------
-- Cooldown
-- Per-context cooldown enforced server-side. The client asks the server
-- before opening the NUI; if the player's cooldown for this context type
-- is still ticking, the open is refused and `options.callbacks.onCooldown`
-- fires with the remaining ms.
-----------------------------------------------------------------------

Config.Cooldown = {
    -- Purpose: Master switch.
    -- Type:    boolean
    -- Default: true
    Enabled = true,

    -- Purpose: Cooldown when `context.type` is missing or unknown.
    -- Type:    number (seconds)
    -- Default: 30
    DefaultSeconds = 30,

    -- Purpose: Per-`context.type` cooldown overrides. Server-owners pass
    --          context.type when calling StartAdvanced — e.g.
    --          `{ type = 'atm' }` — and the matching key here decides
    --          how long the player has to wait before retrying that
    --          specific scenario. Other context types fall back to
    --          `Config.Cooldown.DefaultSeconds`.
    -- Type:    table<string, number (seconds)>
    ByType = {
        atm      = 60,
        vehicle  = 15,
        door     = 45,
        computer = 90,
        safe     = 120,
        default  = 30,
    },

    -- Purpose: Multiply the cooldown by (1 - this) when the player's
    --          most recent attempt for this context succeeded. Lets you
    --          reward repeat success. 0 disables.
    -- Type:    number (0..1)
    -- Default: 0
    ReductionOnSuccess = 0,

    -- Purpose: Multiply the cooldown by (1 + this) when the player's
    --          most recent attempt failed. Lets you penalise spam-fail.
    --          0 disables.
    -- Type:    number (0..1)
    -- Default: 0
    PenaltyOnFail = 0,

    -- Purpose: Skip cooldowns entirely for ace-flagged admins.
    -- Type:    boolean
    -- Default: true
    BypassForAdmins = true,
}

-----------------------------------------------------------------------
-- Persistence (optional)
-- When `Enabled`, stats, cooldowns and a per-attempt history table are
-- persisted to MySQL via oxmysql. The server keeps running in-memory
-- if oxmysql isn't started — this entire section is opt-in.
-- Tables created automatically on first start:
--   vzu_circuit_hack_stats     (one row per identifier)
--   vzu_circuit_hack_cooldowns (one row per identifier × context_type)
--   vzu_circuit_hack_history   (audit trail, one row per attempt)
-- Identifier resolved as `license:...` from GetPlayerIdentifierByType.
-----------------------------------------------------------------------

Config.Persistence = {
    -- Purpose: Master switch. When false (default), the resource is
    --          fully in-memory. Stats / cooldowns reset on restart.
    -- Type:    boolean
    -- Default: false
    Enabled = true,

    -- Purpose: Persist player aggregate stats (totals + last attempt).
    -- Type:    boolean
    -- Default: true
    PersistStats = true,

    -- Purpose: Persist active cooldowns so they survive restart. Without
    --          this, kicking a player removes their cooldown.
    -- Type:    boolean
    -- Default: true
    PersistCooldowns = true,

    -- Purpose: Append every hack attempt to the history table for audit
    --          and leaderboard queries. Off by default to keep the DB
    --          row count predictable.
    -- Type:    boolean
    -- Default: true
    PersistHistory = true,

    -- Purpose: Auto-save active players' stats every N minutes. 0 means
    --          "only save on player drop / resource stop". Useful when
    --          a server crashes — the higher the cadence, the less
    --          progress lost, at the cost of more DB writes.
    -- Type:    number (minutes)
    -- Default: 5
    AutoSaveIntervalMin = 5,

    -- Purpose: Trim `vzu_circuit_hack_history` rows older than this.
    --          0 keeps everything forever. Cleanup runs once at boot.
    -- Type:    number (days)
    -- Default: 30
    HistoryRetentionDays = 30,
}
