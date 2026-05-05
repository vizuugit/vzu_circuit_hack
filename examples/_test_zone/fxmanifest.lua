fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'VZU Studio'
description 'Smoke-test rig for VZU Circuit Hack — runs every example scenario from a single /vzutest command. Use it for QA passes and promo screenshots.'
version '1.0.0'

shared_scripts { '@ox_lib/init.lua' }
client_scripts { 'client.lua' }
server_scripts { 'server.lua' }

dependencies { 'vzu_circuit_hack', 'ox_lib' }
