-- Framework bootstrap (QBCore / ESX)
Config = Config or {}

if Config.Framework == "qbcore" then
    QBCore = exports["qb-core"]:GetCoreObject()
elseif Config.Framework == "esx" then
    -- Compatible con ESX “new”
    ESX = exports["es_extended"]:getSharedObject()
end

-- Bridge: TriggerCallback (QBCore/ESX)
function FW_TriggerCallback(...)
    if Config.Framework == "qbcore" then
        return QBCore.Functions.TriggerCallback(...)
    elseif Config.Framework == "esx" then
        return ESX.TriggerServerCallback(...)
    end
end

-- Bridge: GetPlayerData (QBCore/ESX)
function FW_GetPlayerData()
    if Config.Framework == "qbcore" then
        return QBCore.Functions.GetPlayerData()
    end

    if Config.Framework ~= "esx" then
        return nil
    end

    -- Permite override externo si existe
    if Custom and type(Custom.GetPlayerData) == "function" then
        return Custom.GetPlayerData()
    end

    local esxData = ESX.GetPlayerData()
    if not esxData then return nil end

    local playerData = {
        citizenid = esxData.identifier,
        items = esxData.inventory,
        metadata = esxData.metadata,
        position = esxData.coords,
    }

    -- Map job (estilo “qb-like”)
    if esxData.job then
        local job = esxData.job

        local onDuty = false
        if GetResourceState("origen_police") == "started" then
            local ok, result = pcall(function()
                return exports.origen_police:GetPoliceDuty()
            end)
            if ok and result then
                onDuty = true
            end
        end

        playerData.job = {
            name = job.name,
            label = job.label,
            grade = {
                level = job.grade,
                name = job.grade_label,
            },
            isboss = (job.grade_name == "boss"),
            onduty = onDuty,
        }
    else
        playerData.job = false
    end

    -- Map charinfo (placeholders conservados)
    playerData.charinfo = {
        firstname = esxData.firstName,
        lastname = esxData.lastName,
        account = "XXXXXXXXX",
        birthdate = esxData.dateofbirth,
        nationality = "XXXXXXXXX",
        gender = (esxData.sex == "m") and 0 or 1, -- 0=male, 1=female (como el decompilado)
    }

    return playerData
end

-- NUI Debug flag
RegisterNUICallback("GetDebug", function(_, cb)
    cb(Config.Debug)
end)
