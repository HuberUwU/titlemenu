
local cinematicCam = nil
local cinematicThreadRunning = false
local lastCinematicIndex = 0

local function hasCinematicCoords()
    return Config
        and type(Config.CinematicCoords) == "table"
        and #Config.CinematicCoords > 0
end

local function pickNewCinematicIndex()
    local total = #Config.CinematicCoords
    if total <= 1 then
        return 1
    end

    local idx = math.random(1, total)
    while idx == lastCinematicIndex do
        idx = math.random(1, total)
        Citizen.Wait(0)
    end

    lastCinematicIndex = idx
    return idx
end

function DoCinematicCam()
    if not cinematicCam or not hasCinematicCoords() then
        return
    end

    local index = pickNewCinematicIndex()
    local entry = Config.CinematicCoords[index]
    if not entry or not entry.from or not entry.to or not entry.look then
        return
    end

    -- Posición inicial y objetivo de la cámara
    SetCamCoord(cinematicCam, entry.from)
    PointCamAtCoord(cinematicCam, entry.look.x, entry.look.y, entry.look.z)

    DoScreenFadeIn(500)

    local duration = tonumber(entry.speed) or 4000
    SetCamParams(
        cinematicCam,
        entry.to,
        0.0, 0.0, 0.0,
        GetGameplayCamFov(),
        duration,
        0, 0, 2
    )

    -- Esperar casi toda la transición (con margen para el fade out)
    local waitTime = math.max(duration - 1100, 0)
    local startTime = GetGameTimer()

    while cinematicCam and (GetGameTimer() - startTime) < waitTime do
        Citizen.Wait(10)
    end

    if cinematicCam then
        DoScreenFadeOut(500)
    end
end

function StartCinematicCam()
    if cinematicThreadRunning then
        return
    end

    if not hasCinematicCoords() then
        return
    end

    cinematicThreadRunning = true

    Citizen.CreateThread(function()
        DoScreenFadeOut(500)
        Citizen.Wait(1000)

        cinematicCam = CreateCamWithParams(
            "DEFAULT_SCRIPTED_CAMERA",
            0.0, 0.0, 0.0,
            0.0, 0.0, 0.0,
            GetGameplayCamFov()
        )

        SetCamActive(cinematicCam, true)
        RenderScriptCams(true, false, 0, true, false)

        -- Ejecuta secuencias cinemáticas mientras la cam exista
        while cinematicCam do
            DoCinematicCam()
            Citizen.Wait(1000)
        end

        cinematicThreadRunning = false
    end)
end

function StopCinematicCam()
    if not cinematicCam then
        return
    end

    DoScreenFadeOut(500)
    Citizen.Wait(1000)

    -- Regresar el foco al jugador y limpiar cámara
    SetFocusEntity(PlayerPedId())
    RenderScriptCams(false, false, 0, true, false)

    DestroyCam(cinematicCam, false)
    cinematicCam = nil

    ClearFocus()
    DoScreenFadeIn(500)
end

RegisterNUICallback("StartCinematicCam", function(_, cb)
    StartCinematicCam()
    cb(true)
end)

RegisterNUICallback("StopCinematicCam", function(_, cb)
    StopCinematicCam()
    cb(true)
end)

