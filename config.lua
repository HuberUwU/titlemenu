-- ============================================
-- More exclusive content you will find here:
-- Cleaned and working - hot scripts and more.
--
-- https://unlocknow.net/releases
-- https://discord.gg/unlocknoww
-- ============================================



Config =  Config or {}
Config.DefaultSlots = 1
Config.radar  = false
Config.Locales = 'es' -- en, es, it | More languages can be added in the locales.lua file
Config.ExperimentalVersion = true
Config.DefaultSpawn = vector4(-269.0517, -956.0775, 29.9, 200.6079) -- Only used for esx framework (x, y, z, heading)
Config.SkySpawnCinematicDisable = false --if you set true the spawn cinematic will be disabled and you will have a default cinematic.
Config.CommandLogOut = {
    permissions = true, 
    group_permissions = {
        "admin",
    }, 
    discord_allowed = false, 
    discord_id = {
        1167345857843183636, --example discord id // you can add as many as you want
    },
}
Config.DisableQBApartment = false -- Disable the default QB Apartment
Config.QBApartmentSpawns = false -- Enable the Spawn Player own Apartment
Config._Or_Motels = false -- Active the 0r_motels script
Config.Enable0RApartments = false -- Active the 0r_apartments script
Config.EnableOrigenHousing = false -- Active the list of houses in the titlemenu and spawn them
Config.EnableStarterItems = true -- Enable starter items
Config.StarterItems = { --  this is just for esx framework -- QBCore set in qb-core/config.lua
    {item = 'id_card', amount = 1},
    {item = 'driver_license', amount = 1},
    {item = 'tosti', amount = 1},
}
Config.Locations = {
    ['gc'] = {
        label = 'Central Garage',
        coords = vector4(235.08, -757.28, 37.86, 139.58),
    }
}

Config.HiddenCoords = vector4(57.5248, 479.5196, 151.2979, 24.0294)
Config.CreationCoords = vector4(-4.3670, 507.5269, 169.6275, 48.1262)
Config.CinematicCoords = {
    {
        from = vector3(7.0897, 539.0538, 178.02),
        to = vector3(7.8296, 525.5784, 177.01),
        look = vector3(12.1585, 531.1989, 174.6875),
        speed = 10000
    },
    {
        from = vector3(-8.4441, 508.8875, 175.6283),
        to = vector3(-3.4082, 527.5386, 175.9998),
        look = vector3(-6.1943, 518.0218, 174.6282),
        speed = 10000
    },
    {
        from = vector3(-9.0049, 530.2667, 175.9998),
        to = vector3(1.8825, 532.9420, 176.3424),
        look = vector3(-5.7789, 528.0221, 175.9083),
        speed = 10000
    },
    {
        from = vector3(3.9070, 531.4708, 171.6173),
        to = vector3(6.0916, 519.1381, 170.2276),
        look = vector3(-1.1856, 524.0411, 170.3260),
        speed = 10000
    },
    {
        from = vector3(41.7116, 514.6250, 174.0937),
        to = vector3(-3.5014, 489.0192, 181.1889),
        look = vector3(11.7768, 514.6087, 171.0339),
        speed = 10000
    },
    {
        from = vector3(-47.2250, 542.7094, 184.4088),
        to = vector3(35.4764, 539.3304, 185.4960),
        look = vector3(21.6671, 390.8359, 188.0668),
        speed = 10000
    }
}
Config.CinematicSpawns = {
    {
        coords = vector4(-10.6176, 518.8751, 173.6281, 57.5486),
        anim = {
            dict = "anim@amb@clubhouse@tutorial@bkr_tut_ig3@",
            anim = "machinic_loop_mechandplayer",
            legs = true
        },
        zoff = 0.35
    },
    {
        coords = vector4(2.1099, 519.5409, 173.6285, 205.5707),
        scenario = "PROP_HUMAN_BUM_SHOPPING_CART",
        zoff = 0.35
    },
    {
        coords = vector4(4.4471, 517.2942, 169.2276, 224.3347),
        anim = {
            dict = "timetable@ron@ig_3_couch",
            anim = "base"
        }
    },
    {
        coords = vector4(3.0550, 509.0184, 169.6277, 206.5679),
        scenario = "PROP_HUMAN_BUM_SHOPPING_CART",
        zoff = 0.35
    },
    {
        coords = vector4(0.7558, 526.0673, 169.6170, 22.6704),
        anim = {
            dict = "clothingtie",
            anim = "try_tie_positive_a"
        },
        zoff = 0.5
    },
}
Config.SpawnCam = {
    coords = vector3(-1668.4229, -2613.2761, 900.0),
    rot = vector3(-20.0, 0.0, -30.0),
}
Config.debug = {
    create = false,
    peds = false,
    spawn = false,
    general = true,
}
function debuger(typ,...)
    if Config.debug and Config.debug[typ] or typ == 'all' then
        print ('[^4Origen Titlemenu]^0', ...)
        print ('^0')
    end
end
function debug(msg)
    if Config.debug.general then
        print ('[^4Origen Titlemenu]^0', msg)
        print ('^0')
    end
end
Lang = Lang[Config.Locales]
