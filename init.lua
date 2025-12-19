Config = Config or {}

-- =========================================================
-- Resource/Dependency detector
-- =========================================================
local Detector = {}
Detector.__index = Detector

function Detector.new()
    local self = setmetatable({}, Detector)

    self.resourceName = GetCurrentResourceName()

    local version = GetResourceMetadata(self.resourceName, "version", 0)
    self.version = version or "1.0.0"

    self.detected = {}

    return self
end

--- Returns true when a resource is running (starting/started).
---@param resource string
---@return boolean
function Detector:isResourceRunning(resource)
    local state = GetResourceState(resource)
    return state == "starting" or state == "started"
end

--- Detect framework based on known resources.
---@return string
function Detector:detectFramework()
    local options = {
        { name = "esx",      resource = "es_extended" },
        { name = "qbcore",   resource = "qb-core" },
        { name = "qbx_core", resource = "qbx_core" },
    }

    for _, opt in ipairs(options) do
        if self:isResourceRunning(opt.resource) then
            self.detected.framework = opt.name
            return opt.name
        end
    end

    return "^1No framework resource found^0"
end

--- Detect clothing/appearance system.
---@return string
function Detector:detectClothing()
    local options = {
        { name = "qb-clothing",         resource = "qb-clothing" },
        { name = "codem-appearance",    resource = "codem-appearance" },
        { name = "skinchanger",         resource = "skinchanger" },
        { name = "fivem-appearance",    resource = "fivem-appearance" },
        { name = "illenium-appearance", resource = "illenium-appearance" },
        { name = "rcore_clothing",      resource = "rcore_clothing" },
    }

    for _, opt in ipairs(options) do
        if self:isResourceRunning(opt.resource) then
            self.detected.clothing = opt.name
            return opt.name
        end
    end

    return "^1No clothing resource found^0"
end

--- Detect apartment/housing starter system.
---@return string
function Detector:detectApartment()
    local options = {
        { name = "qb-apartments",   resource = "qb-apartments" },
        { name = "0r-apartment-v2", resource = "0r-apartment-v2" },
        { name = "0r_motels",       resource = "0r_motels" },
    }

    for _, opt in ipairs(options) do
        if self:isResourceRunning(opt.resource) then
            self.detected.apartment = opt.name
            return opt.name
        end
    end

    return "default"
end

--- Detect everything and update Config if not already set.
---@return table { framework: string, clothing: string, apartment: string }
function Detector:detectAll()
    local framework = Config.Framework or self:detectFramework()
    local clothing  = Config.ClothSystem or self:detectClothing()
    local apartment = Config.Apartment or self:detectApartment()

    Config.Framework = framework
    Config.ClothSystem = clothing
    Config.Apartment = apartment

    -- QBCore shared object
    if Config.Framework == "qbcore" then
        QBCore = exports["qb-core"]:GetCoreObject()
    end

    -- QBOX flag
    Config.UseQBOX = self:isResourceRunning("qbx_core")

    return {
        framework = framework,
        clothing = clothing,
        apartment = apartment
    }
end

function Detector:printInfo()
    local detected = self:detectAll()

    print("^3========================================================^0")
    print(("^3[%s]^0"):format(self.resourceName))
    print(("Version: ^3%s^0"):format(self.version))
    print(("Framework: ^3%s^0"):format(detected.framework))
    print(("Clothing: ^3%s^0"):format(detected.clothing))
    print(("Apartment: ^3%s^0"):format(detected.apartment))
    print("^3========================================================^0")
end

-- =========================================================
-- Run
-- =========================================================
local detector = Detector.new()
detector:printInfo()

