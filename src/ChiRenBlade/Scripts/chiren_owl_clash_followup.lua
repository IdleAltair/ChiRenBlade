return function(api, castCrow, crowActive, options)
    local interval = 25
    local armed
    local cancelCast
    local defaultKeys = { "Gamepad_FaceButton_Top", "F" }
    local function readKeys(input)
        local action = StaticFindObject("/PBZInput/InputActions/IA_AttackH_Press.IA_AttackH_Press")
        if not api.valid(action) then return defaultKeys end
        local returned = input:QueryKeysMappedToAction(action)
        local keys = {}
        local function add(value)
            local name = api.unwrap(value).KeyName:ToString()
            if name ~= "None" and name ~= "" then keys[#keys + 1] = name end
        end
        if type(returned) == "table" then
            for _, value in ipairs(returned) do add(value) end
        elseif returned then
            returned:ForEach(function(_, value) add(value) end)
        end
        return #keys > 0 and keys or defaultKeys
    end

    local function keyDown(record)
        for _, key in ipairs(record.keys) do
            if record.controller:IsInputKeyDown(key) == true then return true end
        end
        return false
    end

    local function closeWindow(record)
        if armed ~= record then return end
        armed = nil
        if api.valid(record.input) and api.valid(record.context) then
            local ok, err = pcall(function()
                record.input:RemoveMappingContext(record.context, {
                    bIgnoreAllPressedKeysUntilRelease = true, bForceImmediately = true, bNotifyUserSettings = false,
                })
            end)
            if not ok then api.log("owl clash: input layer removal failed (%s)", tostring(err)) end
        end
    end

    local function launch(record)
        if crowActive() or record.clash.firebirdCast then return end
        local cancel, reason = castCrow(record.pawn, record.target)
        if cancel then
            cancelCast = cancel
            record.clash.firebirdCast = true
            api.log("firebird: heavy down after %s; native JueYing accepted with invulnerability", record.trigger)
        else
            api.log("firebird: heavy down after %s; native JueYing unavailable (%s)", record.trigger, tostring(reason))
        end
    end

    local function tick(record)
        if armed ~= record then return end
        local ok, err = pcall(function()
            if not api.valid(record.controller) or not api.samePlayer(record.playerKey)
                or not api.equipped(record.pawn) or not api.valid(record.target) then
                closeWindow(record)
                return
            end
            local down = keyDown(record)
            if down and not record.down then
                closeWindow(record)
                launch(record)
                return
            end
            record.down = down
            local _, scheduled = api.after(interval, function() tick(record) end)
            if not scheduled then closeWindow(record) end
        end)
        if not ok then
            closeWindow(record)
            api.log("owl clash: follow-up failed (%s)", tostring(err))
        end
    end

    return {
        arm = function(target, clash, trigger)
            if crowActive() or clash.firebirdCast or not api.valid(target) then return end
            if armed and (armed.clash == clash or trigger ~= "meter break") then return end
            local pawn = api.player()
            if not api.valid(pawn) or not api.equipped(pawn) then return end
            local key, controller = api.playerKey(pawn), pawn:GetController()
            if not key or not api.valid(controller) then return end
            local library = StaticFindObject("/Script/Engine.Default__SubsystemBlueprintLibrary")
            local class = StaticFindObject("/Script/EnhancedInput.EnhancedInputLocalPlayerSubsystem")
            if not api.valid(library) or not api.valid(class) then return end
            local input = library:GetLocalPlayerSubsystem(controller, class)
            if not api.valid(input) then return end
            local record = { pawn = pawn, target = target, playerKey = key, controller = controller,
                clash = clash, trigger = trigger, input = input, keys = {} }
            local ok, keys = pcall(readKeys, input)
            for _, name in ipairs(ok and keys or defaultKeys) do
                record.keys[#record.keys + 1] = { KeyName = FName(name) }
            end
            record.down = keyDown(record)
            record.context = StaticConstructObject(
                StaticFindObject("/Script/EnhancedInput.InputMappingContext"), pawn)
            if not api.valid(record.context) then return end
            local action = StaticConstructObject(
                StaticFindObject("/Script/EnhancedInput.InputAction"), record.context)
            if not api.valid(action) then return end
            action.bConsumeInput = true
            for _, inputKey in ipairs(record.keys) do record.context:MapKey(action, inputKey) end
            local _, expiry = api.after(math.floor(options.windowSeconds * 1000), function()
                closeWindow(record)
            end)
            if not expiry then return end
            if armed then closeWindow(armed) end
            armed = record
            local added, err = pcall(function()
                input:AddMappingContext(record.context, 10000, {
                    bIgnoreAllPressedKeysUntilRelease = false, bForceImmediately = true, bNotifyUserSettings = false,
                })
            end)
            if not added then closeWindow(record); api.log("owl clash: input layer failed (%s)", tostring(err)); return end
            local _, started = api.after(interval, function() tick(record) end)
            if not started then closeWindow(record); return end
            api.log("firebird heavy follow-up: armed after %s for %.2f s", trigger, options.windowSeconds)
        end,
        clear = function()
            if armed then closeWindow(armed) end
            if cancelCast then cancelCast(); cancelCast = nil end
        end,
    }
end
