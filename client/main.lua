Config = Config or {}

-- =========================================================
-- State / cache
-- =========================================================
local nuiReady = false
local spawnFinished = false

local cachedCharacters = {}
local creationPed = nil
local setupPayload = nil

local hiddenPlayerPed = nil

-- =========================================================
-- Helpers
-- =========================================================
local function isResourceStarted(resource)
    local state = GetResourceState(resource)
    return state == "starting" or state == "started"
end

local function safeDecodeJson(value)
    if type(value) ~= "string" then return value end
    local ok, decoded = pcall(json.decode, value)
    if ok then return decoded end
    return value
end

local function loadModel(model)
    local hash = model
    if type(model) == "string" then
        hash = GetHashKey(model)
    end

    if not HasModelLoaded(hash) then
        RequestModel(hash)
        while not HasModelLoaded(hash) do
            Wait(0)
            RequestModel(hash)
        end
    end
    return hash
end

local function ensureVisibleAndUnfrozen()
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, false)
    SetEntityVisible(ped, true, false)
end

local function setPlayerAt(coords, heading)
    local ped = PlayerPedId()
    SetEntityCoords(ped, coords.x, coords.y, coords.z, false, false, false, false)
    if heading ~= nil then
        SetEntityHeading(ped, heading)
    end
    ensureVisibleAndUnfrozen()
end

-- =========================================================
-- Boot thread: waits for NUI "Ready", then waits for spawn end
-- =========================================================
CreateThread(function()
    TriggerServerEvent("origen_titlemenu:server:InstancePrevent")

    while not nuiReady do
        Wait(100)
    end

    DoScreenFadeOut(0)

    TriggerEvent("origen_titlemenu:client:OnPlayerJoined")
    TriggerServerEvent("origen_titlemenu:server:OnPlayerJoined")

    -- Preload scene at creation coords
    if Config.CreationCoords then
        NewLoadSceneStartSphere(
            Config.CreationCoords.x,
            Config.CreationCoords.y,
            Config.CreationCoords.z,
            1000.0,
            0
        )
    end

    -- Hide radar until spawn is finished
    while not spawnFinished do
        Wait(500)
        DisplayRadar(false)
    end

    DisplayRadar(true)
end)

-- =========================================================
-- NUI callbacks
-- =========================================================
RegisterNUICallback("Nuitranslate", function(_, cb)
    cb(Lang and Lang.nui or {})
end)

RegisterNUICallback("Ready", function(_, cb)
    cb(not nuiReady)
    nuiReady = true

    ShutdownLoadingScreen()
    ShutdownLoadingScreenNui()

    -- ESX uses this on some servers; harmless if ESX doesn't exist
    TriggerEvent("esx:loadingScreenOff")
end)

-- NUI sometimes asks again if it "timed out"
RegisterNUICallback("WaitingCMenuExceded", function(_, cb)
    cb(setupPayload)
end)

-- =========================================================
-- Setup event (receives character cache + slots)
-- =========================================================
RegisterNetEvent("origen_titlemenu:client:Setup", function(characters, slots)
    SetNuiFocus(true, true)
    StartAudioScene("DLC_MPHEIST_TRANSITION_TO_APT_FADE_IN_RADIO_SCENE")

    hiddenPlayerPed = PlayerPedId()

    -- Move player away and hide it
    if Config.HiddenCoords and Config.HiddenCoords.xyz then
        SetEntityCoords(hiddenPlayerPed, Config.HiddenCoords.xyz)
    end
    SetEntityVisible(hiddenPlayerPed, false, false)

    cachedCharacters = characters or {}

    if debuger then
        debuger("load", #cachedCharacters)
    end

    -- Build preview NPCs async (1 thread per character like original)
    for i = 1, #cachedCharacters do
        CreateThread(function()
            local char = cachedCharacters[i]
            if not char then return end

            if debuger then
                debuger("load", "^3 loading cached characters:^0", i)
            end

            local skin = safeDecodeJson(char.skin)
            local model = char.model

            if debuger then
                debuger("load", "^1LOAD SETUP PED^0", model, type(skin))
            end

            -- SetupPeds(model, skinTable) must exist in your resource
            local npc = SetupPeds(model, skin)
            char.npc = npc

            if debuger then
                debuger("load", "^2SETUP PED^0", npc)
            end

            -- Update mugshot preview (must exist in your resource)
            char.mugshot = UpdateMugShot(npc, true)

            -- Free memory
            char.skin = nil

            -- Optional: apply rcore clothing skin to preview npc
            if Config.ClothSystem == "rcore_clothing" and exports and exports.rcore_clothing and char.citizenid and npc then
                local rcoreSkin = exports.rcore_clothing:getSkinByIdentifier(char.citizenid)
                exports.rcore_clothing:setPedSkin(npc, rcoreSkin)
                if debug then
                    debug("The rcore_clothing style was applied to the preview npcs.")
                end
            end
        end)
    end

    setupPayload = { characters = characters, slots = slots }

    Wait(2000)

    SendNUIMessage({
        action = "setup",
        characters = cachedCharacters,
        slots = slots
    })
end)

-- =========================================================
-- Character selection
-- =========================================================
RegisterNUICallback("SelectCharacter", function(data, cb)
    StopCinematicCam()

    local citizenid = data and data.citizenid
    if citizenid then
        for i = 1, #cachedCharacters do
            local char = cachedCharacters[i]
            if char and char.citizenid == citizenid then
                if debuger then
                    debuger("^5select character^0", json.encode(char))
                end
                SelectCharacter(char.npc)
                break
            end
        end
    end

    if creationPed then
        DeleteEntity(creationPed)
        creationPed = nil
    end

    cb(true)
end)

RegisterNUICallback("UnselectCharacter", function(_, cb)
    UnselectCharacter()

    if creationPed then
        DeleteEntity(creationPed)
        creationPed = nil
    end

    StartCinematicCam()
    cb(true)
end)

-- =========================================================
-- Spawns list
-- =========================================================
RegisterNUICallback("GetSpawns", function(data, cb)
    if debuger then
        debuger(
            "spawn",
            "^1[origen_titlemenu]^0 GetSpawns",
            "^3Framework:^0 ", Config.Framework,
            "^3Active 0r_motels:^0 ", Config._Or_Motels,
            "^3Config Apartments:^0", Config.Apartment
        )
    end

    local spawns = {}
    local hasApartment = false

    FW_TriggerCallback("origen_titlemenu:GetLastPlace", function(lastPlace)
        -- qb-apartments options (only when enabled and configured)
        if not Config.DisableQBApartment and Config.Apartment == "qb-apartments" then
            local myApartment, apartmentLocations = GetMyApartments(data.citizenid)

            if myApartment and Config.QBApartmentSpawns and apartmentLocations and apartmentLocations[myApartment.type] then
                local enter = apartmentLocations[myApartment.type].coords.enter
                table.insert(spawns, {
                    id = myApartment.name,
                    apartmentType = myApartment.type,
                    coordX = enter.x,
                    coordY = enter.y,
                    label = myApartment.label,
                    type = "apartment",
                })
                hasApartment = true

            elseif not lastPlace and apartmentLocations then
                -- First time: show available starter apartments
                for _, apt in pairs(apartmentLocations) do
                    local enter = apt.coords.enter
                    table.insert(spawns, {
                        id = apt.name,
                        coordX = enter.x,
                        coordY = enter.y,
                        label = apt.label,
                        type = "first_apartment",
                    })
                end
                hasApartment = true
            end
        end

        -- Last location option
        if lastPlace then
            table.insert(spawns, {
                id = "lastplace",
                coordX = lastPlace.x,
                coordY = lastPlace.y,
                label = (Lang and Lang.general and Lang.general.lastLocation) or "Last location",
                type = "lastplace",
            })
        end

        -- Custom locations
        if Config.Locations then
            for id, loc in pairs(Config.Locations) do
                table.insert(spawns, {
                    id = tostring(id):lower(),
                    coordX = loc.coords.x,
                    coordY = loc.coords.y,
                    label = loc.label,
                    type = "custom_place",
                })
            end
        end

        -- Origen Housing houses
        if Config.EnableOrigenHousing and isResourceStarted("origen_housing") then
            local waiting = true
            FW_TriggerCallback("origen_titlemenu:server:GetPlayerHouses", function(houses)
                if houses then
                    for _, house in pairs(houses) do
                        table.insert(spawns, house)
                    end
                end
                waiting = false
            end, data.citizenid)

            while waiting do
                Wait(100)
            end
        end

        -- 0r_motels fallback if no lastPlace (matches original intention)
        if not lastPlace and Config._Or_Motels and Config.Apartment == "0r_motels" and isResourceStarted("0r_motels") then
            local hasMotelsApt = exports["0r_motels"]:GetApartment()
            if hasMotelsApt then
                table.insert(spawns, {
                    id = "Or_motels",
                    coordX = Config.DefaultSpawn.x,
                    coordY = Config.DefaultSpawn.y,
                    label = (Lang and Lang.general and Lang.general.createCharacter_Motel) or "Motel",
                    type = "first_apartment",
                })
                hasApartment = true
            else
                table.insert(spawns, {
                    id = "spawn",
                    coordX = Config.DefaultSpawn.x,
                    coordY = Config.DefaultSpawn.y,
                    label = (Lang and Lang.general and Lang.general.createCharacter) or "Spawn",
                    type = "spawn",
                })
            end
        end

        -- Default spawn option if configured as default and no lastPlace
        if not lastPlace and Config.Apartment == "default" then
            table.insert(spawns, {
                id = "spawn",
                coordX = Config.DefaultSpawn.x,
                coordY = Config.DefaultSpawn.y,
                label = (Lang and Lang.general and Lang.general.createCharacter) or "Spawn",
                type = "spawn",
            })
        end

        -- Optional custom hook: Custom.SpawnMenu(cb, lastPlace)
        if Custom and Custom.SpawnMenu then
            Custom.SpawnMenu(function(extra)
                for _, entry in pairs(extra or {}) do
                    table.insert(spawns, entry)
                end
            end, lastPlace)
        end

        Wait(1000)

        -- Safety: if nothing found, force default spawn
        if #spawns == 0 then
            print("^1[origen_titlemenu]:Error^0", "No spawns found, using default spawn")
            table.insert(spawns, {
                id = "spawn",
                coordX = Config.DefaultSpawn.x,
                coordY = Config.DefaultSpawn.y,
                label = (Lang and Lang.general and Lang.general.createCharacter) or "Spawn",
                type = "spawn",
            })
        end

        cb({
            spawns = spawns,
            hasApartment = hasApartment
        })
    end, data.citizenid)
end)

-- =========================================================
-- Generic NUI -> framework callback bridge
-- =========================================================
RegisterNUICallback("TriggerCallback", function(data, cb)
    FW_TriggerCallback(data.name, function(result)
        cb(result)
    end, data)
end)

-- =========================================================
-- Character creation preview
-- =========================================================
RegisterNUICallback("StartCharacterCreation", function(_, cb)
    if creationPed then
        DeleteEntity(creationPed)
        creationPed = nil
    end

    creationPed = SpawnCreationPed("mp_m_freemode_01")

    StopCinematicCam()
    DoScreenFadeOut(500)
    Wait(750)

    SelectCharacter(creationPed, 0.5)
    cb(true)
end)

RegisterNUICallback("SetModel", function(data, cb)
    if creationPed then
        DeleteEntity(creationPed)
        creationPed = nil
    end

    creationPed = SpawnCreationPed(data.model)
    cb(true)
end)

RegisterNUICallback("StartSpawnCamera", function(_, cb)
    SpawnCamera()
    cb(true)
end)

RegisterNUICallback("SelectSpawn", function(data, cb)
    SelectCoords(data.x, data.y)
    cb(true)
end)

-- =========================================================
-- Cleanup cached preview peds
-- =========================================================
function DeleteCachedCharacters()
    for i = 1, #cachedCharacters do
        local npc = cachedCharacters[i] and cachedCharacters[i].npc
        if npc then
            DeleteEntity(npc)
        end
    end

    cachedCharacters = {}
    spawned = {} -- keep original global side-effect
end

-- =========================================================
-- Dimension setter (callback-based)
-- =========================================================
function SetDimension(dimension)
    local waiting = true

    FW_TriggerCallback("SetDimension", function()
        waiting = false
    end, dimension)

    while waiting do
        Wait(1)
    end
end

exports("SetDimension", SetDimension)

-- =========================================================
-- Notify passthrough
-- =========================================================
RegisterNetEvent("origen_titlemenu:Notify", ShowNotification)

-- =========================================================
-- Spawn player (main)
-- =========================================================
RegisterNetEvent("origen_titlemenu:client:SpawnPlayer", function(selection)
    if debuger then
        debuger("spawn", "recibido", json.encode(selection))
    end

    Wait(1000)

    local spawnType = selection.type

    -- qb-apartments blip setup (if qb-apartments is used)
    if Config.Apartment == "qb-apartments" then
        local myApartment = GetMyApartments(selection.citizenid)
        local aptType = nil
        if type(myApartment) == "table" and myApartment.type then
            aptType = myApartment.type
        end
        TriggerEvent("apartments:client:SetHomeBlip", aptType)
    end

    -- UI / camera / entities cleanup
    UnselectCharacter()
    StopCinematicCam()

    if creationPed then
        DeleteEntity(creationPed)
        creationPed = nil
    end

    DeleteCachedCharacters()

    -- Player data
    local playerData = FW_GetPlayerData() or {}
    playerData.metadata = playerData.metadata or {}

    -- If Origen Police federal spawn applies, do it early
    if isResourceStarted("origen_police") then
        local federal = tonumber(playerData.metadata.federal or 0) or 0
        if federal ~= 0 then
            DoScreenFadeIn(500)
            Wait(500)
            exports.origen_police:SpawnInFederal(playerData)
            goto finalize
        end
    end

    -- =====================================================
    -- Spawn routing
    -- =====================================================
    if spawnType == "lastplace" then
        local coords = nil

        if Config.Framework == "esx" then
            FW_TriggerCallback("origen_titlemenu:GetLastPlace", function(lastPlace)
                coords = lastPlace or playerData.position
            end, playerData.citizenid or selection.citizenid)
        else
            coords = playerData.position
        end

        while coords == nil do
            Wait(1)
        end

        setPlayerAt(coords, (playerData.position and playerData.position.w) or nil)

        -- If player was inside an apartment interior, restore it; else dimension 0
        local inside = playerData.metadata and playerData.metadata.inside or {}
        local apt = inside.apartment

        if apt and apt.apartmentType and apt.apartmentId then
            TriggerEvent("qb-apartments:client:LastLocationHouse", apt.apartmentType, apt.apartmentId)
        else
            SetDimension(0)
        end

        DoScreenFadeIn(500)

    elseif spawnType == "apartment" then
        TriggerEvent("qb-apartments:client:LastLocationHouse", selection.apartmentType, selection.id)
        Wait(2500)
        ensureVisibleAndUnfrozen()
        DoScreenFadeIn(500)

    elseif spawnType == "first_apartment" then
        if Config.Apartment == "qb-apartments" and not (Custom and Custom.Spawn) then
            TriggerServerEvent(
                "apartments:server:CreateApartment",
                selection.id,
                Apartments and Apartments.Locations and Apartments.Locations[selection.id] and Apartments.Locations[selection.id].label or selection.id,
                true
            )
            if debug then debug("CREATE FIRST APARTAMENT (qb-apartments)") end

        elseif Config.Apartment == "0r_motels" and not (Custom and Custom.Spawn) then
            if exports["0r_motels"]:GetApartment() then
                TriggerServerEvent("0R:Motels:Server:SetPlayerRandomRoom", "avatar.png")
            end

        elseif Custom and Custom.Spawn then
            Custom.Spawn(selection.id)
        end

        Wait(3500)
        ensureVisibleAndUnfrozen()
        CreatePlayer()
        DoScreenFadeIn(500)

    elseif spawnType == "house" then
        if isResourceStarted("origen_housing") then
            exports.origen_housing:loadHouse(selection.id, function(ok)
                if not ok then return end
                ensureVisibleAndUnfrozen()
                if debug then debug("SPAWN IN HOUSE (origen_housing)") end
            end, { enter = true })
        end

    else
        -- ESX or QB core direct coordinate spawn (spawn, esx_spawn, qb_spawn, custom_place)
        local coords = nil

        if spawnType == "custom_place" and Config.Locations and Config.Locations[selection.id] and Config.Locations[selection.id].coords then
            coords = Config.Locations[selection.id].coords
        else
            coords = Config.DefaultSpawn
        end

        local heading = coords.w or (Config.DefaultSpawn and Config.DefaultSpawn.w) or nil

        setPlayerAt(coords, heading)

        -- Always ensure dimension 0 when leaving menu flow
        SetDimension(0)

        DoScreenFadeIn(500)
    end

    ::finalize::

    -- Stop spawn cam and close NUI
    if StopSpawnCamera then
        StopSpawnCamera(true)
    end

    SetNuiFocus(false, false)
    spawnFinished = true

    -- Framework post-load
    if Config.Framework == "qbcore" then
        -- Ensure freemode model for qb spawns (optional but matches original intent)
        if spawnType == "qb_spawn" or spawnType == "spawn" then
            local hash = loadModel("mp_m_freemode_01")
            SetPlayerModel(PlayerId(), hash)
            SetModelAsNoLongerNeeded(hash)
            SetPedComponentVariation(PlayerPedId(), 8, 0, 0, 0)
        end

        TriggerServerEvent("QBCore:Server:OnPlayerLoaded")
        TriggerEvent("QBCore:Client:OnPlayerLoaded")

        -- Some clothing systems expect this ordering; keep it safe
        if spawnType == "qb_spawn" or spawnType == "spawn" then
            CreatePlayer()
        end

        -- Local state flag for qb
        if LocalPlayer and LocalPlayer.state then
            LocalPlayer.state:set("isLoggedIn", true, true)
        end

    elseif Config.Framework == "esx" then
        if (spawnType == "esx_spawn" or spawnType == "spawn") and selection.skin then
            local skin = safeDecodeJson(selection.skin)
            TriggerEvent("skinchanger:loadSkin", skin, function()
                TriggerServerEvent("esx:onPlayerSpawn")
                TriggerEvent("esx:onPlayerSpawn")
                TriggerEvent("playerSpawned")
                TriggerEvent("esx:restoreLoadout")
            end)
        else
            -- Ensure freemode model for ESX if needed
            if spawnType == "esx_spawn" or spawnType == "spawn" then
                local hash = loadModel("mp_m_freemode_01")
                SetPlayerModel(PlayerId(), hash)
                SetModelAsNoLongerNeeded(hash)
                CreatePlayer()
            end
        end
    end

    PostSpawnPlayer()
end)

-- =========================================================
-- Logout UI
-- =========================================================
RegisterNetEvent("origen_titlemenu:client:Logout", function()
    DoScreenFadeOut(500)
    Wait(200)

    SendNUIMessage({ action = "logout" })
end)

-- =========================================================
-- ESX player data setter (as in original)
-- =========================================================
RegisterNetEvent("origen:setPlayerData", function(data)
    SetTimeout(1, function()
        if not ESX or not ESX.SetPlayerData then return end
        if not data then return end

        ESX.SetPlayerData("name", ("%s %s"):format(data.firstname or "", data.lastname or ""))
        ESX.SetPlayerData("firstName", data.firstname)
        ESX.SetPlayerData("lastName", data.lastname)
        ESX.SetPlayerData("dateofbirth", data.dateOfBirth)
        ESX.SetPlayerData("sex", data.sex)
        ESX.SetPlayerData("height", data.height)
        ESX.SetPlayerData("nationality", data.nationality)
    end)
end)
