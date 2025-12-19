-- Cinematic/Creation Peds + Camera selector (clean)

spawned = spawned or {} -- [spawnIndex] = pedEntity
local cinCam = nil

local function dbg(...)
    if debuger then
        debuger(...)
    end
end

local function resolveModelHash(model)
    if model == nil then return nil end

    if type(model) == "number" then
        return model
    end

    local asNumber = tonumber(model)
    if asNumber then
        return asNumber
    end

    return GetHashKey(model)
end

local function ensureModelLoaded(modelHash)
    if not modelHash then return false end

    if not HasModelLoaded(modelHash) then
        RequestModel(modelHash)
    end

    while not HasModelLoaded(modelHash) do
        Citizen.Wait(10)
    end

    return true
end

local function loadAnimDict(dict)
    if not dict or dict == "" then return false end
    if HasAnimDictLoaded(dict) then return true end

    RequestAnimDict(dict)
    while not HasAnimDictLoaded(dict) do
        dbg("peds", "^1 cargando animacion ...")
        Citizen.Wait(0)
    end

    return true
end

local function pickSpawnIndex()
    local spawns = Config and Config.CinematicSpawns or {}
    local total = #spawns
    if total <= 0 then return nil end

    -- Build a list of free indices (or indices whose ped no longer exists)
    local free = {}
    for i = 1, total do
        local ped = spawned[i]
        if not ped or not DoesEntityExist(ped) then
            free[#free + 1] = i
        end
    end

    -- If none free, reuse a random one (delete old ped to avoid leaks)
    if #free == 0 then
        local idx = math.random(1, total)
        local oldPed = spawned[idx]
        if oldPed and DoesEntityExist(oldPed) then
            dbg("peds", "^1Deleting ped (reuse slot)^0", oldPed, "slot", idx)
            DeletePed(oldPed)
        end
        spawned[idx] = nil
        return idx
    end

    return free[math.random(1, #free)]
end

local function applySpawnBehavior(ped, spawnData)
    if not ped or not DoesEntityExist(ped) or not spawnData then return end

    -- Anim takes priority over scenario (as original)
    if spawnData.anim and spawnData.anim.dict and spawnData.anim.anim then
        loadAnimDict(spawnData.anim.dict)

        local flags = (spawnData.anim.legs and 49) or 1
        TaskPlayAnim(
            ped,
            spawnData.anim.dict,
            spawnData.anim.anim,
            1.5, 1.5,
            -1,
            flags,
            0.0,
            false, false, false
        )
        return
    end

    if spawnData.scenario and spawnData.scenario ~= "" then
        TaskStartScenarioInPlace(ped, spawnData.scenario, 0, true)
    end
end

local function maybeApplySkin(ped, modelHash, skinData)
    if not skinData then return end

    dbg("peds", "^3Set skin...:^0", ped, skinData)

    -- Some appearance systems expect skinData.model to be present
    if Config and (Config.ClothSystem == "illenium-appearance" or Config.ClothSystem == "codem-appearance") then
        skinData.model = modelHash
    end

    if SetSkin then
        SetSkin(ped, skinData)
        dbg("peds", "^2skin set:^0", ped)
    end
end

function SetupPeds(model, skinData)
    dbg("peds", "^3recibed", model, type(model))

    local modelHash = resolveModelHash(model)
    dbg("peds", "^2out", modelHash, type(modelHash))

    if not ensureModelLoaded(modelHash) then
        dbg("peds", "^1ERROR:^0 invalid model", model)
        return nil
    end

    local spawnIndex = pickSpawnIndex()
    local spawnData = (Config and Config.CinematicSpawns and Config.CinematicSpawns[spawnIndex]) or nil
    if not spawnIndex or not spawnData or not spawnData.coords then
        dbg("peds", "^1ERROR:^0 no CinematicSpawns available")
        return nil
    end

    local c = spawnData.coords
    dbg("peds", "^3Spawning ped with model:^0", modelHash, "slot", spawnIndex)
    dbg("peds", "^3| in coords:^0", c)

    local ped = CreatePed(4, modelHash, c.x, c.y, c.z, c.w, false, true)

    SetEntityHeading(ped, c.w)
    FreezeEntityPosition(ped, true)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedConfigFlag(ped, 79, true)

    spawned[spawnIndex] = ped
    dbg("peds", "^3| ped number:^0", ped)

    applySpawnBehavior(ped, spawnData)
    maybeApplySkin(ped, modelHash, skinData)

    SetModelAsNoLongerNeeded(modelHash)

    dbg("peds", "^2 return Ped:^0", ped)
    return ped
end

function SelectCharacter(ped, zOffset)
    dbg("^3| in ped number:^0", ped)

    if StopSpawnCamera then
        StopSpawnCamera()
    end

    if cinCam then
        UnselectCharacter()
    end

    local offset = zOffset or 0.0

    -- If no zOffset provided, try to infer from the spawn slot
    if zOffset == nil and Config and Config.CinematicSpawns then
        for i = 1, #Config.CinematicSpawns do
            if spawned[i] == ped then
                local s = Config.CinematicSpawns[i]
                if s and s.zoff then
                    offset = s.zoff
                end
                break
            end
        end
    end

    local pedCoords = GetEntityCoords(ped, true)
    local fx = GetEntityForwardX(ped) * 1.3
    local fy = GetEntityForwardY(ped) * 1.3

    local camX = pedCoords.x + fx
    local camY = pedCoords.y + fy
    local camZ = pedCoords.z + offset

    local pedRot = GetEntityRotation(ped, 2)
    local camRot = vector3(pedRot.x + 0.0, pedRot.y + 0.0, pedRot.z + 181.0)

    cinCam = CreateCamWithParams(
        "DEFAULT_SCRIPTED_CAMERA",
        camX, camY, camZ,
        camRot.x, camRot.y, camRot.z,
        GetGameplayCamFov(),
        false, 0
    )

    SetCamActive(cinCam, true)
    RenderScriptCams(true, false, 0, true, false)
    DoScreenFadeIn(500)
end

function UnselectCharacter()
    if not cinCam then return end

    DoScreenFadeOut(500)
    Citizen.Wait(1000)

    RenderScriptCams(false, false, 0, true, false)
    DestroyCam(cinCam, false)
    cinCam = nil
end

function SpawnCreationPed(model)
    local modelHash = resolveModelHash(model)
    if not ensureModelLoaded(modelHash) then
        return nil
    end

    local c = Config and Config.CreationCoords
    if not c then
        dbg("peds", "^1ERROR:^0 Config.CreationCoords missing")
        return nil
    end

    local ped = CreatePed(4, modelHash, c.x, c.y, c.z, c.w, false, true)

    FreezeEntityPosition(ped, false)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    TaskStartScenarioInPlace(ped, "WORLD_HUMAN_STAND_MOBILE", 0, true)

    SetModelAsNoLongerNeeded(modelHash)
    return ped
end

AddEventHandler("onResourceStop", function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end

    UnselectCharacter()

    for idx, ped in pairs(spawned) do
        if ped and DoesEntityExist(ped) then
            dbg("peds", "^1Deleting ped^0", ped, "slot", idx)
            DeletePed(ped)
        end
        spawned[idx] = nil
    end
end)

