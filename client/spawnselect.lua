-- Spawn camera handler (nil = not created)
local spawnCamHandle = nil

local function cinematicDisabled()
    return Config and Config.SkySpawnCinematicDisable == true
end

local function unpackVec3(v)
    -- Supports vector3, {x=,y=,z=} and {x,y,z}
    if type(v) == "vector3" then
        return v.x, v.y, v.z
    end

    if type(v) == "table" then
        local x = v.x or v[1] or 0.0
        local y = v.y or v[2] or 0.0
        local z = v.z or v[3] or 0.0
        return x, y, z
    end

    return 0.0, 0.0, 0.0
end

local function safeCall(fnName, ...)
    local fn = _G[fnName]
    if type(fn) == "function" then
        return fn(...)
    end
end

-- Creates and activates the scripted spawn camera (once)
function SpawnCamera()
    if cinematicDisabled() then return end
    if spawnCamHandle ~= nil then return end

    DoScreenFadeOut(500)
    Citizen.Wait(750)

    safeCall("UnselectCharacter")
    safeCall("StopCinematicCam")

    local camCfg = Config and Config.SpawnCam
    if not camCfg or not camCfg.coords or not camCfg.rot then
        -- Fail-safe: don’t keep the player in a black screen if config is missing
        DoScreenFadeIn(500)
        return
    end

    local x, y, z = unpackVec3(camCfg.coords)
    local rx, ry, rz = unpackVec3(camCfg.rot)
    local fov = GetGameplayCamFov()

    spawnCamHandle = CreateCamWithParams(
        "DEFAULT_SCRIPTED_CAMERA",
        x, y, z,
        rx, ry, rz,
        fov,
        false, 0
    )

    SetCamActive(spawnCamHandle, true)
    RenderScriptCams(true, false, 0, true, false)

    Citizen.Wait(100)
    DoScreenFadeIn(500)
end

-- Moves the spawn camera above a selected XY position (Z fixed), with shake
function SelectCoords(x, y)
    if not spawnCamHandle then return end

    SetCamParams(
        spawnCamHandle,
        x, y, 800.01,        -- Position (Z fixed for top-down view)
        -90.0, 0.0, 0.0,      -- Rotation (looking down)
        GetGameplayCamFov(),
        1500,                -- Duration
        0, 0, 2
    )

    ShakeCam(spawnCamHandle, "HAND_SHAKE", 2.0)
end

-- Stops/destroys the spawn camera
-- smooth = true  -> cinematic transition out
-- smooth = false -> hard stop with fade out
function StopSpawnCamera(smooth)
    if cinematicDisabled() then return end
    if not spawnCamHandle then return end

    if smooth then
        if Config and Config.ExperimentalVersion then
            safeCall("NewLoadSceneStop")
            if type(debug) == "function" then
                debug("EXPERIMENTAL VERSION IN SPAWNSELECT.LUA ENABLED")
            end
        end

        RenderScriptCams(false, true, 2000, true, false)
        Citizen.Wait(2000)
        DestroyCam(spawnCamHandle, false)
        spawnCamHandle = nil
        return
    end

    DoScreenFadeOut(500)
    Citizen.Wait(1000)

    RenderScriptCams(false, false, 0, true, false)
    DestroyCam(spawnCamHandle, false)
    spawnCamHandle = nil
end

-- Await helper: uses promise if available, otherwise falls back to a tight loop
local function await(fn)
    if promise and Citizen and Citizen.Await then
        local p = promise.new()
        fn(function(...)
            p:resolve({ ... })
        end)
        local results = Citizen.Await(p)
        return table.unpack(results)
    end

    local done, results = false, nil
    fn(function(...)
        results = { ... }
        done = true
    end)

    while not done do
        Citizen.Wait(0)
    end

    return table.unpack(results)
end

-- Returns: ownedApartment (or false), Apartments.Locations table (or {}), apartmentType
function GetMyApartments(targetId)
    if not QBCore or not QBCore.Functions or not QBCore.Functions.TriggerCallback then
        return false, (Apartments and Apartments.Locations) or {}, nil
    end

    local ownedApartment, apartmentType = await(function(cb)
        QBCore.Functions.TriggerCallback("origen_titlemenu:GetOwnedApartment", cb, targetId)
    end)

    if ownedApartment == nil then ownedApartment = false end
    local locations = (Apartments and Apartments.Locations) or {}

    return ownedApartment, locations, apartmentType
end
