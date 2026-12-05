local ORANGE = { G = 0.27, B = 0.02 }
local SOFTER_RED = {
    label = "deep red with softer ColorC",
    colors = {
        ColorA = { R = 0.52, G = 0.045, B = 0.015 },
        ColorC = { R = 0.25, G = 0.016, B = 0.008 },
    },
}
local FIREBIRD = {
    label = "orange core and ember-red wings",
    colors = {
        ColorA = { R = 0.62, G = 0.13, B = 0.008 },
        ColorC = { R = 0.19, G = 0.013, B = 0.004 },
    },
}
local DARKER_RED = {
    label = "Gemini 1: darker ColorC",
    colors = {
        ColorA = SOFTER_RED.colors.ColorA,
        ColorC = { R = 0.16, G = 0.007, B = 0.002 },
    },
}
local DIMMER_RED = {
    label = "Gemini 2: dimmer ColorA",
    colors = {
        ColorA = { R = 0.36, G = 0.022, B = 0.003 },
        ColorC = { R = 0.38, G = 0.025, B = 0.012 },
    },
}
local GROUND_HIT_NAME = "NS_JueYing_GroundHit_401"
local GROUND_HIT_PATH = "/PBZVFXPack/VFX/BattleFX/Weapon/HeiShang/" .. GROUND_HIT_NAME .. "." .. GROUND_HIT_NAME
local SCATTER_BIRDS = "NE_TakeOffBird_Raven_0"
local SCATTER_MATERIAL = "MI_BirdMat_Niagara"
local SCATTER_EMISSIVE_STRENGTH = 3.0
local SCATTER_SPECULAR_SCALE = 0.70
local SHAPE_SHIFT_NAME = "NS_JueYing_ShapeShift_401"
local BODY_SMOKE_NAME = "NS_ShaQiEnd_001_Smoke"
local BODY_TRAIL_NAME = "NS_ShaQiEnd_001_Trail"
local MORPH_PATHS = {
    [SHAPE_SHIFT_NAME] = "/PBZVFXPack/VFX/BattleFX/Weapon/HeiShang/" .. SHAPE_SHIFT_NAME .. "." .. SHAPE_SHIFT_NAME,
    [BODY_SMOKE_NAME] = "/PBZVFXPack/VFX/BattleFX/Hun/" .. BODY_SMOKE_NAME .. "." .. BODY_SMOKE_NAME,
    [BODY_TRAIL_NAME] = "/PBZVFXPack/VFX/BattleFX/Hun/" .. BODY_TRAIL_NAME .. "." .. BODY_TRAIL_NAME,
}
local SHAPE_SHIFT_MATERIALS = {
    NE_Ring_01_0 = "MI_FX_B_SmokeRing_201_B",
}
local RING_SMOKE = {
    emitter = "SmokeRound001_0", material = "MI_FX_B2_Smoke_002_T",
    rgb = { 1.58, 0.23, 0.026 },
}
local BODY_TRAIL = {
    emitter = "Empty_0", material = "MI_FX_B1_Trail_001_T",
    rgb = { 2.0, 1.35, 0.02 },
}
local SMOKE_ADDITIVE_MATERIAL = "/PBZVFXPack/VFX/A_Materials/Common/AddMaster_001/" ..
    "MI_FX_A1_BlankWhite_001_F.MI_FX_A1_BlankWhite_001_F"
local SMOKE_MAIN_TEXTURES = { "MainTex", "MainTex_0", "MainTex_1", "MainTexture", "Main_Texture", "Main_Tex" }
local SMOKE_DETAIL_TEXTURES = { "Mask", "MaskTex", "MaskTexture", "Turbulence", "TurbulenceTex", "TurbulenceMap" }
local SMOKE_UV_PARAMETERS = { "ChannelPicker", "MainTex_ST" }
local BLADE_RENDERERS = {
    Blade_0 = "MI_FX_BS1_BaiShan_Blade_101_L",
    Blade002_0 = "MI_FX_BS1_Blade_401_B",
    Empty002_2 = "MI_FX_BS1_Blade_001_B",
    Empty004_0 = "MI_FX_BS1_Blade_001_B",
}
local RED_EDGE = { R = 0.75, G = 0.075, B = 0.012 }
local ORANGE_BODY = { R = 1.40, G = 0.34, B = 0.025 }
local GOLD_CORE = { R = 1.75, G = 1.05, B = 0.16 }
local IMPACT_BLADE = {
    label = "impact blade orange-gold-red",
    colors = {
        Main_Color_0 = RED_EDGE, Main_Color_1 = ORANGE_BODY, Main_Color_2 = GOLD_CORE,
        Color_R = ORANGE_BODY, Color_G = RED_EDGE, Color_B = GOLD_CORE,
    },
}
local WARM_SMOKE = {
    label = "brighter red and orange smoke",
    colors = {
        Color = { R = 1.30, G = 0.30, B = 0.038 },
        Main_Color = { R = 1.30, G = 0.30, B = 0.038 },
        Main_Color_0 = { R = 0.72, G = 0.12, B = 0.018 },
        Main_Color_1 = { R = 1.45, G = 0.34, B = 0.040 },
        Main_Color_2 = { R = 1.60, G = 0.48, B = 0.060 },
    },
}

return function(api)
    local reported = {}
    local function field(object, key)
        if object == nil then return nil end
        local ok, value = pcall(function() return object[key] end)
        if ok then return value end
        return nil
    end

    local function each(entries, limit, callback)
        local visit = field(entries, "ForEach")
        if type(visit) ~= "function" then return end
        local count = 0
        visit(entries, function(_, ref)
            count = count + 1
            callback(api.unwrap(ref))
            return count >= limit or nil
        end)
    end

    local function report(asset, label, details)
        local name = asset:GetFullName()
        if reported[name] then return end
        reported[name] = true
        api.log("owl palette: %s %s (%s)", label, name, details)
    end

    local function material(owner, source, sample)
        if sample and not sample.colors then return source end
        local library = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary")
        if not api.valid(library) then return source end
        local dynamic
        local parent, seen, names, confirmed = source, {}, {}, {}
        for _ = 1, 6 do
            if not api.valid(parent) then break end
            each(field(parent, "VectorParameterValues"), 64, function(row)
                local info = row.ParameterInfo
                local name = info.Name:ToString()
                local key = name .. "/" .. tostring(info.Association) .. "/" .. tostring(info.Index)
                if seen[key] then return end
                seen[key] = true
                names[#names + 1] = key
                local value = row.ParameterValue
                local rgb = sample and sample.colors[name]
                if sample then
                    if not rgb then return end
                elseif value.R <= 0.001 or value.R <= value.G * 1.25 or value.R < value.B * 0.85 then
                    return
                end
                local parameter = { Name = info.Name, Association = info.Association, Index = info.Index }
                pcall(function()
                    if not api.valid(dynamic) then
                        dynamic = library:CreateDynamicMaterialInstance(owner, source, FName("None"), 0)
                    end
                    if not api.valid(dynamic) then return end
                    local color = { R = rgb and rgb.R or value.R,
                        G = rgb and rgb.G or value.R * ORANGE.G,
                        B = rgb and rgb.B or value.R * ORANGE.B, A = value.A }
                    local check
                    if tonumber(info.Association) == 0 then
                        dynamic:SetVectorParameterValue(info.Name, color)
                        check = dynamic:K2_GetVectorParameterValue(info.Name)
                    else
                        dynamic:SetVectorParameterValueByInfo(parameter, color)
                        check = dynamic:K2_GetVectorParameterValueByInfo(parameter)
                    end
                    if math.abs(check.R - color.R) < 0.001 and math.abs(check.G - color.G) < 0.001
                        and math.abs(check.B - color.B) < 0.001 and math.abs(check.A - color.A) < 0.001 then
                        confirmed[#confirmed + 1] = name
                    end
                end)
            end)
            parent = field(parent, "Parent")
        end
        if sample then
            api.log("owl palette trial: %s %s confirmed writes=%d (%s)",
                sample.label, source:GetFullName(), #confirmed, table.concat(confirmed, ", "))
        else
            report(source, "material", string.format("%d confirmed writes; parameters %s",
                #confirmed, #names > 0 and table.concat(names, ", ") or "none exposed"))
        end
        return #confirmed > 0 and dynamic or source
    end

    local function visitRenderers(asset, path, visit)
        local seen = {}
        each(field(asset, "EmitterHandles"), 32, function(handle)
            local emitter = field(field(handle, "VersionedInstance"), "Emitter")
            if not api.valid(emitter) then emitter = field(handle, "StatelessEmitter") end
            if not api.valid(emitter) then return end
            local name = emitter:GetFName():ToString()
            local prefix = path .. ":" .. name .. "."
            local function visitOnce(renderer)
                if not api.valid(renderer) then return end
                local objectPath = renderer:GetFullName():match("^%S+ (.+)$")
                if not objectPath or objectPath:sub(1, #prefix) ~= prefix then return end
                local address = renderer:GetAddress()
                if seen[address] then return end
                seen[address] = true
                visit(renderer, name)
            end
            each(field(emitter, "RendererProperties"), 12, visitOnce)
            each(field(emitter, "VersionData"), 4, function(version)
                each(field(version, "RendererProperties"), 12, visitOnce)
            end)
        end)
    end

    local function tintScatterMaterial(owner, source)
        local library = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary")
        if not api.valid(library) then return source end
        local dynamic = library:CreateDynamicMaterialInstance(owner, source, FName("None"), 0)
        if not api.valid(dynamic) then return source end
        local emissive = FName("EmissiveStrength")
        local specular = FName("Specular")
        local originalEmissive = dynamic:K2_GetScalarParameterValue(emissive)
        local originalSpecular = dynamic:K2_GetScalarParameterValue(specular)
        if type(originalEmissive) ~= "number" or type(originalSpecular) ~= "number" then
            api.log("firebird scatter palette: scalar parameters unavailable")
            return source
        end
        local specularValue = originalSpecular * SCATTER_SPECULAR_SCALE
        dynamic:SetScalarParameterValue(emissive, SCATTER_EMISSIVE_STRENGTH)
        dynamic:SetScalarParameterValue(specular, specularValue)
        local actualEmissive = dynamic:K2_GetScalarParameterValue(emissive)
        local actualSpecular = dynamic:K2_GetScalarParameterValue(specular)
        if type(actualEmissive) ~= "number" or type(actualSpecular) ~= "number"
            or math.abs(actualEmissive - SCATTER_EMISSIVE_STRENGTH) >= 0.001
            or math.abs(actualSpecular - specularValue) >= 0.001 then
            api.log("firebird scatter palette: scalar readback mismatch (EmissiveStrength=%s, Specular=%s)",
                tostring(actualEmissive), tostring(actualSpecular))
            return source
        end
        api.log("firebird scatter palette: EmissiveStrength %.3f -> %.3f, Specular %.3f -> %.3f",
            originalEmissive, actualEmissive, originalSpecular, actualSpecular)
        return dynamic
    end

    local bladeAssetAddress, bladePlayer
    local function tintImpactBlades(owner, asset, playerKey)
        if not api.valid(owner) or not api.valid(asset) or asset:GetFullName() ~= "NiagaraSystem " .. GROUND_HIT_PATH then return end
        local address = asset:GetAddress()
        if address == bladeAssetAddress and playerKey == bladePlayer then return end

        local matched, applied, scatterMatched, scatterApplied = 0, 0, 0, 0
        visitRenderers(asset, GROUND_HIT_PATH, function(renderer, name)
            if field(renderer, "bOverrideMaterials") ~= true then return end
            local scatter = name == SCATTER_BIRDS
            local expected = scatter and SCATTER_MATERIAL or BLADE_RENDERERS[name]
            if not expected then return end
            local overrides = field(renderer, "OverrideMaterials")
            local getCount = field(overrides, "GetArrayNum")
            if type(getCount) ~= "function" then return end
            for i = 1, math.min(getCount(overrides), 12) do
                local source = field(overrides[i], "ExplicitMat")
                if api.valid(source) and source:GetFName():ToString() == expected then
                    if scatter then scatterMatched = scatterMatched + 1 else matched = matched + 1 end
                    local tinted
                    if scatter then
                        local ok, result = pcall(tintScatterMaterial, owner, source)
                        if not ok then
                            api.log("firebird scatter palette failed (%s)", tostring(result))
                            return
                        end
                        tinted = result
                    else
                        tinted = material(owner, source, IMPACT_BLADE)
                    end
                    if tinted:GetAddress() ~= source:GetAddress() then
                        -- The renderer holds the MID for the lifetime of this loaded system.
                        overrides[i].ExplicitMat = tinted
                        local readback = overrides[i].ExplicitMat
                        if api.valid(readback) and readback:GetAddress() == tinted:GetAddress() then
                            if scatter then scatterApplied = scatterApplied + 1 else applied = applied + 1 end
                        end
                    end
                end
            end
        end)
        api.log("firebird impact blades: orange-gold-red, %d/%d renderer material slots read back", applied, matched)
        api.log("firebird scatter palette: %d/%d renderer material slots read back", scatterApplied, scatterMatched)
        if applied == matched and scatterApplied == scatterMatched and applied + scatterApplied > 0 then
            bladeAssetAddress, bladePlayer = address, playerKey
        end
    end

    local function morphParameters(source, property)
        local values = {}
        for _ = 1, 6 do
            if not api.valid(source) then break end
            each(field(source, property), 64, function(row)
                local info = row.ParameterInfo
                if tonumber(info.Association) ~= 0 then return end
                local name = info.Name:ToString()
                if values[name] == nil then values[name] = row.ParameterValue end
            end)
            source = field(source, "Parent")
        end
        return values
    end

    local function makeAdditiveSmoke(owner, source, rgb)
        local template = api.resolve(SMOKE_ADDITIVE_MATERIAL)
        if not api.valid(template) then return nil, "additive template unavailable" end
        local library = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary")
        if not api.valid(library) then return nil, "material library unavailable" end
        -- The effective texture can come from the cooked parent and be absent from instance overrides.
        local sourceInstance = library:CreateDynamicMaterialInstance(owner, source, FName("None"), 0)
        if not api.valid(sourceInstance) then return nil, "original material reader unavailable" end
        local textures = morphParameters(source, "TextureParameterValues")
        local mainTexture, mainName, mainOrigin
        for _, name in ipairs(SMOKE_MAIN_TEXTURES) do
            local texture = sourceInstance:K2_GetTextureParameterValue(FName(name))
            if api.valid(texture) then
                mainTexture, mainName, mainOrigin = texture, name, "effective"
                break
            elseif api.valid(textures[name]) then
                mainTexture, mainName, mainOrigin = textures[name], name, "override"
                break
            end
        end
        if not mainTexture then
            local names = {}
            for name in pairs(textures) do names[#names + 1] = name end
            table.sort(names)
            return nil, "original texture lookup found no match; overrides=" .. table.concat(names, ",")
        end
        local dynamic = library:CreateDynamicMaterialInstance(owner, template, FName("None"), 0)
        if not api.valid(dynamic) then return nil, "additive instance unavailable" end

        local targetName
        for _, candidate in ipairs(SMOKE_MAIN_TEXTURES) do
            local parameter = FName(candidate)
            if api.valid(dynamic:K2_GetTextureParameterValue(parameter)) then targetName = parameter; break end
        end
        if not targetName then return nil, "additive main texture parameter unavailable" end
        dynamic:SetTextureParameterValue(targetName, mainTexture)
        local actualTexture = dynamic:K2_GetTextureParameterValue(targetName)
        if not api.valid(actualTexture) or actualTexture:GetAddress() ~= mainTexture:GetAddress() then
            return nil, "main texture readback mismatch"
        end
        local copied = {}
        for _, name in ipairs(SMOKE_DETAIL_TEXTURES) do
            local texture = sourceInstance:K2_GetTextureParameterValue(FName(name))
            if api.valid(texture) then textures[name] = texture end
        end
        local targetTextureName = targetName:ToString()
        for name, texture in pairs(textures) do
            if name ~= mainName and name ~= targetTextureName and api.valid(texture) then
                local parameter = FName(name)
                if api.valid(dynamic:K2_GetTextureParameterValue(parameter)) then
                    dynamic:SetTextureParameterValue(parameter, texture)
                    local actual = dynamic:K2_GetTextureParameterValue(parameter)
                    if api.valid(actual) and actual:GetAddress() == texture:GetAddress() then
                        copied[#copied + 1] = name
                    end
                end
            end
        end
        table.sort(copied)

        local original = morphParameters(source, "VectorParameterValues")
        for _, name in ipairs(SMOKE_UV_PARAMETERS) do
            local value = original[name]
            if value then
                dynamic:SetVectorParameterValue(FName(name), { R = value.R, G = value.G, B = value.B, A = value.A })
            end
        end
        local maskChannel = original.MaskChannel
        if maskChannel then
            dynamic:SetVectorParameterValue(FName("MaskChannel"),
                { R = maskChannel.R, G = maskChannel.G, B = maskChannel.B, A = maskChannel.A })
        end
        local alpha = original.Main_Color_1 and original.Main_Color_1.A or 1
        local color = { R = rgb[1], G = rgb[2], B = rgb[3], A = alpha }
        -- The additive template can inherit its tint, like its main texture.
        for _, name in ipairs({ "Main_Color_1", "Main_Color_2" }) do
            local parameter = FName(name)
            dynamic:SetVectorParameterValue(parameter, color)
            local actual = dynamic:K2_GetVectorParameterValue(parameter)
            if not actual or math.abs(actual.R - color.R) > 0.001 or math.abs(actual.G - color.G) > 0.001
                or math.abs(actual.B - color.B) > 0.001 or math.abs(actual.A - color.A) > 0.001 then
                return nil, name .. " readback mismatch on " .. template:GetFullName()
                    .. " after copying " .. mainTexture:GetFullName()
            end
        end
        return dynamic, string.format("texture=%s (%s) %s->%s RGBA=(%.2f,%.2f,%.3f,%.2f) other textures=%s",
            mainTexture:GetFullName(), mainOrigin, mainName, targetName:ToString(), color.R, color.G, color.B, color.A,
            #copied > 0 and table.concat(copied, ",") or "none")
    end

    local function tintAttachedTrail(component)
        local count = component:GetNumMaterials()
        if type(count) ~= "number" then return end
        for index = 0, math.min(count, 16) - 1 do
            local source = component:GetMaterial(index)
            if api.valid(source) and source:GetFName():ToString() == BODY_TRAIL.material then
                local tinted, detail = makeAdditiveSmoke(component, source, BODY_TRAIL.rgb)
                if not api.valid(tinted) then
                    api.trace("firebird live trail: %s", tostring(detail))
                    return
                end
                component:SetMaterial(index, tinted)
                local actual = component:GetMaterial(index)
                api.trace("firebird live trail: slot %d readback=%s", index,
                    tostring(api.valid(actual) and actual:GetAddress() == tinted:GetAddress()))
                return
            end
            local parent = field(source, "Parent")
            if api.valid(parent) and parent:GetFName():ToString() == "MI_FX_A1_BlankWhite_001_F"
                and type(field(source, "SetVectorParameterValue")) == "function" then
                for _, name in ipairs({ "Main_Color_1", "Main_Color_2" }) do
                    local parameter = FName(name)
                    local color = source:K2_GetVectorParameterValue(parameter)
                    source:SetVectorParameterValue(parameter, {
                        R = BODY_TRAIL.rgb[1], G = BODY_TRAIL.rgb[2], B = BODY_TRAIL.rgb[3], A = color.A,
                    })
                    local actual = source:K2_GetVectorParameterValue(parameter)
                    api.trace("firebird live trail: slot %d %s RGB=(%.2f,%.2f,%.3f)", index, name,
                        actual.R, actual.G, actual.B)
                end
                return
            end
        end
    end

    local morphApplied, morphRoutes = {}, {}
    local function tintMorphFX(owner, asset, route)
        if not api.valid(owner) or not api.valid(asset) then return end
        local name = asset:GetFName():ToString()
        if name ~= SHAPE_SHIFT_NAME and name ~= BODY_TRAIL_NAME then return end
        local additive = name == BODY_TRAIL_NAME and BODY_TRAIL or RING_SMOKE
        local path = MORPH_PATHS[name]
        if asset:GetFullName() ~= "NiagaraSystem " .. path then return end
        local address = asset:GetAddress()
        route = route or "preview"
        if morphApplied[name] == address then
            local key = name .. "|" .. route
            if morphRoutes[key] ~= address then
                morphRoutes[key] = address
                api.log("firebird smoke material: %s | %s | additive renderer already applied", route, name)
            end
            return true
        end
        local smokeApplied = false
        local matched, applied = 0, 0
        visitRenderers(asset, path, function(renderer, emitter)
            local useAdditive = emitter == additive.emitter
            local expected = useAdditive and additive.material or name == SHAPE_SHIFT_NAME and SHAPE_SHIFT_MATERIALS[emitter]
            if not expected then return end
            local function replace(slot, fieldName)
                local source = field(slot, fieldName)
                if not api.valid(source) then return end
                if source:GetFName():ToString() ~= expected then return end
                matched = matched + 1
                local tinted, detail
                if useAdditive then
                    local ok
                    ok, tinted, detail = pcall(makeAdditiveSmoke, owner, source, additive.rgb)
                    if not ok or not api.valid(tinted) then
                        api.log("firebird smoke material: %s | %s | %s | original retained (%s)",
                            route, name, emitter, tostring(ok and detail or tinted))
                        return
                    end
                else
                    tinted = material(owner, source, WARM_SMOKE)
                end
                if tinted:GetAddress() == source:GetAddress() then return end
                slot[fieldName] = tinted
                local readback = field(slot, fieldName)
                if api.valid(readback) and readback:GetAddress() == tinted:GetAddress() then
                    applied = applied + 1
                    if useAdditive then
                        smokeApplied = true
                        api.log("firebird smoke material: %s | %s | %s | additive renderer read back | %s",
                            route, name, emitter, detail)
                    end
                end
            end
            replace(renderer, "Material")
            if field(renderer, "bOverrideMaterials") ~= true then return end
            local overrides = field(renderer, "OverrideMaterials")
            local getCount = field(overrides, "GetArrayNum")
            if type(getCount) ~= "function" then return end
            for index = 1, math.min(getCount(overrides), 12) do
                replace(overrides[index], "ExplicitMat")
            end
        end)
        if smokeApplied and applied == matched then
            morphApplied[name] = address
            morphRoutes[name .. "|" .. route] = address
        end
        api.log("firebird morph palette: %s | %s %d/%d renderer material slots read back", route, name, applied, matched)
        return morphApplied[name] == address
    end

    local function tintRendererBindings(component, asset, exposedNames)
        local seen = {}
        local function bind(source, binding)
            local parameter = field(binding, "Parameter")
            local fname = field(parameter, "Name")
            local toString = field(fname, "ToString")
            if type(toString) ~= "function" then return end
            local name = toString(fname)
            if seen[name] or not exposedNames[name] or not api.valid(source) then return end
            local tinted = material(component, source)
            if tinted == source then return end
            component:SetVariableMaterial(fname, tinted)
            seen[name] = true
        end

        local function visit(renderer)
            if not api.valid(renderer) then return end
            local source = field(renderer, "Material")
            bind(source, field(renderer, "MaterialUserParamBinding"))
            if field(renderer, "bOverrideMaterials") == true then
                each(field(renderer, "OverrideMaterials"), 12, function(row)
                    local explicit = field(row, "ExplicitMat")
                    bind(explicit, field(row, "UserParamBinding"))
                end)
            end
        end

        each(field(asset, "EmitterHandles"), 24, function(handle)
            local emitter = field(field(handle, "VersionedInstance"), "Emitter")
            if not api.valid(emitter) then return end
            each(field(emitter, "VersionData"), 4, function(version)
                each(field(version, "RendererProperties"), 12, visit)
            end)
        end)
    end

    local function particles(component, asset, tintBindings)
        local ok, slots = pcall(function() return component:GetNumMaterials() end)
        if ok and type(slots) == "number" then
            for i = 0, math.min(slots, 16) - 1 do
                local original = component:GetMaterial(i)
                if api.valid(original) then
                    local tinted = material(component, original)
                    if tinted:GetAddress() ~= original:GetAddress() then
                        component:SetMaterial(i, tinted)
                    end
                end
            end
        end
        if tintBindings then
            local exposedNames = {}
            each(field(field(asset, "ExposedParameters"), "SortedParameterOffsets"), 64, function(row)
                exposedNames[row.Name:ToString()] = true
            end)
            if next(exposedNames) then tintRendererBindings(component, asset, exposedNames) end
        end
    end

    return { material = material, particles = particles,
        tintImpactBlades = tintImpactBlades, tintMorphFX = tintMorphFX, tintAttachedTrail = tintAttachedTrail,
        clashCrow = DIMMER_RED, darkerRed = DARKER_RED, softerRed = SOFTER_RED, orangeCore = FIREBIRD }
end
