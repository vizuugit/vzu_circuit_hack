--[[============================================================================
  VZU Circuit Hack — Test Zone (CLIENT)
  ----------------------------------------------------------------------------
  Smoke-test rig that chains the five example scenarios off one command:

      /vzutest list              → list scenarios + their tp anchor
      /vzutest atm               → tp + run ATM hack (medium)
      /vzutest lockpick          → spawn a sedan + run lockpick (sports)
      /vzutest door              → tp + run electronic door breach (medium)
      /vzutest pc <tier>         → spawn a laptop + run PC hack
      /vzutest safe <tier>       → tp + run safe crack
      /vzutest cycle             → run all 5 in sequence with a 4s gap
      /vzutest clear             → wipe spawned props + reset cooldowns

  Designed to be promo-friendly: every scenario starts with the player
  facing the prop at a clean angle. Use it as ensure-only — no DB hooks,
  no money, just the puzzle + a chat-line reward.
============================================================================]]

local SPOTS = {
    atm = {
        -- Coord chosen by the dev for promo capture (clean exterior angle).
        coord   = vector3(-1211.69, -336.73, 37.78),
        heading = 294.1,
        prop    = `prop_atm_01`,
        label   = 'ATM — promo spot',
    },
    lockpick = {
        coord         = vector3(-46.0, -787.4, 44.22),
        heading       = 165.0,
        spawn         = `sultanrs`,
        spawnDistance = 5.0,  -- room to walk up to the car
        label         = 'Sports vehicle spawn — downtown',
    },
    door = {
        coord   = vector3(2547.6, -382.4, 92.99),
        heading = 90.0,
        prop    = `v_ilev_canm_door1`,
        label   = 'Electronic door — Mission Row alley',
    },
    pc = {
        coord   = vector3(-913.95, -2342.7, 8.44),
        heading = 240.0,
        spawn   = `prop_laptop_lester`,
        label   = 'Laptop spawn — LSIA hangar',
    },
    safe = {
        coord   = vector3(-630.4, -237.1, 38.0),
        heading = 0.0,
        prop    = `v_ret_jewel_safe`,
        label   = 'Jewelry store safe',
    },
}

local spawnedEntities = {}  -- track props/vehicles we created so /clear can wipe them
local targetZoneIds   = {}  -- ox_target zone ids we registered, for cleanup

local function notify(msg, type)
    if lib and lib.notify then
        lib.notify({ title = 'VZU Test', description = msg, type = type or 'inform' })
    else
        TriggerEvent('chat:addMessage', { args = { '[VZU Test]', msg } })
    end
end

local function teleport(coord, heading)
    local ped = PlayerPedId()
    SetEntityCoords(ped, coord.x, coord.y, coord.z, false, false, false, true)
    SetEntityHeading(ped, heading or 0.0)
    Wait(150)  -- let the world stream in around us
end

local function loadModel(model)
    if HasModelLoaded(model) then return true end
    RequestModel(model)
    local timeout = 0
    while not HasModelLoaded(model) and timeout < 100 do
        Wait(50); timeout = timeout + 1
    end
    return HasModelLoaded(model)
end

local function spawnPropAtSpot(spot)
    if not spot.spawn then return nil end
    if not loadModel(spot.spawn) then return nil end
    local distance = spot.spawnDistance or 1.5
    local ahead = spot.coord + vector3(
        math.cos(math.rad(spot.heading)) * distance,
        math.sin(math.rad(spot.heading)) * distance,
        0.0
    )
    local entity
    if IsModelAVehicle(spot.spawn) then
        entity = CreateVehicle(spot.spawn, ahead.x, ahead.y, ahead.z, spot.heading + 90.0, true, false)
        -- Anchor it to our script so the ambient population manager won't
        -- silently despawn it / yank ownership while the NUI is open.
        SetEntityAsMissionEntity(entity, true, true)
        SetVehicleHasBeenOwnedByPlayer(entity, true)
        SetVehicleDoorsLocked(entity, 2)
        SetVehicleDoorsLockedForAllPlayers(entity, true)
        SetVehicleNumberPlateText(entity, 'VZUTEST')
    else
        entity = CreateObject(spot.spawn, ahead.x, ahead.y, ahead.z + 0.5, true, true, false)
        SetEntityAsMissionEntity(entity, true, true)
        PlaceObjectOnGroundProperly(entity)
    end
    SetModelAsNoLongerNeeded(spot.spawn)
    spawnedEntities[#spawnedEntities + 1] = entity
    return entity
end

local function clearSpawned()
    for _, e in ipairs(spawnedEntities) do
        if DoesEntityExist(e) then DeleteEntity(e) end
    end
    spawnedEntities = {}

    -- Drop any ox_target zones we registered, so a re-run starts clean.
    for _, zoneId in ipairs(targetZoneIds) do
        pcall(function() exports.ox_target:removeZone(zoneId) end)
    end
    targetZoneIds = {}
end

-- ─────────────────────────────────────────────────────────────────────
-- Scenario runners
-- ─────────────────────────────────────────────────────────────────────

local function runATM()
    local s = SPOTS.atm
    teleport(s.coord, s.heading)
    notify(s.label, 'inform')

    exports.vzu_circuit_hack:StartAdvanced({
        difficulty = 'medium',
        context    = { type = 'atm', metadata = { test = true } },
        callbacks  = {
            onSuccess  = function() TriggerServerEvent('vzu_test:result', 'atm', true)  end,
            onFail     = function() TriggerServerEvent('vzu_test:result', 'atm', false) end,
            onCancel   = function() notify('ATM test cancelled', 'inform') end,
            onCooldown = function(d)
                local sec = math.ceil((d.remainingMs or 0)/1000)
                notify(('ATM cooldown: %ds — try /vzutest clear'):format(sec), 'error')
            end,
        },
    })
end

local function unlockVehicle(vehicle)
    print(('[VZU Test] unlockVehicle called handle=%s'):format(tostring(vehicle)))

    if not DoesEntityExist(vehicle) then
        print('[VZU Test] unlockVehicle: entity does not exist')
        notify('Vehicle vanished during the puzzle', 'error')
        return false
    end

    print(('[VZU Test] before: lockState=%d hasControl=%s isMissionEntity=%s'):format(
        GetVehicleDoorLockStatus(vehicle),
        tostring(NetworkHasControlOfEntity(vehicle)),
        tostring(IsEntityAMissionEntity(vehicle))
    ))

    -- Aggressive control reclaim: re-issue the request every 100ms until
    -- we get it (or 2s elapses). One-shot requests sometimes get dropped.
    if not NetworkHasControlOfEntity(vehicle) then
        local deadline = GetGameTimer() + 2000
        while GetGameTimer() < deadline do
            NetworkRequestControlOfEntity(vehicle)
            Wait(100)
            if NetworkHasControlOfEntity(vehicle) then break end
        end
    end

    local hasControl = NetworkHasControlOfEntity(vehicle)
    print(('[VZU Test] after request: hasControl=%s'):format(tostring(hasControl)))

    -- Lock the entity to our script so cleanup can't yank it mid-write.
    SetEntityAsMissionEntity(vehicle, true, true)

    -- Apply the unlock through every channel that exists.
    SetVehicleDoorsLocked(vehicle, 1)               -- 1 = unlocked
    SetVehicleDoorsLockedForAllPlayers(vehicle, false)
    SetVehicleDoorsLockedForPlayer(vehicle, PlayerId(), false)
    SetVehicleNeedsToBeHotwired(vehicle, false)
    SetVehicleAlarm(vehicle, false)
    SetVehicleHasBeenOwnedByPlayer(vehicle, true)

    Wait(50)  -- one tick for the network sync

    print(('[VZU Test] after write: lockState=%d'):format(GetVehicleDoorLockStatus(vehicle)))

    -- Anti-relock watchdog. qbx_vehiclekeys (and similar) run their own
    -- ticker that re-locks any vehicle whose statebag owner doesn't match
    -- the player. Our spawned VZUTEST car has no statebag entry, so the
    -- keys system relocks it on every tick. We brute-force the unlocked
    -- state for 30 s — long enough for the player to enter and drive
    -- away on camera. Self-contained; doesn't affect other vehicles.
    CreateThread(function()
        local watchdogUntil = GetGameTimer() + 30000
        while GetGameTimer() < watchdogUntil do
            if not DoesEntityExist(vehicle) then break end
            -- Override the lock state every ~50ms
            SetVehicleDoorsLocked(vehicle, 1)
            SetVehicleDoorsLockedForAllPlayers(vehicle, false)
            SetVehicleDoorsLockedForPlayer(vehicle, PlayerId(), false)
            SetVehicleNeedsToBeHotwired(vehicle, false)
            -- If the player is in the driver seat, force the engine on.
            local ped = PlayerPedId()
            if GetVehiclePedIsIn(ped, false) == vehicle and GetPedInVehicleSeat(vehicle, -1) == ped then
                SetVehicleEngineOn(vehicle, true, false, false)
            end
            Wait(50)
        end
    end)

    -- Visual cue: pop the driver door, then shut it after a beat.
    SetVehicleDoorOpen(vehicle, 0, false, false)
    CreateThread(function()
        Wait(1500)
        if DoesEntityExist(vehicle) then
            SetVehicleDoorShut(vehicle, 0, false)
        end
    end)

    -- Always request keys, regardless of whether we got network control.
    -- Qbox / qb-vehiclekeys gate the engine separately from the lock; for
    -- the promo test we just hand the player a key so the engine starts.
    -- (A real lockpick flow would chain into a hotwire minigame instead.)
    local plate = GetVehicleNumberPlateText(vehicle)
    print(('[VZU Test] requesting vehicle keys for plate=%s'):format(tostring(plate)))
    TriggerServerEvent('vzu_test:giveVehicleKeys', plate)

    if not hasControl then
        notify('Lock command applied but network control is lost — door may re-lock for other clients', 'error')
        print('[VZU Test] unlockVehicle: returning false (no network control), keys event still fired')
        return false
    end

    notify('Vehicle unlocked + keys delivered — get in', 'success')
    print('[VZU Test] unlockVehicle: returning true (full success)')
    return true
end

local function triggerLockpickHack(vehicle)
    exports.vzu_circuit_hack:StartAdvanced({
        difficulty = 'medium',  -- sports class default for sultanrs
        context    = { type = 'vehicle', metadata = { test = true, plate = 'VZUTEST' } },
        callbacks  = {
            onSuccess = function(data)
                print('[VZU Test] LOCKPICK onSuccess fired')
                print(('[VZU Test]   timeMs=%s clickCount=%s'):format(
                    tostring(data and data.timeMs),
                    tostring(data and data.clickCount)
                ))
                local ok = unlockVehicle(vehicle)
                print(('[VZU Test] unlockVehicle returned: %s'):format(tostring(ok)))
                TriggerServerEvent('vzu_test:result', 'lockpick', ok)
            end,
            onFail = function(data)
                print(('[VZU Test] LOCKPICK onFail fired. reason=%s'):format(tostring(data and data.reason)))
                notify(('Hack failed: %s'):format(tostring(data and data.reason or '?')), 'error')
                TriggerServerEvent('vzu_test:result', 'lockpick', false)
            end,
            onCancel = function()
                print('[VZU Test] LOCKPICK onCancel fired')
                notify('Lockpick test cancelled', 'inform')
            end,
            onCooldown = function(d)
                local sec = math.ceil((d.remainingMs or 0)/1000)
                print(('[VZU Test] LOCKPICK onCooldown fired. remainingMs=%d'):format(d.remainingMs or 0))
                notify(('Vehicle cooldown: %ds'):format(sec), 'error')
            end,
        },
    })
end

-- Pending manual trigger — set by every promo runner so /vzutest:now can
-- fire the puzzle without ox_target if target wiring is broken.
local pendingTrigger = nil

local function runLockpick()
    local s = SPOTS.lockpick
    teleport(s.coord, s.heading)
    notify(s.label, 'inform')
    local vehicle = spawnPropAtSpot(s)
    if not vehicle then notify('Failed to spawn vehicle', 'error') return end

    -- Set up the manual fallback first — guaranteed available even if
    -- the ox_target wiring below explodes.
    pendingTrigger = function() triggerLockpickHack(vehicle) end

    -- Notify BEFORE the ox_target call so the player gets feedback even
    -- if target registration throws.
    notify('Walk to the car — "Hack" prompt nearby (or /vzutest:now)', 'inform')

    -- Let the entity settle before registering target.
    Wait(500)

    if GetResourceState('ox_target') ~= 'started' then
        print('[VZU Test] ox_target not started — use /vzutest:now')
        notify('ox_target not started — use /vzutest:now', 'error')
        return
    end

    if not DoesEntityExist(vehicle) then
        print('[VZU Test] vehicle gone before target registered: handle=' .. tostring(vehicle))
        notify('Vehicle disappeared — use /vzutest:now', 'error')
        return
    end

    -- Use a BOX ZONE around the parked car instead of attaching to the
    -- vehicle entity. addLocalEntity competes with bone-targeted options
    -- registered by other resources (e.g. the "toggle door" entry from a
    -- vehicle-keys resource). A dedicated zone is independent of those
    -- and shows our prompt cleanly.
    local zoneCoords = GetEntityCoords(vehicle)
    local zoneRot    = GetEntityHeading(vehicle)

    local zoneId
    local ok, err = pcall(function()
        zoneId = exports.ox_target:addBoxZone({
            coords   = zoneCoords,
            size     = vec3(5.5, 2.6, 2.0),  -- car-sized footprint
            rotation = zoneRot,
            debug    = false,                 -- set true to visualise the zone
            options  = {
                {
                    name     = 'vzu_test_lockpick_hack',
                    icon     = 'fa-solid fa-key',
                    label    = 'Hack',
                    distance = 3.0,
                    onSelect = function()
                        if zoneId then
                            pcall(function() exports.ox_target:removeZone(zoneId) end)
                        end
                        pendingTrigger = nil
                        triggerLockpickHack(vehicle)
                    end,
                },
            },
        })
    end)

    if not ok then
        print('[VZU Test] ox_target addBoxZone FAILED: ' .. tostring(err))
        notify('ox_target zone failed (see F8) — use /vzutest:now', 'error')
    else
        print(('[VZU Test] ox_target addBoxZone OK zoneId=%s vehicle=%d'):format(tostring(zoneId), vehicle))
        if zoneId then targetZoneIds[#targetZoneIds + 1] = zoneId end
    end
end

local function runDoor()
    local s = SPOTS.door
    teleport(s.coord, s.heading)
    notify(s.label, 'inform')

    exports.vzu_circuit_hack:StartAdvanced({
        difficulty = 'medium',
        context    = { type = 'door', metadata = { test = true, doorId = 'test_door' } },
        callbacks  = {
            onSuccess  = function()
                local ent = GetClosestObjectOfType(s.coord.x, s.coord.y, s.coord.z, 1.5, s.prop, false, false, false)
                if ent ~= 0 then
                    SetEntityHeading(ent, GetEntityHeading(ent) + 30.0)
                    Wait(8000)
                    SetEntityHeading(ent, GetEntityHeading(ent) - 30.0)
                end
                TriggerServerEvent('vzu_test:result', 'door', true)
            end,
            onFail     = function() TriggerServerEvent('vzu_test:result', 'door', false) end,
            onCancel   = function() notify('Door test cancelled', 'inform') end,
            onCooldown = function(d)
                local sec = math.ceil((d.remainingMs or 0)/1000)
                notify(('Door cooldown: %ds'):format(sec), 'error')
            end,
        },
    })
end

local function runPC(tier)
    local s = SPOTS.pc
    teleport(s.coord, s.heading)
    notify(('%s — tier=%s'):format(s.label, tier or 'residential'), 'inform')
    spawnPropAtSpot(s)

    local DIFF = { residential = 'easy', corporate = 'medium', military = 'hard' }
    local difficulty = DIFF[tier] or 'easy'

    exports.vzu_circuit_hack:StartAdvanced({
        difficulty = difficulty,
        context    = { type = 'computer', metadata = { test = true, tier = tier or 'residential' } },
        callbacks  = {
            onSuccess  = function() TriggerServerEvent('vzu_test:result', 'pc:'..(tier or 'residential'), true)  end,
            onFail     = function() TriggerServerEvent('vzu_test:result', 'pc:'..(tier or 'residential'), false) end,
            onCancel   = function() notify('PC test cancelled', 'inform') end,
            onCooldown = function(d)
                local sec = math.ceil((d.remainingMs or 0)/1000)
                notify(('PC cooldown: %ds'):format(sec), 'error')
            end,
        },
    })
end

local function runSafe(tier)
    local s = SPOTS.safe
    teleport(s.coord, s.heading)
    notify(('%s — tier=%s'):format(s.label, tier or 'mid'), 'inform')

    local DIFF = { low = 'medium', mid = 'hard', high = 'hard' }
    local difficulty = DIFF[tier] or 'hard'

    exports.vzu_circuit_hack:StartAdvanced({
        difficulty = difficulty,
        context    = { type = 'safe', metadata = { test = true, tier = tier or 'mid' } },
        callbacks  = {
            onSuccess  = function() TriggerServerEvent('vzu_test:result', 'safe:'..(tier or 'mid'), true)  end,
            onFail     = function() TriggerServerEvent('vzu_test:result', 'safe:'..(tier or 'mid'), false) end,
            onCancel   = function() notify('Safe test cancelled', 'inform') end,
            onCooldown = function(d)
                local sec = math.ceil((d.remainingMs or 0)/1000)
                notify(('Safe cooldown: %ds'):format(sec), 'error')
            end,
        },
    })
end

local function runCycle()
    notify('Cycling all 5 scenarios...', 'inform')
    -- Use the 'stresstest' context type which is whitelisted by the server
    -- to skip cooldowns. We trigger by directly calling each runner with
    -- a wait gap so the user can capture each.
    -- NOTE: cycle re-enables cooldowns mid-flow if the server-bypass list
    -- isn't applied to these context types — running /vzutest clear
    -- between captures is a clean way to repeat.
    local steps = { runATM, runLockpick, runDoor, function() runPC('corporate') end, function() runSafe('mid') end }
    CreateThread(function()
        for i, step in ipairs(steps) do
            notify(('Step %d/%d'):format(i, #steps), 'inform')
            step()
            Wait(35000)  -- 30s puzzle + 5s breath; bump if timer is longer
        end
        notify('Cycle complete', 'success')
    end)
end

-- ─────────────────────────────────────────────────────────────────────
-- /vzutest dispatcher
-- ─────────────────────────────────────────────────────────────────────

RegisterCommand('vzutest', function(_, args)
    local sub = (args[1] or 'list'):lower()

    if sub == 'list' then
        notify('atm | lockpick | door | pc <tier> | safe <tier> | cycle | clear | god | revive | now', 'inform')
        for k, s in pairs(SPOTS) do
            print(('[VZU Test] %s -> %s'):format(k, s.label))
        end
        return
    elseif sub == 'atm'      then runATM()
    elseif sub == 'lockpick' then runLockpick()
    elseif sub == 'door'     then runDoor()
    elseif sub == 'pc'       then runPC(args[2])
    elseif sub == 'safe'     then runSafe(args[2])
    elseif sub == 'cycle'    then runCycle()
    elseif sub == 'clear'    then
        clearSpawned()
        TriggerServerEvent('vzu_test:resetCooldowns')
        pendingTrigger = nil
        notify('Spawned props cleared, cooldowns reset', 'success')
    elseif sub == 'god'      then ExecuteCommand('vzutest:god')
    elseif sub == 'revive'   then ExecuteCommand('vzutest:revive')
    elseif sub == 'now'      then ExecuteCommand('vzutest:now')
    else
        notify('Unknown subcommand. Use /vzutest list', 'error')
    end
end, false)

-- ─────────────────────────────────────────────────────────────────────
-- Promo-capture conveniences
-- /coords        — print + clipboard the ped's current vector3 + heading
-- /tp x y z [h]  — teleport the local ped to coords (h optional)
-- These belong to the test rig, not the public API.
-- ─────────────────────────────────────────────────────────────────────
RegisterCommand('coords', function()
    local ped = PlayerPedId()
    local p   = GetEntityCoords(ped)
    local h   = GetEntityHeading(ped)
    local s   = ('vector3(%.2f, %.2f, %.2f) heading=%.1f'):format(p.x, p.y, p.z, h)
    print('[VZU Test] ' .. s)
    -- SetClipboard is a CFX native available client-side
    pcall(function() SetClipboard(s) end)
    notify('Coords copied to clipboard', 'inform')
end, false)

RegisterCommand('tp', function(_, args)
    local x, y, z = tonumber(args[1]), tonumber(args[2]), tonumber(args[3])
    local h       = tonumber(args[4]) or 0.0
    if not x or not y or not z then
        notify('usage: /tp <x> <y> <z> [heading]', 'error')
        return
    end
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    -- If in a vehicle, move the vehicle (otherwise the game ejects you)
    local target = (veh ~= 0) and veh or ped
    SetEntityCoords(target, x, y, z, false, false, false, true)
    SetEntityHeading(target, h)
end, false)

-- Manual trigger fallback. If ox_target wiring fails (or you just want
-- to skip the walk-up step on a re-shoot), fire whatever scenario you
-- last set up.
RegisterCommand('vzutest:now', function()
    if not pendingTrigger then
        notify('No pending scenario — run /vzutest <scenario> first', 'error')
        return
    end
    local fn = pendingTrigger
    pendingTrigger = nil
    fn()
end, false)

-- ─────────────────────────────────────────────────────────────────────
-- /vzutest god — invincibility toggle for promo capture sessions.
-- If the ped is already dead/dying when toggled ON, also revives and
-- heals at the current position so the player can keep capturing
-- without round-tripping through a respawn screen.
-- /vzutest revive — heal + revive without changing god-mode state.
-- ─────────────────────────────────────────────────────────────────────
local godModeEnabled = false

local function reviveAtCurrent()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)

    -- 1. Native resurrect (handles GTA-level death).
    NetworkResurrectLocalPlayer(coords.x, coords.y, coords.z, heading, true, false)
    local newPed = PlayerPedId()

    -- 2. Break any stuck task / death anim / ragdoll.
    ClearPedTasksImmediately(newPed)
    SetPedToRagdoll(newPed, 1, 1, 0, false, false, false)  -- exit ragdoll cleanly
    Wait(50)
    ClearPedTasksImmediately(newPed)

    -- 3. Restore body state.
    SetEntityHealth(newPed, GetEntityMaxHealth(newPed))
    SetPedArmour(newPed, 100)

    -- 4. Clear "downed/laststand" statebags that ox_lib / qbx_medical use.
    pcall(function() LocalPlayer.state:set('isDead',     false, true) end)
    pcall(function() LocalPlayer.state:set('inLaststand', false, true) end)
    pcall(function() LocalPlayer.state:set('dead',       false, true) end)

    -- 5. Fire every revive event that any major medical resource listens to.
    --    Each is wrapped in pcall so a missing handler doesn't break the chain.
    local reviveEvents = {
        'hospital:client:Revive',          -- legacy qb-ambulancejob
        'qbx_medical:client:revive',       -- Qbox medical (lowercase)
        'qbx_medical:client:Revive',       -- Qbox medical (mixed case)
        'qb-ambulancejob:client:Revive',
        'esx_ambulancejob:revive',
        'pma-voice:setTalkingMode',        -- some custom systems chain through here
    }
    for _, evt in ipairs(reviveEvents) do
        pcall(function() TriggerEvent(evt) end)
    end

    -- 6. Make sure the camera and controls are unfrozen.
    DoScreenFadeIn(500)
    SetPlayerControl(PlayerId(), true, 0)
    FreezeEntityPosition(newPed, false)

    return newPed
end

RegisterCommand('vzutest:god', function()
    godModeEnabled = not godModeEnabled
    local ped = PlayerPedId()

    -- If turning ON and the ped is already dead, revive first so the
    -- invincibility flag actually has a body to attach to.
    if godModeEnabled and IsEntityDead(ped) then
        ped = reviveAtCurrent()
    end

    SetEntityInvincible(ped, godModeEnabled)
    SetPedCanRagdoll(ped, not godModeEnabled)
    SetPlayerInvincible(PlayerId(), godModeEnabled)
    if godModeEnabled then
        SetEntityHealth(ped, GetEntityMaxHealth(ped))
        SetPedArmour(ped, 100)
    end
    notify(godModeEnabled and 'GOD MODE: ON' or 'GOD MODE: OFF',
           godModeEnabled and 'success' or 'inform')
end, false)

RegisterCommand('vzutest:revive', function()
    reviveAtCurrent()
    notify('Revived + healed', 'success')
end, false)

-- Re-apply god mode on respawn so a death between captures doesn't
-- silently turn it off.
AddEventHandler('playerSpawned', function()
    if godModeEnabled then
        local ped = PlayerPedId()
        SetEntityInvincible(ped, true)
        SetPedCanRagdoll(ped, false)
        SetPlayerInvincible(PlayerId(), true)
        SetEntityHealth(ped, GetEntityMaxHealth(ped))
        SetPedArmour(ped, 100)
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() then clearSpawned() end
end)
