local CROW_FOLDER = "/HuaShira/Characters/Monster/IllnessCrow/"
local MATERIAL_FOLDER = "/PBZVFXPack/VFX/BattleFX/Weapon/HeiShang/Assets/"

local function asset(api, folder, name)
    local object = api.resolve(folder .. name .. "." .. name)
    assert(api.valid(object), "asset unavailable: " .. name)
    return object
end

local function firstClip(api, montage)
    local clip
    montage.SlotAnimTracks:ForEach(function(_, slotRef)
        api.unwrap(slotRef).AnimTrack.AnimSegments:ForEach(function(_, segmentRef)
            local segment = api.unwrap(segmentRef)
            if not clip and api.valid(segment.AnimReference) and segment.AnimEndTime > segment.AnimStartTime then
                clip = {
                    sequence = segment.AnimReference,
                    start = segment.AnimStartTime,
                    finish = segment.AnimEndTime,
                    rate = segment.AnimPlayRate,
                    montageStart = segment.StartPos,
                }
            end
        end)
    end)
    assert(clip and clip.rate > 0, "near Crow montage has no forward animation segment")
    return clip
end

local busy

local function groundHeight(api, pawn, origin)
    local ok, floorZ = pcall(function()
        local floor = pawn.CharacterMovement.CurrentFloor
        local hit = floor.HitResult
        if floor.bWalkableFloor and hit.bBlockingHit then return hit.ImpactPoint.Z end
    end)
    if ok and type(floorZ) == "number" then return floorZ, "walking floor" end

    local okCapsule, halfHeight = pcall(function()
        local capsule = pawn.CapsuleComponent
        if api.valid(capsule) then return capsule:GetScaledCapsuleHalfHeight() end
    end)
    if okCapsule and type(halfHeight) == "number" and halfHeight > 0 then
        return origin.Z - halfHeight, "capsule base"
    end
    return origin.Z - 95, "fallback"
end

local function collectSounds(api, animation, startAt, rate, duration, sounds)
    if not animation.Notifies then return end
    animation.Notifies:ForEach(function(_, ref)
        local row = api.unwrap(ref)
        local notify = row.Notify
        if not api.valid(notify) then notify = row.NotifyStateClass end
        if not api.valid(notify) then return end
        local event
        for _, name in ipairs({ "Event", "AkEvent" }) do
            local ok, value = pcall(function() return notify[name] end)
            if ok and api.valid(value) then
                event = value:GetFullName():match("^AkAudioEvent%s+(.+)$")
                if event then break end
            end
        end
        if not event then return end
        local time = tonumber(row.LinkValue)
        if not time then return end
        local link = tonumber(row.LinkMethod)
        if link == 1 then
            time = (tonumber(row.SegmentBeginTime) or 0) + time
        elseif link == 2 then
            time = (tonumber(row.SegmentBeginTime) or 0) + time * (tonumber(row.SegmentLength) or 0)
        end
        local seconds = (time + (tonumber(row.TriggerTimeOffset) or 0) - startAt) / rate
        if seconds < -0.02 or seconds > duration then return end
        local delay = math.max(1, math.floor(seconds * 1000 + 0.5))
        local key = event .. ":" .. delay
        sounds[key] = { event = event, delay = delay }
    end)
end

return function(api, resolveSystem, spawnEffect, options)
    if busy then return end
    local pawn = api.player()
    if not api.valid(pawn) then
        api.log("owl mesh trial: enter a map before previewing")
        return
    end
    local world = pawn:GetWorld()
    local actorClass = StaticFindObject("/Script/Engine.SkeletalMeshActor")
    assert(api.valid(world) and api.valid(actorClass), "world or SkeletalMeshActor unavailable")

    local mesh = asset(api, CROW_FOLDER, "IllnessCrow_ForJueYing")
    local material0 = asset(api, MATERIAL_FOLDER, "MI_FX_JueYin_Bird_401")
    local material1 = asset(api, MATERIAL_FOLDER, "MI_FX_JueYin_Bird_402")
    local montage = asset(api, CROW_FOLDER .. "Anim/", "IllnessCrow_SpecialAttack_04_ForJueYing_Montage")
    local clip = firstClip(api, montage)
    local duration = math.min(4, (clip.finish - clip.start) / clip.rate)
    local mist = resolveSystem("NS_JueYing_ShapeShift_401")
    local impact = resolveSystem("NS_JueYing_GroundHit_401")
    local sounds = {}
    local okSounds, soundError = pcall(function()
        collectSounds(api, clip.sequence, clip.start, clip.rate, duration, sounds)
        collectSounds(api, montage, clip.montageStart or 0, 1, duration, sounds)
    end)
    if not okSounds then api.log("owl mesh trial: animation audio lookup failed (%s)", tostring(soundError)) end
    options = type(options) == "table" and options or { distance = tonumber(options) }
    local origin = pawn:K2_GetActorLocation()
    local yaw = options.yaw or pawn:K2_GetActorRotation().Yaw
    local radians = math.rad(yaw)
    local distance = options.distance or 350
    local groundZ, groundSource = groundHeight(api, pawn, origin)
    local offset = options.flight and 0 or distance
    local position = {
        X = origin.X + math.cos(radians) * offset,
        Y = origin.Y + math.sin(radians) * offset,
        Z = groundZ,
    }
    local flightSeconds = options.flightSeconds or duration
    local life = options.flight and flightSeconds or duration
    local actorLife = options.flight and life * 2 + 0.25 or life + 0.1

    local previewYaw = yaw - 90
    local preview = world:SpawnActor(actorClass, position, { Pitch = 0, Yaw = previewYaw, Roll = 0 })
    assert(api.valid(preview), "SkeletalMeshActor spawn failed")
    local component
    local ok, err = pcall(function()
        preview:SetLifeSpan(actorLife)
        preview:SetActorEnableCollision(false)
        preview.bShouldDoAnimNotifies = false
        component = preview.SkeletalMeshComponent
        assert(api.valid(component), "SkeletalMeshComponent unavailable")
        component:SetCollisionEnabled(0)
        component.bDisablePostProcessBlueprint = true
        component:SetSkeletalMeshAsset(mesh)
        local assignedMesh = component:GetSkeletalMeshAsset()
        assert(api.valid(assignedMesh) and assignedMesh:GetAddress() == mesh:GetAddress(), "Crow mesh assignment failed")
        api.log("owl mesh trial: bound %s", assignedMesh:GetFullName())
        local function assignMaterial(index, material)
            local selected = material
            if api.palette then
                local ok, result = pcall(api.palette.material, preview, material, options.paletteSample)
                if ok then
                    selected = result
                else
                    api.log("owl palette: mesh inspection failed (%s)", tostring(result))
                end
            end
            component:SetMaterial(index, selected)
            if options.paletteSample then
                local ok, matched = pcall(function()
                    local assigned = component:GetMaterial(index)
                    return api.valid(assigned) and assigned:GetAddress() == selected:GetAddress()
                end)
                api.log("owl palette trial: mesh slot %d %s dynamic=%s assignment verified=%s",
                    index, options.paletteSample.label, tostring(selected ~= material), tostring(ok and matched == true))
            end
        end
        assignMaterial(0, material0)
        assignMaterial(1, material1)
        component:PlayAnimation(clip.sequence, false)
        component:SetPosition(clip.start, false)
        component:SetPlayRate(options.flight and clip.rate * math.min(1, duration * 0.45 / life) or clip.rate)
        api.log("owl mesh trial: playing %s for %.2f s at (%.0f, %.0f, %.0f), %s, player Z=%.0f",
            clip.sequence:GetFullName(), duration, position.X, position.Y, position.Z, groundSource, origin.Z)
    end)
    if not ok then
        pcall(function() preview:K2_DestroyActor() end)
        error(err)
    end
    local _, scheduled = api.after(math.ceil(actorLife * 1000), function()
        if busy == preview then busy = nil end
    end)
    if not scheduled then preview:K2_DestroyActor(); return false end
    busy = preview
    if options.flight then
        local elapsed, step = 0, 0.025
        local playerKey = api.playerKey(pawn)
        local function finish()
            if api.valid(preview) then pcall(function() preview:K2_DestroyActor() end) end
            if busy == preview then busy = nil end
            if options.finish then options.finish() end
        end
        local function moveCrow()
            local success, again = pcall(function()
                if not api.samePlayer(playerKey) or not api.valid(preview) then return false end
                local dt = math.min(step, life - elapsed)
                elapsed = elapsed + dt
                local t = math.min(1, elapsed / life)
                local point
                if options.move then
                    local current, direction = options.move(t, dt)
                    if not current then return false end
                    point = { X = current.X, Y = current.Y, Z = groundZ + current.Z - origin.Z }
                    preview:K2_SetActorRotation({ Pitch = 0, Yaw = direction - 90, Roll = 0 }, true)
                else
                    local forward = distance * math.min(t / 0.72, 1)
                    local rise = math.max(0, (t - 0.72) / 0.28)
                    point = { X = origin.X + math.cos(radians) * forward,
                        Y = origin.Y + math.sin(radians) * forward, Z = groundZ + 20 * t + 290 * rise * rise }
                end
                if preview:K2_SetActorLocation(point, false, {}, true) ~= true then return false end
                if options.impact and t == 1 then spawnEffect(pawn, impact, point, yaw) end
                return t < 1
            end)
            if success and again then
                local _, pending = api.after(25, moveCrow)
                if pending then return end
            elseif not success then
                api.log("owl flight: movement failed (%s)", tostring(again))
            end
            finish()
        end
        local _, pending = api.after(25, moveCrow)
        if not pending then finish(); return false end
    else
        api.after(math.max(1, math.floor(duration * 850)), function()
        if not api.valid(preview) then return end
        local okSocket, pelvis = pcall(function()
            local socket = FName("pelvis")
            if component:DoesSocketExist(socket) then return component:GetSocketLocation(socket) end
        end)
        local point = okSocket and pelvis or position
        spawnEffect(preview, impact, { X = point.X, Y = point.Y, Z = groundZ }, yaw)
        if okSocket and pelvis then
            api.log("owl mesh trial: Crow pelvis %.0f cm above impact plane at ground VFX", pelvis.Z - groundZ)
        end
        end)
    end
    local soundCount = 0
    for _, sound in pairs(sounds) do
        local queued
        if sound.delay < life * 1000 and (not options.flight or not sound.event:find("Crow_Idle", 1, true)) then
            local _
            _, queued = api.after(sound.delay, function()
                if api.valid(preview) then api.playSound(sound.event, preview) end
            end)
        end
        if queued then
            soundCount = soundCount + 1
            api.log("owl mesh trial: Wwise +%d ms %s", sound.delay, sound.event)
        end
    end
    api.log("owl mesh trial: player yaw %.0f, Crow yaw %.0f, %d Wwise cues queued", yaw, previewYaw, soundCount)
    local spawned, spawnError = pcall(spawnEffect, options.flight and pawn or preview, mist, position, previewYaw)
    if not spawned then api.log("owl mesh trial: mist spawn failed (%s)", tostring(spawnError)) end
    return true
end
