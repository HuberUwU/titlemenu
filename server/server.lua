--========================================================
-- Origen Titlemenu - server.lua (cleanup/refactor)
--========================================================

local pendingESXSpawn = {}     -- [source] = spawnData (para esx:playerLoaded)
local identityLoaded  = {}     -- [identifier] = true/false
local identityCache   = {}     -- [identifier] = identityData

--========================================================
-- Helpers
--========================================================

local function getPlayerLicense(src)
    local identifier

    if Config.UseQBOX then
        identifier = GetPlayerIdentifierByType(src, "license2")
        if debug then debug(("license: %s"):format(identifier)) end
    else
        identifier = FW_GetIdentifier(src, "license")
    end

    return identifier
end

local function getPlayerNameSafe(src)
    local name = GetPlayerName(src)
    return name or ("src:%s"):format(tostring(src))
end

local function getPlayerSlotsByLicense(license)
    local slots = Config.DefaultSlots

    local rows = MySQL.query.await("SELECT slots FROM origen_titlemenu WHERE license = ?", { license })
    if rows and rows[1] and rows[1].slots then
        local n = tonumber(rows[1].slots)
        if n then
            slots = n
        else
            slots = Config.DefaultSlots
        end
    end

    return slots
end

local function decodeJSON(val, fallback)
    if val == nil then return fallback end
    local ok, decoded = pcall(json.decode, val)
    if not ok then return fallback end
    return decoded
end

--========================================================
-- Character fetchers
--========================================================

local function fetchQBCharacters(license)
    local rows = MySQL.query.await(
        "SELECT players.citizenid, players.cid, players.charinfo, players.job, players.money, players.metadata, " ..
        "playerskins.model, playerskins.skin " ..
        "FROM players " ..
        "LEFT JOIN playerskins ON players.citizenid = playerskins.citizenid " ..
        "WHERE players.license = ?",
        { license }
    )

    if debug then debug(json.encode(rows)) end

    local characters = {}
    for i = 1, #(rows or {}) do
        local row = rows[i]

        local charinfo = decodeJSON(row.charinfo, {}) or {}
        local metadata = decodeJSON(row.metadata, {}) or {}
        local job      = decodeJSON(row.job, {}) or {}
        local money    = decodeJSON(row.money, {}) or {}

        characters[i] = {
            cid         = row.cid,
            citizenid   = row.citizenid,
            firstname   = charinfo.firstname,
            lastname    = charinfo.lastname,
            birthdate   = charinfo.birthdate,
            nationality = charinfo.nationality,

            hunger = metadata.hunger or 100,
            thirst = metadata.thirst or 100,
            health = metadata.health or 200,

            job   = job.label,
            grade = (job.grade and job.grade.name) or nil,

            bank  = money.bank or 0,

            model = row.model,
            skin  = row.skin,
        }
    end

    return characters
end

local function fetchESXCharacters(license)
    local rows = MySQL.query.await(
        "SELECT identifier, firstname, lastname, dateofbirth, status, job, job_grade, accounts, skin, sex, nationality " ..
        "FROM users WHERE identifier LIKE ?",
        { ("%%%s%%"):format(license) }
    )

    if debuger then debuger(json.encode(rows)) end

    local jobs = ESX.GetJobs()

    local characters = {}

    for i = 1, #(rows or {}) do
        local row = rows[i]

        local cidStr = string.match(row.identifier or "", "char(%d+):")
        local cid = tonumber(cidStr) or 1

        local statusMap = {}
        if row.status then
            local decoded = decodeJSON(row.status, {})
            if type(decoded) == "table" then
                for _, v in pairs(decoded) do
                    if v and v.name then
                        statusMap[v.name] = v.percent
                    end
                end
            end
        end

        local accounts = decodeJSON(row.accounts, {}) or {}
        local skin     = row.skin

        -- Si skin viene como string JSON, decodifica a tabla y preserva el original en row.skin si quieres
        local decodedSkin = nil
        if type(skin) == "string" and skin ~= "" then
            decodedSkin = decodeJSON(skin, nil)
        elseif type(skin) == "table" then
            decodedSkin = skin
        end

        local jobData = jobs[row.job]
        local jobLabel = (jobData and jobData.label) or "unemployed"

        local gradeLabel = "Unknown grade"
        if jobData and jobData.grades and row.job_grade ~= nil then
            local g = jobData.grades[tostring(row.job_grade)]
            if g and g.label then gradeLabel = g.label end
        end

        local nationality = row.nationality
        if not nationality or nationality == "" then
            nationality = "XXXXXX"
        end

        local modelHash

        -- Prioridad de model: Custom.Model(identifier) > skin.model > sexo
        if Custom and Custom.Model then
            local customModel = Custom.Model(row.identifier)
            if customModel then
                modelHash = customModel
            end
        end

        if not modelHash and decodedSkin and decodedSkin.model then
            modelHash = decodedSkin.model
        end

        if not modelHash then
            if row.sex == "m" then
                modelHash = GetHashKey("mp_m_freemode_01")
            else
                modelHash = GetHashKey("mp_f_freemode_01")
            end
        end

        characters[i] = {
            cid         = cid,
            citizenid   = row.identifier,
            firstname   = row.firstname,
            lastname    = row.lastname,
            birthdate   = row.dateofbirth,
            nationality = nationality,

            hunger = statusMap.hunger or 100,
            thirst = statusMap.thirst or 100,
            health = statusMap.health or 200,

            job   = jobLabel,
            grade = gradeLabel,

            bank  = (accounts and accounts.bank) or 0,

            model = modelHash,
            skin  = row.skin, -- conserva tal cual venía (string/JSON), cliente normalmente lo maneja
        }
    end

    return characters
end

--========================================================
-- Instance prevent
--========================================================

RegisterNetEvent("origen_titlemenu:server:InstancePrevent", function()
    local src = source
    SetPlayerRoutingBucket(src, src)
end)

--========================================================
-- SetupTitleMenu
--========================================================

function SetupTitleMenu(src)
    if debuger then
        debuger(("%s ha entrado al menu de personajes"):format(getPlayerNameSafe(src)))
    end

    SetPlayerRoutingBucket(src, src)

    local license = getPlayerLicense(src)
    local characters = {}

    if Config.Framework == "qbcore" then
        characters = fetchQBCharacters(license)
    elseif Config.Framework == "esx" then
        characters = fetchESXCharacters(license)
    end

    local slots = getPlayerSlotsByLicense(license)

    TriggerClientEvent("origen_titlemenu:client:Setup", src, characters, slots)
end

RegisterNetEvent("origen_titlemenu:server:OnPlayerJoined", function()
    SetupTitleMenu(source)
end)

exports("SetupTitleMenu", SetupTitleMenu)

--========================================================
-- SetDimension callback
--========================================================

FW_CreateCallback("SetDimension", function(src, cb, dimension)
    local ped = GetPlayerPed(src)
    local veh = GetVehiclePedIsIn(ped, false)

    SetPlayerRoutingBucket(src, dimension)
    if veh and veh ~= 0 then
        SetEntityRoutingBucket(veh, dimension)
    end

    cb(true)
end)

--========================================================
-- CreateCharacter callback
--========================================================

FW_CreateCallback("origen_titlemenu:server:CreateCharacter", function(src, cb, data)
    if debuger then
        debuger("create", json.encode(data))
        debuger("spawn", " ^1CreateCharacter", "^3Framework:^0 ", Config.Framework, "^3Active 0r_motels:^0 ", Config._Or_Motels, "^3Config Apartaments:^0", Config.Apartment)
    end

    data.name = nil

    -- 0r_motels compat
    if Config._Or_Motels and Config.Apartment == "0r_motels" then
        local apt = exports["0r_motels"]:GetApartment()
        if not apt then
            TriggerClientEvent("0R:Motels:Client:SetPlayerRandomRoom", src)
        end
    end

    -- 0R apartments compat
    if Config.Enable0RApartments then
        TriggerClientEvent("apartments:client:setupSpawnUI", src, {
            cid = data.cid,
            charinfo = data.charinfo,
        }, true, true)
    end

    if Config.Framework == "qbcore" then
        local ok = QBCore.Player.Login(src, false, data)
        if not ok then
            cb(false)
            return
        end

        QBCore.Commands.Refresh(src)

        if debuger then
            debuger("create", ("%s ha creado un nuevo personaje! | qbcore"):format(getPlayerNameSafe(src)))
        end

        local player = FW_GetPlayer(src)

        if Config.EnableStarterItems then
            CreateThread(function()
                while true do
                    local p = Player(src)
                    if p and p.state and p.state.isLoggedIn then break end
                    Wait(1000)
                end
                Wait(1000)
                GiveStarterItems(src)
            end)
        end

        cb(player.PlayerData.citizenid)
        return
    end

    -- ESX
    if Config.Framework == "esx" then
        TriggerEvent("esx:onPlayerJoined", src, ("char%s"):format(data.cid), {
            firstname   = data.charinfo.firstname,
            lastname    = data.charinfo.lastname,
            dateofbirth = data.charinfo.birthdate,
            sex         = (tostring(data.charinfo.gender) == "1") and "f" or "m",
            height      = 0,
            nationality = data.nationality or "XXXXXX",
        })

        TriggerClientEvent("origen:setPlayerData", src, {
            firstName   = data.charinfo.firstname,
            lastName    = data.charinfo.lastname,
            dateOfBirth = data.charinfo.birthdate,
            sex         = (tostring(data.charinfo.gender) == "1") and "f" or "m",
            height      = 0,
            nationality = data.nationality or "XXXXXX",
        })

        if debuger then
            debuger(("%s ha creado un nuevo personaje! | esx"):format(getPlayerNameSafe(src)))
        end

        Citizen.Wait(1000)

        local player = FW_GetPlayer(src)

        -- Mantengo esta parte porque tu recurso parece usar un wrapper tipo QBCore incluso en ESX
        if player and player.Functions and player.Functions.Set then
            player.Functions.Set("firstName",   data.charinfo.firstname)
            player.Functions.Set("lastName",    data.charinfo.lastname)
            player.Functions.Set("dateofbirth", data.charinfo.birthdate)
            player.Functions.Set("sex",         (tostring(data.charinfo.gender) == "1") and "f" or "m")
            player.Functions.Set("height",      0)
            player.Functions.Set("nationality", (data.charinfo.nationality or "XXXXXX"))
        end

        CreateThread(function()
            if Custom and Custom.QueryCreatePlayer then
                Custom.QueryCreatePlayer(src, data, player and player.PlayerData and player.PlayerData.citizenid)
            end

            if Config.ExperimentalVersion then
                local xPlayer = ESX.GetPlayerFromId(src)
                if xPlayer then
                    local identifier = xPlayer.getIdentifier()
                    local sex = nil

                    if data.charinfo.gender == 0 then
                        sex = "m"
                    elseif data.charinfo.gender == 1 then
                        sex = "f"
                    else
                        if debug then debug("GENDER ERROR - SERVER.LUA ExperimentalVersion") end
                    end

                    if sex then
                        MySQL.Async.execute(
                            "UPDATE users SET sex = @sex WHERE identifier = @identifier",
                            { ["@sex"] = sex, ["@identifier"] = identifier },
                            function(affected)
                                if affected > 0 then
                                    if debug then debug(("El sexo del jugador se ha actualizado a: %s"):format(sex)) end
                                else
                                    if debug then debug("No se encontró al jugador en la base de datos.") end
                                end
                            end
                        )
                    end
                else
                    if debug then debug("Jugador no encontrado.") end
                end
            end
        end)

        if Config.EnableStarterItems then
            GiveStarterItems(src)
        end

        cb(player and player.PlayerData and player.PlayerData.citizenid)
        return
    end

    cb(false)
end)

--========================================================
-- ESX playerLoaded handling for pending spawn data
--========================================================

local function HandleESXPlayerLoad(src, xPlayer)
    local spawnData = pendingESXSpawn[src]
    if not spawnData then return end

    pendingESXSpawn[src] = nil

    -- Pull skin (si existe)
    local skinRows = MySQL.query.await("SELECT skin FROM users WHERE identifier=@citizenid", {
        ["@citizenid"] = spawnData.citizenid
    })

    if skinRows and skinRows[1] and skinRows[1].skin then
        spawnData.skin = skinRows[1].skin
    end

    -- Pull identity
    local ident = MySQL.single.await(
        "SELECT `firstname`, `lastname`, `dateofbirth`, `sex`, `height`, `nationality` FROM users WHERE identifier = @identifier",
        { ["@identifier"] = spawnData.citizenid }
    )

    if ident then
        spawnData.firstname   = ident.firstname
        spawnData.lastname    = ident.lastname
        spawnData.dateOfBirth = ident.dateofbirth
        spawnData.sex         = ident.sex
        spawnData.height      = ident.height
        spawnData.nationality = ident.nationality or "XXXXXX"

        if xPlayer then
            xPlayer.setName(("%s %s"):format(spawnData.firstname, spawnData.lastname))
            xPlayer.set("firstName",   spawnData.firstname)
            xPlayer.set("lastName",    spawnData.lastname)
            xPlayer.set("dateofbirth", spawnData.dateOfBirth)
            xPlayer.set("sex",         spawnData.sex)
            xPlayer.set("height",      spawnData.height)
            xPlayer.set("nationality", spawnData.nationality)
        end
    end

    TriggerClientEvent("origen_titlemenu:client:SpawnPlayer", src, spawnData)
end

AddEventHandler("esx:playerLoaded", function(playerId, xPlayer)
    HandleESXPlayerLoad(playerId, xPlayer)
end)

--========================================================
-- SpawnPlayer callback
--========================================================

FW_CreateCallback("origen_titlemenu:server:SpawnPlayer", function(src, cb, data)
    data.name = nil

    if debuger then
        debuger("spawn", "spawn player", json.encode(data))
    end

    local t = data.type

    -- Si NO es un tipo “directo”, entonces requiere flujo de login en servidor
    local needsLoginFlow = not (t == "first_apartment" or t == "esx_spawn" or t == "qb_spawn" or t == "spawn")

    if needsLoginFlow then
        if Config.Framework == "qbcore" then
            local ok = QBCore.Player.Login(src, data.citizenid)
            if ok then
                QBCore.Commands.Refresh(src)
                TriggerClientEvent("origen_titlemenu:client:SpawnPlayer", src, data)
                cb(true)
            else
                cb(false)
            end
            return
        end

        if Config.Framework == "esx" then
            local xPlayer = ESX.GetPlayerFromIdentifier(data.citizenid)
            pendingESXSpawn[src] = data

            if xPlayer == nil then
                local baseId = string.match(data.citizenid or "", "([^:]+):")
                TriggerEvent("esx:onPlayerJoined", src, baseId)
                cb(true)
                return
            end

            HandleESXPlayerLoad(src, xPlayer)
            cb(true)
            return
        end
    end

    -- Tipos “directos”: spawnea en cliente sin login extra
    if debuger then
        debuger("spawn", "spawn by type", tostring(t))
    end

    TriggerClientEvent("origen_titlemenu:client:SpawnPlayer", src, data)
    cb(true)
end)

--========================================================
-- /logout command
--========================================================

FW_CommandsAdd(
    Lang.commands.logout,
    Lang.commands.logout_help,
    {
        { name = "id", help = Lang.commands.playerID }
    },
    false,
    function(src, args)
        local license = nil
        for _, id in ipairs(GetPlayerIdentifiers(src)) do
            if string.find(id, "license:") then
                license = id
                break
            end
        end

        local allow = false
        local cfg = Config.CommandLogOut or {}

        if not cfg.permissions then
            -- sin permisos por grupos -> o es libre, o es allowlist de discord
            if not cfg.discord_allowed then
                allow = true
            else
                local discordId = FW_GetDiscordID(src)
                if discordId and cfg.discord_id then
                    for _, allowedId in ipairs(cfg.discord_id) do
                        if tostring(discordId) == tostring(allowedId) then
                            allow = true
                            break
                        end
                    end
                end
            end
        else
            -- permisos por grupos y/o allowlist de discord
            local group = FW_GetPlayerGroup(src)
            local discordId = FW_GetDiscordID(src)

            if debug then
                debug(("PlayerGroup: %s"):format(tostring(group)))
                debug(("PlayerDiscordID: %s"):format(tostring(discordId)))
            end

            if cfg.group_permissions and #cfg.group_permissions > 0 then
                for _, perm in ipairs(cfg.group_permissions) do
                    if Config.Framework == "esx" then
                        if group == perm then
                            allow = true
                            break
                        end
                    elseif Config.Framework == "qbcore" then
                        if debug then debug("CHECKING RANKS QBCORE") end
                        if QBCore.Functions.HasPermission(src, perm) then
                            if debug then debug("LOGOUT ALLOWED") end
                            allow = true
                            break
                        end
                    end
                end
            end

            if not allow and cfg.discord_allowed and discordId and cfg.discord_id then
                for _, allowedId in ipairs(cfg.discord_id) do
                    if tostring(discordId) == tostring(allowedId) then
                        allow = true
                        break
                    end
                end
            end
        end

        if not allow then
            SendDiscordLog(Logs.Webhooks.logout_command,
                ("Player: %s attempted to use the logout command but did not have the necessary permissions."):format(license or "unknown")
            )
            TriggerClientEvent("origen_titlemenu:Notify", src, Lang.notification.no_perms)
            return
        end

        local targetId
        if Config.Framework == "esx" then
            targetId = tonumber(args.id or args[1])
        else
            targetId = tonumber(args[1])
        end

        local function doLogout(playerSrc, logTargetText)
            TriggerClientEvent("origen_titlemenu:client:Logout", playerSrc)

            if Config.Framework == "qbcore" then
                QBCore.Player.Logout(playerSrc)
                QBCore.Commands.Refresh(playerSrc)
            elseif Config.Framework == "esx" then
                TriggerEvent("esx:playerLogout", playerSrc)
            end

            print(Lang.notification.close_session:format(getPlayerNameSafe(src), getPlayerNameSafe(playerSrc)))

            Wait(1000)
            SetupTitleMenu(playerSrc)

            SendDiscordLog(Logs.Webhooks.logout_command,
                ("Player: %s %s"):format(license or "unknown", logTargetText)
            )
        end

        if targetId then
            local target = FW_GetPlayer(targetId)
            if target then
                doLogout(target.PlayerData.source, ("used the /logout command on player ID: %s"):format(targetId))
            else
                TriggerClientEvent("origen_titlemenu:Notify", src, Lang.notification.not_login)
            end
        else
            doLogout(src, "used the /logout command.")
        end
    end,
    "mod"
)

--========================================================
-- GetOwnedApartment
--========================================================

FW_CreateCallback("origen_titlemenu:GetOwnedApartment", function(src, cb, citizenid)
    if print then
        print(GetInvokingResource())
    end

    local cid = citizenid
    if not cid then
        local p = FW_GetPlayer(src)
        cid = p and p.PlayerData and p.PlayerData.citizenid
    end

    if not cid then
        cb(nil)
        return
    end

    local apt = MySQL.query.await("SELECT * FROM apartments WHERE citizenid=@citizenid", { ["@citizenid"] = cid })
    if citizenid then
        local pos = MySQL.query.await("SELECT position FROM players WHERE citizenid=@citizenid", { ["@citizenid"] = cid })
        if apt and apt[1] then
            cb(apt[1], decodeJSON(pos[1] and pos[1].position, nil))
            return
        end
        cb(nil)
        return
    end

    if apt and apt[1] then
        local p = FW_GetPlayer(src)
        cb(apt[1], p and p.PlayerData and p.PlayerData.position)
        return
    end

    cb(nil)
end)

--========================================================
-- GetLastPlace
--========================================================

FW_CreateCallback("origen_titlemenu:GetLastPlace", function(src, cb, citizenid)
    local last = Custom.GetLastPosition(citizenid)
    cb(last)
end)

--========================================================
-- Identity handling (ESX)
--========================================================

local function SetIdentity(xPlayer, data)
    if debuger then
        debuger(("Seteando identidad a %s | %s"):format(xPlayer.identifier, json.encode(data)))
    end

    xPlayer.setName(("%s %s"):format(data.firstName, data.lastName))
    xPlayer.set("firstName",   data.firstName)
    xPlayer.set("lastName",    data.lastName)
    xPlayer.set("dateofbirth", data.dateOfBirth)
    xPlayer.set("sex",         data.sex)
    xPlayer.set("height",      data.height)
    xPlayer.set("nationality", data.nationality)
end

local function CheckIdentity(xPlayer)
    if debuger then debuger("checkIdentity") end

    MySQL.single("SELECT firstname, lastname, dateofbirth, sex, height, nationality FROM users WHERE identifier = ?",
        { xPlayer.identifier },
        function(row)
            if not row then
                if debuger then
                    debuger(("No se encontraron datos de identidad para %s"):format(xPlayer.identifier))
                end
                return
            end

            if not row.firstname then
                if debuger then
                    debuger(("Se encontraron datos pero no tiene nombre para %s"):format(xPlayer.identifier))
                end
                identityCache[xPlayer.identifier]  = nil
                identityLoaded[xPlayer.identifier] = false
                return
            end

            local data = {
                firstName   = row.firstname,
                lastName    = row.lastname,
                dateOfBirth = row.dateofbirth,
                sex         = row.sex,
                height      = row.height,
                nationality = row.nationality,
            }

            identityCache[xPlayer.identifier]  = data
            identityLoaded[xPlayer.identifier] = true

            SetIdentity(xPlayer, data)
        end
    )
end

AddEventHandler("esx:playerLoaded", function(playerId, xPlayer)
    CheckIdentity(xPlayer)
end)

--========================================================
-- Logs webhooks check thread
--========================================================

Citizen.CreateThread(function()
    if not Logs.Checks then return end

    for name, enabled in pairs(Logs.Enabled) do
        if enabled then
            local wh = Logs.Webhooks[name]
            if wh == "" then
                while true do
                    Wait(Logs.TimeCheck)
                    print("[^4Origen Titlemenu]^0", ("Error: El Webhook para %s está vacío."):format(name))
                    print("[^4Origen Titlemenu]^0", "Vaya a la carpeta customs/server/logs.lua y configurelo")
                end
            end
        end
    end
end)

--========================================================
-- GetPlayerHouses
--========================================================

FW_CreateCallback("origen_titlemenu:server:GetPlayerHouses", function(src, cb, citizenid)
    local result = {}

    local owned = exports.origen_housing:getOwnedHouses(citizenid) or {}
    for _, houseId in ipairs(owned) do
        local house = exports.origen_housing:getHouse(houseId)
        if house then
            result[#result + 1] = {
                id     = houseId,
                coordX = house.positions.entry.x,
                coordY = house.positions.entry.y,
                label  = house.name,
                type   = "house",
            }
        end
    end

    cb(result)
end)

