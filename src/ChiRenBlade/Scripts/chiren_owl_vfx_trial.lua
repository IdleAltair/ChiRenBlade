local VFX_FOLDER = "/PBZVFXPack/VFX/BattleFX/Weapon/HeiShang/"
local NIAGARA_LIBRARY = "/Script/Niagara.Default__NiagaraFunctionLibrary"
local SHAPE_SHIFT = "NS_JueYing_ShapeShift_401"
local GROUND_HIT = "NS_JueYing_GroundHit_401"
local TORNADO_END = "NS_LongBlade_FiretornadoEnd_401"
local CLEANUP_MS = 3500
local FIRE_IMPACT =
    "/Game/Wwise/Events/SFX/Combat/Special/Hero_Special/Hun/Common/Wave_Stab_BaDao/ChiRen/ChiRen/ChiRen_New/" ..
    "SFX_Combat_Hun_ChiRen_Fire_Impact.SFX_Combat_Hun_ChiRen_Fire_Impact"

return function(api)
    local systems = {}
    if api.flameColorEnabled then api.palette = require("chiren_owl_palette")(api) end
    local function resolveSystem(name)
        local system = systems[name]
        if not api.valid(system) then
            system = api.resolve(VFX_FOLDER .. name .. "." .. name)
            if not api.valid(system) then
                api.log("firebird VFX: asset unavailable (%s)", name)
                return
            end
            systems[name] = system
        end
        return system
    end

    local function spawn(pawn, system, position, yaw)
        if not api.valid(system) then return end
        local library = StaticFindObject(NIAGARA_LIBRARY)
        if not api.valid(library) then
            api.log("firebird VFX: NiagaraFunctionLibrary unavailable")
            return
        end

        local name = system:GetFName():ToString()
        if api.palette and name == GROUND_HIT then
            local tinted, why = pcall(api.palette.tintImpactBlades, pawn, system, api.playerKey(pawn))
            if not tinted then api.log("firebird impact blade palette failed (%s)", tostring(why)) end
        end
        if api.palette and name == SHAPE_SHIFT then
            local ok, err = pcall(api.palette.tintMorphFX, pawn, system)
            if not ok then
                api.log("firebird morph palette failed (%s)", tostring(err))
            end
        end
        local component = library:SpawnSystemAtLocation(pawn, system, position,
            { Pitch = 0, Yaw = yaw, Roll = 0 }, { X = 1, Y = 1, Z = 1 }, false, true, 0, false)
        if not api.valid(component) then
            api.log("firebird VFX: spawn returned no component (%s)", name)
            return
        end

        if api.palette and name ~= TORNADO_END then
            local inspectBindings = name == GROUND_HIT or name == SHAPE_SHIFT
            local ok, err = pcall(api.palette.particles, component, system, inspectBindings)
            if not ok then api.log("owl palette: particle inspection failed (%s)", tostring(err)) end
        end
        local function cleanup()
            if not api.valid(component) then return end
            pcall(function() component:Deactivate() end)
            local ok, err = pcall(function()
                local owner = component:GetOwner()
                if api.valid(owner) then component:K2_DestroyComponent(owner) end
            end)
            if not ok then api.log("firebird VFX: cleanup failed (%s): %s", name, tostring(err)) end
        end
        local _, scheduled = api.after(CLEANUP_MS, cleanup)
        if not scheduled then
            cleanup()
            api.log("firebird VFX: component cleanup timer unavailable (%s)", name)
            return
        end
        return component
    end

    local function playImpactSound(pawn, logPrefix)
        local started = os.clock()
        local posted, id = api.playSound(FIRE_IMPACT, pawn)
        api.log("%s: ChiRen_Fire_Impact posted=%s playingId=%s post=%.1f ms",
            logPrefix, tostring(posted), tostring(id), (os.clock() - started) * 1000)
    end

    api.playOwlImpact = function(pawn, position, yaw, target)
        local system = resolveSystem(TORNADO_END)
        spawn(pawn, system, position, yaw)
        if api.igniteAtOwlImpact then api.igniteAtOwlImpact(pawn, position, target) end
    end

    api.playOwlImpactSound = function(pawn)
        playImpactSound(pawn, "firebird impact")
    end

    local function playCrow(options)
        local ok, result = pcall(require("chiren_owl_mesh_trial"), api, resolveSystem, spawn, options)
        if not ok then api.log("owl mesh trial: failed (%s)", tostring(result)); return false end
        return result == true
    end

    return require("chiren_owl_lt_trial")(api, playCrow, {
        enabled = api.owlLTEnabled,
        distance = api.owlLTDistance,
        flightSeconds = api.owlLTFlightSeconds,
    })
end
