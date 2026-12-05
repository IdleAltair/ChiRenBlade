return function(api, playCrow, options)
    local castId = 0
    return function(ability)
        if not options.enabled then return end
        local pawn = api.player()
        if not api.valid(pawn) or not api.valid(ability) then return end
        local avatar = ability:GetAvatarActorFromActorInfo()
        if not api.valid(avatar) or avatar:GetAddress() ~= pawn:GetAddress() then return end
        local key = api.playerKey(pawn)
        castId = castId + 1
        local cast = castId
        api.after(1, function()
            if cast ~= castId or not api.samePlayer(key) or not api.valid(ability) or ability.bIsActive ~= true
                or not api.equipped(pawn) then return end
            local accepted, reason = api.sweep(pawn)
            if not accepted then
                api.log("owl LT: native sweep unavailable (%s); original combat art continues", reason or "declined")
                return
            end
            if ability.bIsActive == true then
                local cancelled = pcall(function() ability:K2_CancelAbility() end)
                if not cancelled or ability.bIsActive == true then
                    api.log("owl LT: sweep started but original combat art did not end")
                    return
                end
            end
            api.log("owl LT: native sweep accepted")
            api.after(850, function()
                if cast ~= castId or not api.samePlayer(key) or not api.equipped(pawn) then return end
                playCrow({ flight = true, distance = options.distance, flightSeconds = options.flightSeconds })
            end)
        end)
    end
end
