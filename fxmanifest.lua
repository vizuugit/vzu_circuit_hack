fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name        'vzu_circuit_hack'
author      'VZU Studio (vizuu3d@gmail.com)'
description 'Premium Pipe-Dream-style hacking minigame for FiveM'
version     '2.0.0'
repository  'https://github.com/vizuugit/vzu_circuit_hack'
url         'https://vzu.tebex.io'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/config.lua',
    'shared/locales/*.lua',
}

client_scripts {
    'client/main.lua',
    'client/events.lua',
    'client/devtools.lua',     -- /circuithackbench, /circuithackdebug, /circuithacktest
}

server_scripts {
    'server/anti_cheat.lua',
    -- TODO(persistence): the file `server/vzu_persistence.lua` ships with
    -- the resource but is INTENTIONALLY NOT loaded here. On the test bench
    -- (tx_admin Qbox build, May 2026) this slot was being silently skipped
    -- by the script loader regardless of file name / file content / load
    -- order — every other entry in this list loads fine, that one didn't.
    -- The rest of the codebase already handles `VZUCircuitHackPersistence`
    -- being nil (graceful degradation to in-memory), so the resource is
    -- fully functional without it. To re-enable: either drop this slot
    -- back in here once a future CFX build resolves the skip, or
    -- consolidate the persistence module's contents into the top of
    -- `server/cooldown.lua` (which loads correctly).
    'server/cooldown.lua',     -- VZUCircuitHackCD + ox_lib checkCooldown callback
    'server/devtools.lua',     -- /circuithackstats, /circuithacktop
    'server/main.lua',
}

ui_page 'nui/dist/index.html'

files {
    'nui/dist/index.html',
    'nui/dist/assets/*.js',
    'nui/dist/assets/*.css',
    'nui/dist/assets/*.png',  -- defensive: kept in case a future PNG is imported via TS (Vite hashes it into dist/assets/)
    'sounds/*.mp3',
}

dependencies {
    'ox_lib',
    -- oxmysql is OPTIONAL. The persistence layer probes GetResourceState
    -- at boot; if oxmysql isn't started, the resource stays fully in-memory.
}
