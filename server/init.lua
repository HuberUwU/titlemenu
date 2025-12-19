--========================================================
-- Framework bootstrap (QBCore / ESX) + Wrappers
--========================================================

local Framework = Config.Framework

if Framework == "qbcore" then
    QBCore = exports["qb-core"]:GetCoreObject()
elseif Framework == "esx" then
    ESX = exports.es_extended:getSharedObject()
end

--========================================================
-- FW_CreateCallback
--   QBCore: QBCore.Functions.CreateCallback(name, cb)
--   ESX:    ESX.RegisterServerCallback(name, cb)
--========================================================
function FW_CreateCallback(name, cb)
    if Framework == "qbcore" then
        QBCore.Functions.CreateCallback(name, cb)
    elseif Framework == "esx" then
        ESX.RegisterServerCallback(name, cb)
    end
end

--========================================================
-- ESX -> "QBCore-like" player wrapper
--========================================================
local function ESXPlayerToQBLike(xPlayer)
    if debuger then debuger(xPlayer) end
    if not xPlayer then return nil end

    local phone = GetCharInfoPhone(xPlayer.identifier)

    local wrapper = {
        Functions = {},
        PlayerData = {}
    }

    -- Mimic QBCore: player.Functions.Set(key, value)
    function wrapper.Functions.Set(key, value)
        xPlayer.set(key, value)
    end

    -- Mimic QBCore: player.Functions.AddItem(item, amount, slot, metadata)
    function wrapper.Functions.AddItem(item, amount, slot, metadata)
        if Config.Inventory == "ox_inventory" then
            -- ox_inventory: AddItem(source, item, count, metadata?, slot?)
            exports.ox_inventory:AddItem(xPlayer.source, item, amount, metadata, slot)
            return
        end

        if debuger then
            debuger("items", "Adding item to ", item, amount, slot, metadata)
        end

        -- ESX: addInventoryItem(item, count, metadata?, slot?)
        xPlayer.addInventoryItem(item, amount, metadata, slot)
    end

    -- Si existe Custom.GetPlayerData(xPlayer), úsalo como PlayerData (prioridad)
    if Custom and Custom.GetPlayerData then
        local customData = Custom.GetPlayerData(xPlayer)
        if customData then
            wrapper.PlayerData = customData
            return wrapper
        end
    end

    -- Construcción de PlayerData con campos estilo QBCore
    local license = "unknown"
    if ESX and ESX.GetIdentifier then
        license = ESX.GetIdentifier(xPlayer.source, "license") or license
    elseif xPlayer.identifier then
        license = xPlayer.identifier
    end

    local firstName = xPlayer.get("firstName")
    local lastName  = xPlayer.get("lastName")
    local dob       = xPlayer.get("dateofbirth")
    local nationality = xPlayer.get("nationality") or "XXXXXXXXX"

    local sex = xPlayer.get("sex")
    local gender = (sex == "m") and 0 or 1

    local job = xPlayer.job or {}
    local gradeLevel = job.grade
    local gradeLabel = job.grade_label
    local gradeName  = job.grade_name

    wrapper.PlayerData = {
        citizenid = xPlayer.identifier,
        license   = license,

        charinfo = {
            firstname   = firstName,
            lastname    = lastName,
            phone       = phone,
            account     = "XXXXXXXXX",
            birthdate   = dob,
            nationality = nationality,
            gender      = gender,
        },

        job = {
            name   = job.name,
            label  = job.label,
            grade  = {
                level = gradeLevel,
                label = gradeLabel,
                name  = gradeLabel, -- mantengo comportamiento del decompilado
            },
            isboss = (gradeName == "boss"),
        },

        metadata = xPlayer.metadata,
        source   = xPlayer.source,
        position = xPlayer.coords,
    }

    return wrapper
end

INTERNAL_QBCORE_PLAYER_TO_ESX_PLAYER = ESXPlayerToQBLike

--========================================================
-- FW_GetPlayer
--========================================================
function FW_GetPlayer(source)
    if Framework == "qbcore" then
        return QBCore.Functions.GetPlayer(source)
    elseif Framework == "esx" then
        local xPlayer = ESX.GetPlayerFromId(source)
        return ESXPlayerToQBLike(xPlayer)
    end
end

--========================================================
-- FW_GetPlayerFromCitizenid
--========================================================
function FW_GetPlayerFromCitizenid(citizenid)
    if Framework == "qbcore" then
        return QBCore.Functions.GetPlayerByCitizenId(citizenid)
    elseif Framework == "esx" then
        if debuger then debuger("citizenid", citizenid) end
        local xPlayer = ESX.GetPlayerFromIdentifier(citizenid)
        return ESXPlayerToQBLike(xPlayer)
    end
end

--========================================================
-- FW_CreateUseableItem
--========================================================
function FW_CreateUseableItem(itemName, cb)
    if Framework == "qbcore" then
        QBCore.Functions.CreateUseableItem(itemName, cb)
    elseif Framework == "esx" then
        ESX.RegisterUsableItem(itemName, cb)
    end
end

--========================================================
-- FW_CommandsAdd
--   QBCore: QBCore.Commands.Add(...)
--   ESX:    ESX.RegisterCommand(...)
--========================================================
function FW_CommandsAdd(commandName, helpText, arguments, restricted, handler, group, ...)
    if Framework == "qbcore" then
        QBCore.Commands.Add(commandName, helpText, arguments, restricted, handler, group, ...)
        return
    end

    if Framework ~= "esx" then return end

    -- ESX.RegisterCommand callback: function(xPlayer, args, showError)
    local function esxCommandHandler(xPlayer, args, raw)
        if not xPlayer then
            print("^1[ERROR]:^3 If not Xplayer.source^0 Please log in first.")
            return
        end
        handler(xPlayer.source, args, raw)
    end

    -- Normaliza estructura de args para ESX (mantiene la intención del decompilado)
    for i = 1, #(arguments or {}) do
        arguments[i].type = "any"
        arguments[i].help = arguments[i].label
    end

    ESX.RegisterCommand(
        commandName,
        group or "user",
        esxCommandHandler,
        false,
        { help = helpText, arguments = arguments }
    )
end

--========================================================
-- FW_GetIdentifier
--========================================================
function FW_GetIdentifier(source, idType)
    if Framework == "qbcore" then
        return QBCore.Functions.GetIdentifier(source, idType)
    elseif Framework == "esx" then
        return ESX.GetIdentifier(source, idType)
    end
end

--========================================================
-- FW_GetPlayerGroup
--========================================================
function FW_GetPlayerGroup(source)
    if Framework == "qbcore" then
        return false
    elseif Framework == "esx" then
        local xPlayer = ESX.GetPlayerFromId(source)
        return xPlayer and xPlayer.getGroup and xPlayer.getGroup() or false
    end
end

--========================================================
-- FW_GetDiscordID
--========================================================
function FW_GetDiscordID(source)
    for _, id in ipairs(GetPlayerIdentifiers(source)) do
        if string.match(id, "discord:") then
            return (string.gsub(id, "discord:", ""))
        end
    end
    return nil
end

--========================================================
-- FW_GetPlayerProv (mantengo tal cual la intención)
--========================================================
function FW_GetPlayerProv(source)
    if Framework == "qbcore" then
        return QBCore.Functions.GetPlayer(source)
    elseif Framework == "esx" then
        return ESX.GetPlayerFromId(source)
    end
end

--========================================================
-- Motels
--========================================================
Motels = {}

FW_CreateCallback("origen_titlemenu:server:GetMotels", function(source, cb)
    cb(Motels)
end)

CreateThread(function()
    local function isStarted(resName)
        local state = GetResourceState(resName) or ""
        return state:match("start") ~= nil -- "starting" / "started"
    end

    local qbApartmentsStarted = isStarted("qb-apartments")
    local orMotelsStarted     = isStarted("0r_motels")

    if qbApartmentsStarted and orMotelsStarted then
        print("^1[origen_titlemenu]^3Error: ^0qb-apartments and 0r_motels can't be started at the same time")
        return
    end

    if not Config.DisableQBApartment and not qbApartmentsStarted and Framework == "qbcore" then
        print("^1[origen_titlemenu]^3Error: ^0qb-apartments is not started")
    end

    if Config._Or_Motels then
        if not orMotelsStarted then
            print("^1[origen_titlemenu]^3Error: ^0r_motels is not started")
            return
        end

        -- Nota: table `0r_motels` requiere backticks si el nombre empieza con número
        local query = "SELECT coords, name, mcode FROM `0r_motels` WHERE apartment > 0"

        local rows
        if MySQL and MySQL.query and MySQL.query.await then
            rows = MySQL.query.await(query)
        elseif MySQL and MySQL.Sync and MySQL.Sync.fetchAll then
            rows = MySQL.Sync.fetchAll(query)
        else
            rows = {}
        end

        if debuger then
            debuger("motels", ("^1[origen_titlemenu]^3Info: ^0%s motels loaded"):format(#rows))
            debuger("motels", json.encode(rows))
        end

        Motels = rows
    end
end)

