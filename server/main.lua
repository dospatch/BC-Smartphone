local QBCore = exports['qb-core']:GetCoreObject()
local ActiveCalls = {}
local CallSequence = 0
local function validPhoneNumber(value) return type(value) == 'string' and #value > 0 and #value <= 20 and value:match('^[%d%+%-%#%*]+$') ~= nil end

local function notify(src, message, kind)
    TriggerClientEvent('ox_lib:notify', src, { title = 'BC Smartphone', description = message, type = kind or 'inform' })
end
local function getPlayer(src) return QBCore.Functions.GetPlayer(src) end
local function getPhoneNumber(Player)
    local number = Player and Player.PlayerData and Player.PlayerData.charinfo and Player.PlayerData.charinfo.phone
    return number and tostring(number) ~= '' and tostring(number) or nil
end

-- Keep an existing QBCore character number; only assign one when the field is empty.
local function ensurePhoneNumber(Player)
    local existing = getPhoneNumber(Player)
    if existing then return existing end
    if not Player or not Player.PlayerData or not Player.PlayerData.citizenid then return nil end

    for attempt = 1, 60 do
        local candidate = ('%07d'):format(math.random(0, 9999999))
        local owner = MySQL.scalar.await(
            "SELECT citizenid FROM players WHERE JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.phone')) = ? LIMIT 1",
            { candidate }
        )
        if not owner then
            local charinfo = Player.PlayerData.charinfo or {}
            charinfo.phone = candidate
            local updated = MySQL.update.await(
                "UPDATE players SET charinfo = JSON_SET(COALESCE(charinfo, '{}'), '$.phone', ?) WHERE citizenid = ?",
                { candidate, Player.PlayerData.citizenid }
            )
            if updated and updated > 0 then
                Player.Functions.SetPlayerData('charinfo', charinfo)
                return candidate
            end
        end
    end
    print(('[bc-smartphone] Could not assign a unique phone number to citizen %s after 60 attempts.'):format(Player.PlayerData.citizenid))
    return nil
end
local function findOnlineByNumber(number)
    number = tostring(number or '')
    for _, id in ipairs(QBCore.Functions.GetPlayers()) do
        local target = getPlayer(id)
        if target and getPhoneNumber(target) == number then return tonumber(id), target end
    end
end

local function setCallVoice(playerId, channel)
    if Config.UsePmaVoice == false then return true end
    if GetResourceState('pma-voice') ~= 'started' then return false end
    local ok, err = pcall(function()
        exports['pma-voice']:setPlayerCall(playerId, channel)
    end)
    if not ok then
        print(('[bc-smartphone] pma-voice call channel update failed for %s: %s'):format(playerId, tostring(err)))
    end
    return ok
end

local function clearCallVoice(playerId)
    if Config.UsePmaVoice == false or GetResourceState('pma-voice') ~= 'started' then return end
    setCallVoice(playerId, 0)
end

QBCore.Functions.CreateCallback('bc-smartphone:server:getBootstrap', function(source, cb)
    local Player = getPlayer(source)
    if not Player then cb({}) return end
    local settings = MySQL.single.await('SELECT wallpaper, ringtone, notifications FROM bc_phone_settings WHERE citizenid = ?', { Player.PlayerData.citizenid })
    cb({
        player = {
            name = (Player.PlayerData.charinfo.firstname or '') .. ' ' .. (Player.PlayerData.charinfo.lastname or ''),
            number = ensurePhoneNumber(Player) or 'Not assigned'
        },
        settings = settings or { wallpaper = Config.DefaultWallpaper, ringtone = 'classic', notifications = 1 },
        apps = Config.Apps
    })
end)

QBCore.Functions.CreateCallback('bc-smartphone:server:getMessages', function(source, cb, otherNumber)
    local Player = getPlayer(source)
    if not Player then cb({ ok = false, messages = {} }) return end
    local own = getPhoneNumber(Player)
    if not own or not otherNumber then cb({ ok = false, messages = {} }) return end
    local other = tostring(otherNumber):sub(1, 20)
    if not validPhoneNumber(other) then cb({ ok = false, messages = {} }) return end
    local rows = MySQL.query.await([[
        SELECT id, sender, receiver, message, created_at
        FROM bc_phone_messages
        WHERE (sender = ? AND receiver = ?) OR (sender = ? AND receiver = ?)
        ORDER BY id ASC LIMIT 100
    ]], { own, other, other, own })
    MySQL.update.await('UPDATE bc_phone_messages SET is_read = 1 WHERE sender = ? AND receiver = ?', { other, own })
    cb({ ok = true, messages = rows or {} })
end)

QBCore.Functions.CreateCallback('bc-smartphone:server:sendMessage', function(source, cb, number, message)
    local src = source
    local Player = getPlayer(src)
    number, message = tostring(number or ''):sub(1, 20), tostring(message or '')
    if not Player or #message < 1 or #message > Config.MaxMessageLength then cb({ ok = false, error = 'Message is empty or too long.' }) return end
    local sender = getPhoneNumber(Player)
    if not sender or not validPhoneNumber(number) or number == sender then cb({ ok = false, error = 'Enter a valid recipient number.' }) return end
    local receiverId = findOnlineByNumber(number)
    local senderName = (Player.PlayerData.charinfo.firstname or 'Unknown'):sub(1, 80)
    local id = MySQL.insert.await('INSERT INTO bc_phone_messages (sender, receiver, sender_name, message) VALUES (?, ?, ?, ?)', { sender, number, senderName, message })
    if not id then cb({ ok = false, error = 'Message could not be saved.' }) return end
    if receiverId then
        TriggerClientEvent('bc-smartphone:client:incomingMessage', receiverId, { id = id, sender = sender, receiver = number, sender_name = senderName, message = message })
    end
    TriggerClientEvent('bc-smartphone:client:incomingMessage', src, { id = id, sender = sender, receiver = number, sender_name = senderName, message = message, outgoing = true })
    cb({ ok = true, id = id, delivered = receiverId ~= nil })
end)

QBCore.Functions.CreateCallback('bc-smartphone:server:getContacts', function(source, cb)
    local Player = getPlayer(source)
    if not Player then cb({ ok = false, contacts = {} }) return end
    local rows = MySQL.query.await('SELECT id, name, number FROM bc_phone_contacts WHERE citizenid = ? ORDER BY name ASC', { Player.PlayerData.citizenid })
    cb({ ok = true, contacts = rows or {} })
end)
QBCore.Functions.CreateCallback('bc-smartphone:server:saveContact', function(source, cb, data)
    local Player = getPlayer(source)
    if not Player or type(data) ~= 'table' then cb({ ok = false }) return end
    local name, number = tostring(data.name or ''):sub(1, 60), tostring(data.number or ''):sub(1, 20)
    if name == '' or number == '' then cb({ ok = false, error = 'Name and number are required.' }) return end
    if data.id then
        MySQL.update.await('UPDATE bc_phone_contacts SET name = ?, number = ? WHERE id = ? AND citizenid = ?', { name, number, tonumber(data.id), Player.PlayerData.citizenid })
    else
        MySQL.insert.await('INSERT INTO bc_phone_contacts (citizenid, name, number) VALUES (?, ?, ?)', { Player.PlayerData.citizenid, name, number })
    end
    cb({ ok = true })
end)
QBCore.Functions.CreateCallback('bc-smartphone:server:deleteContact', function(source, cb, id)
    local Player = getPlayer(source)
    if not Player then cb({ ok = false }) return end
    MySQL.update.await('DELETE FROM bc_phone_contacts WHERE id = ? AND citizenid = ?', { tonumber(id), Player.PlayerData.citizenid })
    cb({ ok = true })
end)

RegisterNetEvent('bc-smartphone:server:startCall', function(number)
    local src = source
    local Player = getPlayer(src)
    local callerNumber = getPhoneNumber(Player)
    local targetId = findOnlineByNumber(tostring(number or ''))
    number = tostring(number or '')
    if not callerNumber or not validPhoneNumber(number) or not targetId or targetId == src then notify(src, 'That number is unavailable.', 'error') return end
    if ActiveCalls[src] or ActiveCalls[targetId] then notify(src, 'One of the lines is busy.', 'error') return end
    CallSequence = CallSequence + 1
    local callToken = CallSequence
    ActiveCalls[src] = { peer = targetId, state = 'ringing', token = callToken }
    ActiveCalls[targetId] = { peer = src, state = 'incoming', token = callToken }
    TriggerClientEvent('bc-smartphone:client:callStatus', src, { state = 'ringing', number = number })
    TriggerClientEvent('bc-smartphone:client:incomingCall', targetId, { from = callerNumber })
    SetTimeout(Config.CallRingTimeout * 1000, function()
        local current = ActiveCalls[src]
        if current and current.token == callToken and current.state == 'ringing' then
            ActiveCalls[src], ActiveCalls[targetId] = nil, nil
            clearCallVoice(src)
            clearCallVoice(targetId)
            TriggerClientEvent('bc-smartphone:client:callEnded', src, { reason = 'unanswered' })
            TriggerClientEvent('bc-smartphone:client:callEnded', targetId, { reason = 'unanswered' })
        end
    end)
end)
RegisterNetEvent('bc-smartphone:server:answerCall', function()
    local src = source
    local call = ActiveCalls[src]
    if not call or call.state ~= 'incoming' then return end
    ActiveCalls[src].state = 'connected'
    if ActiveCalls[call.peer] then ActiveCalls[call.peer].state = 'connected' end
    local callerVoiceOk = setCallVoice(src, call.token)
    local receiverVoiceOk = setCallVoice(call.peer, call.token)
    if not callerVoiceOk or not receiverVoiceOk then
        clearCallVoice(src)
        clearCallVoice(call.peer)
        notify(src, 'Call connected, but voice audio is unavailable. Check that pma-voice is started.', 'error')
        notify(call.peer, 'Call connected, but voice audio is unavailable. Check that pma-voice is started.', 'error')
    end
    TriggerClientEvent('bc-smartphone:client:callStatus', src, { state = 'connected' })
    TriggerClientEvent('bc-smartphone:client:callStatus', call.peer, { state = 'connected' })
end)
RegisterNetEvent('bc-smartphone:server:endCall', function()
    local src = source
    local call = ActiveCalls[src]
    if not call then return end
    ActiveCalls[src], ActiveCalls[call.peer] = nil, nil
    clearCallVoice(src)
    clearCallVoice(call.peer)
    TriggerClientEvent('bc-smartphone:client:callEnded', src, { reason = 'ended' })
    TriggerClientEvent('bc-smartphone:client:callEnded', call.peer, { reason = 'ended' })
end)
AddEventHandler('playerDropped', function()
    local src = source
    local call = ActiveCalls[src]
    if call then
        clearCallVoice(src)
        clearCallVoice(call.peer)
        ActiveCalls[call.peer] = nil
        TriggerClientEvent('bc-smartphone:client:callEnded', call.peer, { reason = 'disconnected' })
    end
    ActiveCalls[src] = nil
end)

QBCore.Functions.CreateCallback('bc-smartphone:server:createServiceRequest', function(source, cb, data)
    local Player = getPlayer(source)
    if not Player or type(data) ~= 'table' then cb({ ok = false }) return end
    local service = tostring(data.service or '')
    local message = tostring(data.message or ''):sub(1, Config.MaxServiceRequestLength)
    local definition = Config.ServiceJobs[service]
    if not definition or message == '' then cb({ ok = false, error = 'Choose a service and enter a request.' }) return end
    local coords = GetEntityCoords(GetPlayerPed(source))
    local fullName = (Player.PlayerData.charinfo.firstname or '') .. ' ' .. (Player.PlayerData.charinfo.lastname or '')
    local id = MySQL.insert.await('INSERT INTO bc_phone_service_requests (citizenid, player_name, phone_number, service, message, x, y, z) VALUES (?, ?, ?, ?, ?, ?, ?, ?)', {
        Player.PlayerData.citizenid, fullName, getPhoneNumber(Player) or '', service, message, coords.x, coords.y, coords.z
    })
    for _, playerId in ipairs(QBCore.Functions.GetPlayers()) do
        local target = getPlayer(playerId)
        if target and target.PlayerData.job and target.PlayerData.job.name == definition.job then
            TriggerClientEvent('ox_lib:notify', playerId, { title = definition.label .. ' request', description = 'A new service request is available in the BC Smartphone system.', type = 'inform' })
        end
    end
    cb({ ok = true, id = id })
end)


QBCore.Functions.CreateCallback('bc-smartphone:server:getPhotos', function(source, cb)
    local Player = getPlayer(source)
    if not Player then cb({ ok = false, photos = {} }) return end
    local rows = MySQL.query.await('SELECT id, image, created_at FROM bc_phone_photos WHERE citizenid = ? ORDER BY id DESC LIMIT 30', { Player.PlayerData.citizenid })
    cb({ ok = true, photos = rows or {} })
end)
QBCore.Functions.CreateCallback('bc-smartphone:server:savePhoto', function(source, cb, image)
    local Player = getPlayer(source)
    if not Player or type(image) ~= 'string' or #image < 100 or #image > Config.MaxPhotoBytes or not image:match('^data:image/%w+;base64,') then
        cb({ ok = false, error = 'Photo was invalid or too large.' })
        return
    end
    local count = MySQL.scalar.await('SELECT COUNT(*) FROM bc_phone_photos WHERE citizenid = ?', { Player.PlayerData.citizenid }) or 0
    if tonumber(count) >= Config.MaxPhotosPerCharacter then
        cb({ ok = false, error = 'Your gallery is full. Delete a photo first.' })
        return
    end
    local id = MySQL.insert.await('INSERT INTO bc_phone_photos (citizenid, image) VALUES (?, ?)', { Player.PlayerData.citizenid, image })
    cb({ ok = id ~= nil, id = id })
end)
QBCore.Functions.CreateCallback('bc-smartphone:server:deletePhoto', function(source, cb, id)
    local Player = getPlayer(source)
    if not Player then cb({ ok = false }) return end
    MySQL.update.await('DELETE FROM bc_phone_photos WHERE id = ? AND citizenid = ?', { tonumber(id), Player.PlayerData.citizenid })
    cb({ ok = true })
end)

QBCore.Functions.CreateCallback('bc-smartphone:server:saveSettings', function(source, cb, data)
    local Player = getPlayer(source)
    if not Player or type(data) ~= 'table' then cb({ ok = false }) return end
    local wallpaper = tostring(data.wallpaper or Config.DefaultWallpaper)
    local ringtone = tostring(data.ringtone or 'classic')
    local notifications = data.notifications == false and 0 or 1
    if wallpaper ~= 'aurora' and wallpaper ~= 'midnight' and wallpaper ~= 'ember' then wallpaper = Config.DefaultWallpaper end
    if ringtone ~= 'classic' and ringtone ~= 'digital' and ringtone ~= 'silent' then ringtone = 'classic' end
    MySQL.insert.await([[
        INSERT INTO bc_phone_settings (citizenid, wallpaper, ringtone, notifications)
        VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE wallpaper = VALUES(wallpaper), ringtone = VALUES(ringtone), notifications = VALUES(notifications)
    ]], { Player.PlayerData.citizenid, wallpaper, ringtone, notifications })
    cb({ ok = true })
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for playerId in pairs(ActiveCalls) do
        clearCallVoice(playerId)
    end
end)
