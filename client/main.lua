local QBCore = exports['qb-core']:GetCoreObject()
local isOpen = false
local PlayerData = {}
local notificationsEnabled = true

local function hasPhone()
    if not Config.RequirePhoneItem then return true end
    local count = exports.ox_inventory:Search('count', Config.PhoneItem)
    return (count or 0) > 0
end

local function setPhone(state)
    if state and not hasPhone() then
        lib.notify({ title = 'BC Smartphone', description = 'You need a phone to use this.', type = 'error' })
        return
    end
    isOpen = state
    SetNuiFocus(state, state)
    SendNUIMessage({ action = state and 'open' or 'close' })
    if state then
        QBCore.Functions.TriggerCallback('bc-smartphone:server:getBootstrap', function(data)
            data = data or {}
            notificationsEnabled = not data.settings or tonumber(data.settings.notifications or 1) == 1
            SendNUIMessage({ action = 'bootstrap', data = data })
        end)
    end
end

RegisterCommand(Config.OpenCommand, function() setPhone(not isOpen) end, false)
RegisterKeyMapping(Config.OpenCommand, 'Open BC Smartphone', 'keyboard', Config.OpenKey)

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData()
end)
RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = {}
    setPhone(false)
end)

RegisterNetEvent('bc-smartphone:client:incomingMessage', function(message)
    SendNUIMessage({ action = 'incomingMessage', data = message })
    if not isOpen and notificationsEnabled then
        lib.notify({ title = 'New message', description = ('From %s'):format(message.sender_name or message.sender), type = 'inform' })
    end
end)
RegisterNetEvent('bc-smartphone:client:incomingCall', function(data)
    if not isOpen then setPhone(true) end
    SendNUIMessage({ action = 'incomingCall', data = data })
    if notificationsEnabled then lib.notify({ title = 'Incoming call', description = ('Call from %s'):format(data.from), type = 'inform' }) end
end)
RegisterNetEvent('bc-smartphone:client:callEnded', function() SendNUIMessage({ action = 'callEnded' }) end)
RegisterNetEvent('bc-smartphone:client:callStatus', function(data) SendNUIMessage({ action = 'callStatus', data = data }) end)

RegisterNUICallback('close', function(_, cb) setPhone(false) cb({ ok = true }) end)
RegisterNUICallback('getMessages', function(data, cb)
    QBCore.Functions.TriggerCallback('bc-smartphone:server:getMessages', function(result)
        cb(result or { ok = false, messages = {} })
    end, data.number)
end)
RegisterNUICallback('sendMessage', function(data, cb)
    QBCore.Functions.TriggerCallback('bc-smartphone:server:sendMessage', function(result) cb(result or { ok = false, error = 'Message could not be sent.' }) end, data.number, data.message)
end)
RegisterNUICallback('getContacts', function(_, cb)
    QBCore.Functions.TriggerCallback('bc-smartphone:server:getContacts', function(result)
        cb(result or { ok = true, contacts = {} })
    end)
end)
RegisterNUICallback('saveContact', function(data, cb)
    QBCore.Functions.TriggerCallback('bc-smartphone:server:saveContact', function(result)
        cb(result or { ok = false })
    end, data)
end)
RegisterNUICallback('deleteContact', function(data, cb)
    QBCore.Functions.TriggerCallback('bc-smartphone:server:deleteContact', function(result)
        cb(result or { ok = false })
    end, data.id)
end)
RegisterNUICallback('startCall', function(data, cb) TriggerServerEvent('bc-smartphone:server:startCall', data.number) cb({ ok = true }) end)
RegisterNUICallback('answerCall', function(_, cb) TriggerServerEvent('bc-smartphone:server:answerCall') cb({ ok = true }) end)
RegisterNUICallback('endCall', function(_, cb) TriggerServerEvent('bc-smartphone:server:endCall') cb({ ok = true }) end)
RegisterNUICallback('createServiceRequest', function(data, cb)
    QBCore.Functions.TriggerCallback('bc-smartphone:server:createServiceRequest', function(result)
        cb(result or { ok = false })
    end, data)
end)
RegisterNUICallback('setWaypoint', function(data, cb)
    local x, y = tonumber(data.x), tonumber(data.y)
    if x and y then SetNewWaypoint(x + 0.0, y + 0.0) cb({ ok = true }) else cb({ ok = false }) end
end)
RegisterNUICallback('saveSettings', function(data, cb)
    QBCore.Functions.TriggerCallback('bc-smartphone:server:saveSettings', function(result)
        if result and result.ok then notificationsEnabled = data.notifications ~= false end
        cb(result or { ok = false })
    end, data)
end)
RegisterNUICallback('takePhoto', function(_, cb)
    if GetResourceState('screenshot-basic') ~= 'started' then cb({ ok = false, error = 'screenshot-basic is not installed.' }) return end
    exports['screenshot-basic']:requestScreenshot(function(image)
        QBCore.Functions.TriggerCallback('bc-smartphone:server:savePhoto', function(result)
            result = result or { ok = false }
            if result.ok then result.image = image end
            cb(result)
        end, image)
    end)
end)
RegisterNUICallback('getPhotos', function(_, cb)
    QBCore.Functions.TriggerCallback('bc-smartphone:server:getPhotos', function(result) cb(result or { ok = false, photos = {} }) end)
end)
RegisterNUICallback('deletePhoto', function(data, cb)
    QBCore.Functions.TriggerCallback('bc-smartphone:server:deletePhoto', function(result) cb(result or { ok = false }) end, data.id)
end)

CreateThread(function() PlayerData = QBCore.Functions.GetPlayerData() or {} end)
AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then SetNuiFocus(false, false) end
end)
