-- ============================================
-- More exclusive content you will find here:
-- Cleaned and working - hot scripts and more.
--
-- https://unlocknow.net/releases
-- https://discord.gg/unlocknoww
-- ============================================



function GiveStarterItems(source)
    local Player = FW_GetPlayer(source)
    for _, v in pairs(Config.StarterItems) do
        local info = {}
        if v.item == "id_card" then
            info.citizenid = Player.PlayerData.citizenid
            info.firstname = Player.PlayerData.charinfo.firstname
            info.lastname = Player.PlayerData.charinfo.lastname
            info.birthdate = Player.PlayerData.charinfo.birthdate
            info.gender = Player.PlayerData.charinfo.gender
            info.nationality = Player.PlayerData.charinfo.nationality
        elseif v.item == "driver_license" then
            info.firstname = Player.PlayerData.charinfo.firstname
            info.lastname = Player.PlayerData.charinfo.lastname
            info.birthdate = Player.PlayerData.charinfo.birthdate
            info.type = "Class C Driver License"
        end
        Player.Functions.AddItem(v.item, v.amount, false, info)
    end
end
function GetCharInfoPhone(id) 
    local phone = ''
    if Config.QSsphone then 
         local phone = MySQL.query.await("SELECT charinfo FROM users WHERE identifier = ?", {id})
         if phone[1] then
             phone = json.decode(phone[1].charinfo).phone
         else
             phone = nil
         end
         return phone
     else
         local phone = MySQL.query.await("SELECT phone_number FROM users WHERE identifier = ?", {id})
         if phone[1] then
             phone = phone[1].phone_number
         else
             phone = nil
         end
         return phone
     end
 end
FW_CommandsAdd(Lang.commands.giveslot, Lang.commands.giveslot_help, {{ name="id", help=Lang.commands.playerID}}, false, function(source, args)
    if tonumber(args[1]) or tonumber(args['id']) then
        local Target = FW_GetPlayer(tonumber(args[1])) or FW_GetPlayer(tonumber(args['id']))
        if Target then
            local db_slots = MySQL.query.await("SELECT slots FROM origen_titlemenu WHERE license = ?", {Target.PlayerData.license})
            if db_slots[1] and db_slots[1].slots >= 5 then
                TriggerClientEvent("origen_titlemenu:Notify", source, Lang.notification.alreadyMaxSlot)
                return
            end
            if db_slots[1] and db_slots[1].slots then
                MySQL.query.await("UPDATE origen_titlemenu SET slots = slots + 1 WHERE license = ?", {Target.PlayerData.license})
                TriggerClientEvent("origen_titlemenu:Notify", source, Lang.notification.givePlayerSlot:format(db_slots[1].slots + 1))
            else
                MySQL.query.await("INSERT INTO origen_titlemenu (license, slots) VALUES (?, ?)", {Target.PlayerData.license, Config.DefaultSlots + 1})
                TriggerClientEvent("origen_titlemenu:Notify", source, Lang.notification.givePlayerSlot:format(Config.DefaultSlots + 1))
            end
        else
            TriggerClientEvent("origen_titlemenu:Notify", source, Lang.notification.playerNotOnline)
        end
    else
        TriggerClientEvent("origen_titlemenu:Notify", source, Lang.notification.needID)
    end
end, "mod")
FW_CommandsAdd(Lang.commands.removeslot, Lang.commands.removeslot_help, {{ name="id", help=Lang.commands.playerID}}, false, function(source, args)
    if tonumber(args[1]) or tonumber(args['id']) then
        local Target = FW_GetPlayer(tonumber(args[1])) or FW_GetPlayer(tonumber(args['id']))
        if Target then
            local db_slots = MySQL.query.await("SELECT slots FROM origen_titlemenu WHERE license = ?", {Target.PlayerData.license})
            if db_slots[1] and db_slots[1].slots <= Config.DefaultSlots then
                TriggerClientEvent("origen_titlemenu:Notify", source, Lang.notification.playerDefaultSlots:format(Config.DefaultSlots))
                return
            end
            if db_slots[1] and db_slots[1].slots then
                MySQL.query.await("UPDATE origen_titlemenu SET slots = slots - 1 WHERE license = ?", {Target.PlayerData.license})
                TriggerClientEvent("origen_titlemenu:Notify", source, Lang.notification.removePlayerSlot:format(db_slots[1].slots - 1))
            else
                TriggerClientEvent("origen_titlemenu:Notify", source, Lang.notification.notPlayerSlotExtra)
            end
        else
            TriggerClientEvent("origen_titlemenu:Notify", source, Lang.notification.playerNotOnline)
        end
    else
        TriggerClientEvent("origen_titlemenu:Notify", source, Lang.notification.needID)
    end
end, "mod")
