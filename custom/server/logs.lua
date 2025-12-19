-- ============================================
-- More exclusive content you will find here:
-- Cleaned and working - hot scripts and more.
--
-- https://unlocknow.net/releases
-- https://discord.gg/unlocknoww
-- ============================================



Logs = {}
Logs.Checks = true
Logs.TimeCheck = 5000
Logs.Enabled = {
    logout_command = true, 
    giveslot_command = true, --soon integration
}
Logs.Webhooks = {
    logout_command = "", 
    giveslot_command = "",
}
function SendDiscordLog(webhook, message)
    debug("DISCORD LOG FUNCTION USED")
    PerformHttpRequest(webhook, function(err, text, headers) end, 'POST', json.encode({
        username = "Title Menu Logs - Origen Title Menu By Origen Store Network",
        embeds = {
            {
                title = "origen_titlemenu",
                description = message,
                color = 16711680,
                footer = {
                    text = "Origen Store",
                },
                timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ")
            }
        }
    }), { ['Content-Type'] = 'application/json' })
end
