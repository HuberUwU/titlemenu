-- ============================================
-- More exclusive content you will find here:
-- Cleaned and working - hot scripts and more.
--
-- https://unlocknow.net/releases
-- https://discord.gg/unlocknoww
-- ============================================



fx_version "cerulean"
game "gta5"
shared_scripts {
    "locales/*.lua",
    "config.lua",
    "init.lua",
}
client_scripts {
    -- "@qb-apartments/config.lua", -- remove this if you're using esx
    "client/init.lua",
    "custom/client/client.lua",
    "client/main.lua",
    "client/cinematic.lua",
    "client/mugshot.lua",
    "client/peds.lua",
    "client/spawnselect.lua",
}
server_scripts {
    "server/init.lua",
    "@oxmysql/lib/MySQL.lua",
    'custom/server/function.lua',
    "server/server.lua",
    "custom/server/server.lua",
    "custom/server/logs.lua"
}
files {
    "html/**/*.*"
}
ui_page "html/index.html"
lua54 'yes'
escrow_ignore {
    "locales.lua",
    "config.lua",
    "locales/*.lua",
    "custom/**/*.lua",
}
dependency '/assetpacks'
dependency '/assetpacks'
