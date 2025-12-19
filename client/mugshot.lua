-- ============================================
-- More exclusive content you will find here:
-- Cleaned and working - hot scripts and more.
--
-- https://unlocknow.net/releases
-- https://discord.gg/unlocknoww
-- ============================================



-- Guarda el último headshot para poder liberarlo correctamente
local currentHeadshotHandle = nil

--- Registra un headshot (normal o transparente) y espera a que esté listo.
--- @param ped number
--- @param transparent boolean|nil
--- @param timeoutMs number|nil
--- @return number|nil headshotHandle
--- @return string|nil txdString
local function RegisterMugshotForPed(ped, transparent, timeoutMs)
    if not ped or not DoesEntityExist(ped) then
        return nil, nil
    end

    local handle
    if transparent then
        handle = RegisterPedheadshotTransparent(ped)
    else
        handle = RegisterPedheadshot(ped)
    end

    if not handle or handle == 0 then
        return nil, nil
    end

    local timeout = timeoutMs or 2000
    local endTime = GetGameTimer() + timeout

    while GetGameTimer() < endTime do
        if IsPedheadshotReady(handle) and IsPedheadshotValid(handle) then
            local txd = GetPedheadshotTxdString(handle)
            return handle, txd
        end
        Citizen.Wait(10)
    end

    -- Si nunca se volvió válido/listo, lo liberamos para evitar leaks
    if IsPedheadshotValid(handle) then
        UnregisterPedheadshot(handle)
    end

    return nil, nil
end

--- Resuelve el ped objetivo a partir de:
--- - entity handle (si existe y es ped)
--- - serverId (si se puede resolver a player ped)
--- - fallback: PlayerPedId()
--- @param target any
--- @return number ped
local function ResolveTargetPed(target)
    if target ~= nil then
        -- Caso 1: viene un entity handle
        if DoesEntityExist(target) and IsEntityAPed(target) then
            return target
        end

        -- Caso 2: viene un serverId
        local player = GetPlayerFromServerId(target)
        if player and player ~= -1 then
            local ped = GetPlayerPed(player)
            if ped and ped ~= 0 and DoesEntityExist(ped) then
                return ped
            end
        end
    end

    return PlayerPedId()
end

--- Genera/actualiza el mugshot y devuelve la URL nui-img para usar en NUI.
--- @param target any (entity ped o serverId; si nil, usa tu ped)
--- @param transparent boolean|nil
--- @param timeoutMs number|nil (opcional, por defecto 2000)
--- @return string|boolean url o false
function UpdateMugShot(target, transparent, timeoutMs)
    local ped = ResolveTargetPed(target)

    local newHandle, txd = RegisterMugshotForPed(ped, transparent, timeoutMs)

    -- Liberar el anterior (si existe)
    if currentHeadshotHandle and IsPedheadshotValid(currentHeadshotHandle) then
        UnregisterPedheadshot(currentHeadshotHandle)
    end

    currentHeadshotHandle = newHandle

    if newHandle and txd then
        return ("https://nui-img/%s/%s"):format(txd, txd)
    end

    return false
end

-- Cleanup al detener el recurso
AddEventHandler("onResourceStop", function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    if currentHeadshotHandle and IsPedheadshotValid(currentHeadshotHandle) then
        UnregisterPedheadshot(currentHeadshotHandle)
        currentHeadshotHandle = nil
    end
end)

