-- ============================================
-- More exclusive content you will find here:
-- Cleaned and working - hot scripts and more.
--
-- https://unlocknow.net/releases
-- https://discord.gg/unlocknoww
-- ============================================



Custom = Custom or {}
function Custom.GetLastPosition(cid)
    local p = promise.new()
    if Config.Framework == 'qbcore' then
        local result = MySQL.Sync.fetchAll('SELECT position FROM players WHERE citizenid=@citizenid', {['@citizenid'] = cid})
        if result ~= nil and result[1] ~= nil then
            p:resolve(json.decode(result[1].position))
        else
            p:resolve(nil)
        end
    elseif Config.Framework == 'esx' then
        local result = MySQL.Sync.fetchAll('SELECT position FROM users WHERE identifier=@identifier', {['@identifier'] = cid})
        if result ~= nil and result[1] ~= nil then
            p:resolve(json.decode(result[1].position))
        else
            p:resolve(nil)
        end
    end
    return Citizen.Await(p)    
end
function Custom.QueryCreatePlayer(src, data, id)
    if Config.Framework == 'esx' then
        local accounts = {
            bank = 0,
            money = 0
        }
        MySQL.Async.execute([[INSERT INTO users 
        (identifier,accounts, firstname, lastname, dateofbirth, sex, height, nationality, inventory, loadout, metadata, position, skin, status) 
        VALUES (@id, @acc, @fi, @la, @bi, @se, @he, @na, @inv, @lo, @me, @po, @sk, @st) 
        ON DUPLICATE KEY UPDATE identifier = @id, accounts = @acc, firstname = @fi, lastname = @la, dateofbirth = @bi, sex = @se, height = @he, nationality = @na, inventory = @inv, loadout = @lo, metadata = @me, position = @po, skin = @sk, status = @st
        ]],
        {
            ['@id'] = id,
            ['@acc'] = json.encode(accounts),
            ['@fi'] = data.charinfo.firstname,
            ['@la'] = data.charinfo.lastname,
            ['@bi'] = data.charinfo.birthdate,
            ['@se'] = tostring(data) == "1" and "f" or "m",
            ['@he'] = 0,
            ['@na'] = data.charinfo.nationality,
            ['@inv'] = "[]",
            ['@lo'] = "[]",
            ['@me'] = "{}",
            ['@po'] = json.encode(GetEntityCoords(GetPlayerPed(src))),
            ['@sk'] = json.encode(data.skin) or "{}",
            ['@st'] = "[]"
        })
    end
end 
function Custom.Model(identifier)
    local p = promise.new()
    if Config.Framework == 'qbcore' then
        local result = MySQL.Sync.fetchAll('SELECT charinfo FROM players WHERE citizenid=@citizenid', {['@citizenid'] = identifier})
        if result ~= nil and result[1] ~= nil then
            local charinfo = json.decode(result[1].charinfo)
            p:resolve(charinfo.model) -- Adjust this based on how QBCore stores models in your DB
        else
            p:resolve(nil)
        end
    elseif Config.Framework == 'esx' then
        local result = MySQL.Sync.fetchAll('SELECT skin FROM users WHERE identifier=@identifier', {['@identifier'] = identifier})
        if result ~= nil and result[1] ~= nil then
            p:resolve(json.decode(result[1].skin).model)
        else
            p:resolve(nil)
        end
    else
        p:resolve(nil)
    end

    local model = Citizen.Await(p)
    print('model', model)
    return model
end
