--[[
    VZU Circuit Hack - Client Event Bridge

    The server emits three network events. This file forwards them to the
    locally-named events configured in shared/config.lua (Config.Events).

    Server-owners listen on Config.Events.* — defaults below — to wire the
    minigame into their own heists, hacks or robbery flows.

    Available events (server -> client):
      vzu-circuit-hack:result   (success:boolean, reason:string|nil)
      vzu-circuit-hack:success  (data:{ timeMs, difficulty })
      vzu-circuit-hack:fail     (reason:string)

    Forwarded local events (default names):
      vzu-circuit-hack:onResult
      vzu-circuit-hack:onSuccess
      vzu-circuit-hack:onFail

    Plus an outbound 'onStart' fired from client/main.lua when a hack opens.
]]

RegisterNetEvent('vzu-circuit-hack:result', function(success, reason)
    TriggerEvent(Config.Events.onResult, {
        success = success and true or false,
        reason  = reason,
    })
end)

RegisterNetEvent('vzu-circuit-hack:success', function(data)
    TriggerEvent(Config.Events.onSuccess, data or {})
end)

RegisterNetEvent('vzu-circuit-hack:fail', function(reason)
    TriggerEvent(Config.Events.onFail, { reason = reason })
end)
