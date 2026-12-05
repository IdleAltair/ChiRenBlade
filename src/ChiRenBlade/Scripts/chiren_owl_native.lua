local PATH = "/PBZCombatAsset/ActorData/Players/Hun/Abilities/JueYing/GA_Hun_Double_JueYing_C.GA_Hun_Double_JueYing_C_C"
local BULLETS = "/PBZCombatAsset/ActorData/Players/Hun/Bullets/"
local CAST_LIMIT_MS = 2900
local IMPACT_VFX_DELAY_MS = 150
local GROUND_HIT = "NS_JueYing_GroundHit_401"
local BODY_SMOKE = "/PBZVFXPack/VFX/BattleFX/Hun/NS_ShaQiEnd_001_Smoke.NS_ShaQiEnd_001_Smoke"
local BODY_TRAIL = "/PBZVFXPack/VFX/BattleFX/Hun/NS_ShaQiEnd_001_Trail.NS_ShaQiEnd_001_Trail"
local BODY_SMOKE_START = 0.226
local BODY_SMOKE_SCAN_END = 0.50
local MORPH_FX = {
    [BODY_TRAIL] = true,
    ["/PBZVFXPack/VFX/BattleFX/Weapon/HeiShang/NS_JueYing_ShapeShift_401.NS_JueYing_ShapeShift_401"] = true,
}
local NIAGARA = "/Script/Niagara.NiagaraFunctionLibrary:"
local PARTICLE_FRAME = "GAAction_WeaponParticleFrame_C"
local PARTICLE_ACTION = "GAAction_WeaponParticle_C"
local KISMET_LIBRARY = "/Script/Engine.Default__KismetSystemLibrary"
local IMPACT_NEAR_CM = 400

return function(api)
    local casting, playing, costHook, watched
    local function visitAttachedFX(pawn, visit)
        local root = api.read(pawn, "RootComponent")
        if not api.valid(root) then root = api.read(pawn, "Mesh") end
        if not api.valid(root) then return end
        local function check(entry)
            local component = api.unwrap(entry)
            if not api.valid(component) then return end
            local asset = api.read(component, "Asset")
            if api.valid(asset) and component:IsActive() == true then
                visit(component, asset:GetFullName())
            end
        end
        local children = {}
        root:GetChildrenComponents(true, children)
        if type(children.ForEach) == "function" then
            children:ForEach(function(_, entry) check(entry) end)
        else
            for _, entry in pairs(children) do check(entry) end
        end
    end

    local function updateWindupFX(cast, task, timeline)
        if cast.groundHitSeen or (timeline ~= "Main" and timeline ~= "NearTimeline") then return end
        local position = tonumber(api.read(task, "CurrentTime"))
        if not position or cast.smokeSuppressionFailed or position > BODY_SMOKE_SCAN_END then return end
        local ok, err = pcall(visitAttachedFX, cast.pawn, function(component, assetName)
            local id = component:GetAddress()
            if position < BODY_SMOKE_START then
                cast.preexistingFX[id] = assetName
                return
            end
            if cast.preexistingFX[id] == assetName then return end
            if assetName == "NiagaraSystem " .. BODY_TRAIL then
                if api.palette and not cast.checkedTrails[id] then
                    cast.checkedTrails[id] = true
                    local checked, err = pcall(api.palette.tintAttachedTrail, component)
                    if not checked then api.log("firebird trail material check failed (%s)", tostring(err)) end
                end
                return
            end
            if assetName ~= "NiagaraSystem " .. BODY_SMOKE or not component:IsVisible() then return end
            cast.hiddenSmoke[id] = { component = component, assetName = assetName }
            component:SetVisibility(false, false)
        end)
        if not ok then
            cast.smokeSuppressionFailed = true
            api.log("firebird native smoke suppression failed (%s)", tostring(err))
        end
    end

    local function restoreSmokeVisibility(cast)
        for id, entry in pairs(cast.hiddenSmoke) do
            local ok, err = pcall(function()
                local component = entry.component
                if not api.valid(component) then return end
                local asset = api.read(component, "Asset")
                if api.valid(asset) and asset:GetFullName() ~= entry.assetName then return end
                component:SetVisibility(true, false)
            end)
            if not ok then api.log("firebird body smoke visibility restore failed (%s)", tostring(err)) end
            cast.hiddenSmoke[id] = nil
        end
    end

    local function same(a, b)
        return api.valid(a) and api.valid(b) and a:GetAddress() == b:GetAddress()
    end

    local function specFor(asc, handle)
        local result
        asc.ActivatableAbilities.Items:ForEach(function(_, entry)
            local spec = api.unwrap(entry)
            if tonumber(spec.Handle.Handle) == handle.Handle then result = spec end
        end)
        return result
    end

    local function installCostHook()
        if costHook then return end
        RegisterCustomEvent("GetUltimateChargeCost", function(context, output)
            if not casting or not same(api.unwrap(context), casting) then return end
            local ok, err = pcall(function() output:set(0) end)
            if not ok then api.log("owl native: cost override failed (%s)", tostring(err)) end
        end)
        costHook = true
    end

    local function crowBelongsToCast(actor, cast)
        local source = api.read(actor, "BulletSourceAbility")
        local owner = api.read(actor, "BulletOwnerAvatar")
        if api.valid(source) and not same(source, cast.ability) then return false end
        if api.valid(owner) and not same(owner, cast.pawn) then return false end
        if same(source, cast.ability) then return true end
        return nil
    end

    local function nearImpact(actor, position)
        if not api.valid(actor) then return false end
        local origin = actor:K2_GetActorLocation()
        local dx, dy, dz = position.X - origin.X, position.Y - origin.Y, position.Z - origin.Z
        return dx * dx + dy * dy + dz * dz <= IMPACT_NEAR_CM * IMPACT_NEAR_CM
    end

    local function castOwns(source, cast)
        local outer = source
        for _ = 1, 8 do
            if not api.valid(outer) then return false end
            if same(outer, cast.ability) or cast.crows[outer:GetAddress()] then return true end
            local getOuter = api.read(outer, "GetOuter")
            outer = type(getOuter) == "function" and getOuter(outer) or nil
        end
        return false
    end

    local function applyTimelinePalette(cast, timeline, name)
        local library = StaticFindObject(KISMET_LIBRARY)
        if not api.valid(library) then return end
        local count = 0
        timeline.Actions:ForEach(function(_, entry)
            local row = api.unwrap(entry)
            local action = row.Action
            if not api.valid(action) then return end
            local kind = action:GetClass():GetFName():ToString()
            if kind ~= PARTICLE_FRAME and kind ~= PARTICLE_ACTION then return end
            local path
            local reference = api.read(action, "NiagaraEffect")
            if reference ~= nil then
                local ok, result = pcall(function()
                    local value = library:Conv_SoftObjectReferenceToString(reference)
                    return type(value) == "string" and value or value:ToString()
                end)
                if ok and type(result) == "string" and result:sub(1, 1) == "/" then path = result end
            end
            if path and MORPH_FX[path] then
                local ok, err = pcall(function()
                    local system = api.resolve(path)
                    if api.valid(system) then
                        api.palette.tintMorphFX(cast.pawn, system, "combat " .. name)
                    else
                        api.log("firebird morph palette: asset unavailable (%s)", path)
                    end
                end)
                if not ok then api.log("firebird morph palette failed (%s)", tostring(err)) end
            end
            count = count + 1
            return count >= 16 or nil
        end)
    end

    local function impactOwner(source, cast, position)
        if not api.valid(source) then return end
        if castOwns(source, cast) then return "cast object" end
        if source:GetClass():GetFName():ToString() ~= PARTICLE_FRAME or not next(cast.crows)
            or cast.ability.bIsActive ~= true then return end

        -- Blueprint particle actions can be shared timeline objects. Match the exact action in
        -- the playing timeline and check that its spawn is near this cast's avatar or bullet.
        local task = cast.ability:GetPlayTimelineTask()
        if not api.valid(task) or not api.valid(task.Timeline) then return end
        local getArchetype = api.read(source, "GetArchetype")
        local archetype = type(getArchetype) == "function" and getArchetype(source) or nil
        local matches = false
        task.Timeline.Actions:ForEach(function(_, row)
            local action = api.unwrap(row).Action
            if same(action, source) or same(action, archetype) then matches = true; return true end
        end)
        if not matches then return end
        if nearImpact(cast.pawn, position) then return "active timeline action" end
        for _, crow in pairs(cast.crows) do
            if nearImpact(crow, position) then return "active timeline action" end
        end
    end

    local function watchImpact()
        local path = NIAGARA .. "SpawnSystemAtLocation"
        local fn = StaticFindObject(path)
        if not api.valid(fn) then return false end
        local params = {}
        fn:ForEachProperty(function(property)
            params[#params + 1] = property:GetFName():ToString()
        end)
        if params[1] ~= "WorldContextObject" or params[2] ~= "SystemTemplate"
            or params[3] ~= "Location" or params[4] ~= "Rotation" then return false end

        RegisterHook(path, function(_, ...)
            local cast = playing
            if not cast then return end
            local ok, err = pcall(function(templateArg, sourceArg, locationArg, rotationArg)
                local system = api.unwrap(templateArg)
                if not api.valid(system) then return end
                local name = system:GetFName():ToString()
                if name ~= GROUND_HIT or cast.impactQueued then return end
                local source = api.unwrap(sourceArg)
                local location, rotation = api.unwrap(locationArg), api.unwrap(rotationArg)
                local position = { X = location.X, Y = location.Y, Z = location.Z }
                local yaw = rotation.Yaw
                local owner = impactOwner(source, cast, position)
                if not owner then
                    if not cast.unmatchedImpactSeen then
                        cast.unmatchedImpactSeen = true
                        local name = api.valid(source) and source:GetFullName()
                        api.log("firebird: GroundHit world context unmatched (%s)", tostring(name))
                    end
                    return
                end
                cast.groundHitSeen = true
                if api.palette and api.palette.tintImpactBlades then
                    local tinted, why = pcall(api.palette.tintImpactBlades, cast.pawn, system, cast.key)
                    if not tinted then api.log("firebird impact blade palette failed (%s)", tostring(why)) end
                end
                cast.impactQueued = true
                local function canPlayImpact()
                    return not cast.cancelled and api.valid(cast.pawn) and api.samePlayer(cast.key)
                end
                local _, delayed = api.after(IMPACT_VFX_DELAY_MS, function()
                    if not canPlayImpact() then return end
                    local played, why = pcall(api.playOwlImpact, cast.pawn, position, yaw, cast.target)
                    if not played then api.log("firebird: tornado impact failed (%s)", tostring(why)) end
                end)
                local soundScheduled
                if api.playOwlImpactSound then
                    local _, queued = api.after(1, function()
                        if not canPlayImpact() then return end
                        api.playOwlImpactSound(cast.pawn)
                    end)
                    soundScheduled = queued
                end
                cast.impactQueued = delayed or soundScheduled
                if not delayed then api.log("firebird: tornado impact timer unavailable") end
                if cast.impactQueued then api.trace("firebird: GroundHit matched through %s", owner) end
            end, select(2, ...), select(1, ...), select(3, ...), select(4, ...))
            if not ok and not cast.impactError then
                cast.impactError = true
                api.log("owl native: GroundHit observation failed (%s)", tostring(err))
            end
        end)
        return true
    end

    local function watchVisuals()
        if watched then return end
        watched = true
        if api.playOwlImpact then
            local ok, result = pcall(watchImpact)
            if not ok or not result then
                api.log("firebird GroundHit observer unavailable (%s)", ok and "signature mismatch" or tostring(result))
            end
        end
        if type(NotifyOnNewObject) ~= "function" then return end
        for _, name in ipairs({ "BP_JueYing_Crow", "BP_JueYing_Crow_Near" }) do
            pcall(NotifyOnNewObject, BULLETS .. name .. "." .. name .. "_C", function(actor)
                local cast = playing
                if not cast then return end
                local function identify(attempt)
                    if playing ~= cast or not api.valid(actor) then return end
                    local ok, why = pcall(function()
                        local address = actor:GetAddress()
                        if cast.crows[address] then return end
                        local belongs = crowBelongsToCast(actor, cast)
                        if belongs == nil and attempt < 3 then
                            api.after(25, function() identify(attempt + 1) end)
                            return
                        end
                        if belongs ~= true then
                            if not cast.reportedCrow[address] then
                                cast.reportedCrow[address] = true
                                api.log("owl native: %s bullet ownership %s", name,
                                    belongs == false and "mismatch" or "unavailable after retries")
                            end
                            return
                        end
                        cast.crows[address] = actor
                        api.trace("owl native: %s matched temporary ability", name)
                        if not api.palette then return end
                        local mesh = api.read(actor, "SkeletalMesh")
                        if api.valid(mesh) then
                            local applied = 0
                            for i = 0, math.min(mesh:GetNumMaterials(), 8) - 1 do
                                local material = mesh:GetMaterial(i)
                                if api.valid(material) then
                                    local tinted = api.palette.material(actor, material, api.palette.clashCrow)
                                    if tinted ~= material then
                                        mesh:SetMaterial(i, tinted)
                                        if same(mesh:GetMaterial(i), tinted) then applied = applied + 1 end
                                    end
                                end
                            end
                            api.trace("firebird: %s palette read back on %d mesh slots", name, applied)
                        end
                        for _, field in ipairs({ "Niagara", "Niagara1", "Niagara2", "Niagara3" }) do
                            local component = api.read(actor, field)
                            local asset = api.valid(component) and api.read(component, "Asset")
                            if api.valid(asset) then
                                api.palette.particles(component, asset, true)
                            end
                        end
                    end)
                    if not ok then api.log("owl native: palette check failed (%s)", tostring(why)) end
                end
                api.after(1, function() identify(1) end)
            end)
        end
    end

    return function(pawn, target)
        if playing then return nil, "native Crow already active" end
        local class = api.resolve(PATH)
        local asc = api.read(pawn, "AbilitySystemComponent")
        if not api.valid(class) or not api.valid(asc) then return nil, "native class or ASC unavailable" end
        local cast = { pawn = pawn, target = target, asc = asc, crows = {}, reportedCrow = {},
            preexistingFX = {}, hiddenSmoke = {}, checkedTrails = {} }
        local function finish(cancel, reason)
            if cast.done then return end
            cast.done = true
            cast.cancelled = cancel and reason ~= "time limit"
            if playing == cast then playing = nil end
            if cast.damageProbe then api.endFirebirdDamageProbe(cast.damageProbe) end
            if cancel and api.valid(cast.ability) and cast.ability.bIsActive == true then
                pcall(function() cast.ability:K2_CancelAbility() end)
            end
            if cast.handle and api.valid(asc) and (cancel or not cast.autoRemove) then
                pcall(function() asc:ClearAbility(cast.handle) end)
            end
            restoreSmokeVisibility(cast)
            if cast.release then cast.release() end
            if api.playOwlImpact and not cast.impactQueued then
                api.log("owl native: no owned GroundHit world spawn observed")
            end
            if reason then api.log("owl native: cast ended (%s)", reason) end
        end

        local ok, why = pcall(function()
            installCostHook()
            local raw = asc:K2_GiveAbility(class, 1, -1)
            local handle = tonumber(raw.Handle)
            assert(handle and handle > 0, "temporary grant failed")
            cast.handle = { Handle = handle }
            local spec = assert(specFor(asc, cast.handle), "temporary spec unavailable")
            local instances = 0
            for _, field in ipairs({ "ReplicatedInstances", "NonReplicatedInstances" }) do
                spec[field]:ForEach(function(_, entry)
                    local ability = api.unwrap(entry)
                    if api.valid(ability) then
                        cast.ability, instances = ability, instances + 1
                    end
                end)
            end
            local ability = cast.ability
            assert(instances == 1 and ability.bIsActive == false
                and same(ability:GetClass(), class) and same(ability:GetAvatarActorFromActorInfo(), pawn),
                "temporary ability ownership mismatch")
            local outputFound
            ability.GetUltimateChargeCost:ForEachProperty(function(property)
                if property:GetFName():ToString():lower():gsub("[^%w]", "") == "ultimatechargecost" then
                    outputFound = property:GetClass():GetFName():ToString() == "IntProperty"
                end
            end)
            assert(outputFound, "native ultimate cost output unavailable")
            assert(api.valid(target) and api.equipped(pawn), "clash target or weapon changed")
            watchVisuals()
            cast.release, cast.countProtection = api.protect(pawn, 3)
            assert(cast.release, "invulnerability tag not confirmed")
            local key = api.playerKey(pawn)
            cast.key = key
            if api.startFirebirdDamageProbe then
                cast.damageProbe = api.startFirebirdDamageProbe(ability, pawn, key)
            end
            local _, timeout = api.after(CAST_LIMIT_MS, function() finish(true, "time limit") end)
            assert(timeout, "cast cleanup timer unavailable")
            playing = cast
            local function activate()
                casting = ability
                local called, accepted = pcall(function() return asc:TryActivateAbility(cast.handle, false) end)
                casting = nil
                return called and accepted == true
            end
            local accepted = activate()
            if not accepted and ability.bIsActive == false then
                local library = StaticFindObject("/Script/GameplayAbilities.Default__AbilitySystemBlueprintLibrary")
                local required = ability.ActivationRequiredTags
                if api.valid(library) and required.GameplayTags:GetArrayNum() > 0 then
                    library:AddLooseGameplayTags(pawn, required, false)
                    accepted = activate()
                    library:RemoveLooseGameplayTags(pawn, required, false)
                end
            end
            assert(accepted and ability.bIsActive == true, "native activation declined")
            local running = specFor(asc, cast.handle)
            if running then
                running.RemoveAfterActivation = true
                cast.autoRemove = running.RemoveAfterActivation == true
            end
            local lastTimeline
            local function monitor()
                if cast.done then return end
                local checked, keep = pcall(function()
                    if not api.valid(ability) or ability.bIsActive ~= true then
                        finish(false, "native ability completed")
                        return false
                    end
                    if not api.samePlayer(key) or not api.equipped(pawn) or (cast.countProtection() or 0) <= 0 then
                        finish(true, "player, weapon or protection changed")
                        return false
                    end
                    local task = ability:GetPlayTimelineTask()
                    if api.valid(task) and api.valid(task.Timeline) then
                        local name = task.Timeline:GetFName():ToString()
                        if name ~= lastTimeline then
                            lastTimeline = name
                            if cast.damageProbe then cast.damageProbe.timeline = name end
                            api.trace("owl native: timeline %s", name)
                            if api.palette then
                                local ok, err = pcall(applyTimelinePalette, cast, task.Timeline, name)
                                if not ok then api.log("firebird timeline palette failed (%s)", tostring(err)) end
                            end
                        end
                        updateWindupFX(cast, task, name)
                    end
                    return true
                end)
                if not checked then
                    finish(true, tostring(keep))
                elseif keep then
                    local _, queued = api.after(50, monitor)
                    if not queued then finish(true, "monitor timer unavailable") end
                end
            end
            local _, queued = api.after(50, monitor)
            assert(queued, "monitor timer unavailable")
        end)
        if not ok then finish(true); return nil, tostring(why) end
        return function()
            cast.cancelled = true
            finish(true, "player reset")
        end
    end, function() return playing ~= nil end
end
