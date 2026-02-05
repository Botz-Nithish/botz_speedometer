local Bridge = exports['community_bridge']:Bridge()

-- Localize frequently used natives / functions
local GetResourceKvpString, GetResourceKvpInt = GetResourceKvpString, GetResourceKvpInt
local SetResourceKvp, SetResourceKvpInt = SetResourceKvp, SetResourceKvpInt
local CreateThread, Wait, RegisterCommand = CreateThread, Wait, RegisterCommand
local IsPedInAnyVehicle, GetVehiclePedIsIn, GetPedInVehicleSeat = IsPedInAnyVehicle, GetVehiclePedIsIn, GetPedInVehicleSeat
local GetEntityCoords, GetEntityHeading, GetGameplayCamCoord = GetEntityCoords, GetEntityHeading, GetGameplayCamCoord
local World3dToScreen2d, DrawSprite, DoesEntityExist = World3dToScreen2d, DrawSprite, DoesEntityExist
local math_abs, math_floor, math_rad, math_max, math_min, math_sqrt = math.abs, math.floor, math.rad, math.max, math.min, math.sqrt
local table_unpack = table.unpack

local dui --[[@class Dui]]
local isVisible = false
local useMph = Config.useMph
local seatbeltOn = false
local lastVehicle
local drawEnabled = false
local baseW, baseH = Config.baseW, Config.baseH
local distRef = Config.distRef
local minScale, maxScale = Config.minScale, Config.maxScale
local lastPayload, lastSend = nil, 0
local SEND_INTERVAL_MS = 200
local FORCE_SEND_MS = 1000
local CHANGE_THRESHOLDS = {
    speed = 1,
    fuel = 1,
    health = 1,
    rpm = 0.02
}

-- crash detection state
local prevSpeedUnits = 0.0
local lastCrashTime = 0
local crashCooldown = 3000 -- ms between eject checks to avoid double-eject
-- add persistent smoothing state
local lastAttachZ, lastSx, lastSy = nil, nil, nil

-- Cache conversion factors to avoid repeated multiplication calls
local MPS_TO_KPH = 3.6
local MPS_TO_MPH = 2.236936

local function loadSettings()
    local savedRight = tonumber(GetResourceKvpString("vehhud_rightOffset"))
    local savedUp = tonumber(GetResourceKvpString("vehhud_upOffset"))
    local savedUnit = GetResourceKvpInt("vehhud_useMph")

    Config.rightOffset = savedRight or Config.rightOffset
    Config.upOffset = savedUp or Config.upOffset
    useMph = (savedUnit == 1) or Config.useMph
end

local function saveSettings(rightOffset, upOffset, mph)
    SetResourceKvp("vehhud_rightOffset", tostring(rightOffset))
    SetResourceKvp("vehhud_upOffset", tostring(upOffset))
    SetResourceKvpInt("vehhud_useMph", mph and 1 or 0)
end

-- Settings menu (unchanged logic but localize lib var)
local function openSettingsDialog()
    if not lib or not lib.inputDialog then
        lib.notify({ title = 'ox_lib not found', type = 'error' })
        return
    end

    local input = lib.inputDialog('HUD Settings', {
        { type = 'slider', label = 'Right Offset', min = -2.0, max = 2.0, step = 0.01, default = Config.rightOffset },
        { type = 'slider', label = 'Up Offset', min = -2.0, max = 2.0, step = 0.01, default = Config.upOffset },
        { type = 'select', label = 'Speed Unit', options = {
            { value = 'kph', label = 'KPH' },
            { value = 'mph', label = 'MPH' }
        }, default = useMph and 'mph' or 'kph' }
    })

    if input then
        local rightOffset, upOffset, unit = input[1], input[2], input[3]
        Config.rightOffset = rightOffset
        Config.upOffset = upOffset
        useMph = (unit == 'mph')

        saveSettings(rightOffset, upOffset, useMph)

        if dui then dui:sendMessage({ unit = useMph and 'MPH' or 'KPH' }) end
        lib.notify({ title = 'HUD Settings Saved', type = 'success' })
    else
        lib.notify({ title = 'Settings Cancelled', type = 'error' })
    end
end

RegisterCommand("hudsettings", function() openSettingsDialog() end, false)

CreateThread(function() loadSettings() end)

local function isDrivingVehicle(ped)
    if not IsPedInAnyVehicle(ped, false) then return false end
    local veh = GetVehiclePedIsIn(ped, false)
    return GetPedInVehicleSeat(veh, -1) == ped
end

local function getVehicleStats(veh)
    local speedMps = GetEntitySpeed(veh)
    local speed = useMph and (speedMps * MPS_TO_MPH) or (speedMps * MPS_TO_KPH)
    local gear = GetVehicleCurrentGear(veh)
    local gearText = (gear == 0 or IsVehicleStopped(veh)) and 'N' or tostring(gear)

    local healthRaw = GetVehicleBodyHealth(veh)
    local health = math_floor(math_max(0, math_min(100, (healthRaw - 0) / 10)))

    local fuel = Bridge.Fuel.GetFuel(veh) or 0.0

    return {
        speed = speed,
        unit = useMph and 'MPH' or 'KPH',
        gear = gearText,
        fuel = fuel,
        rpm = GetVehicleCurrentRpm(veh) or 0.0,
        health = health,
        seatbelt = seatbeltOn
    }
end

local function showHud(show)
    if not dui then return end
    isVisible = show
    dui:sendMessage({ display = show })
    drawEnabled = show
end

local function createDui()
    if dui then return end
    dui = lib.dui:new({
        url = ("nui://%s/web/index.html"):format(cache.resource),
        width = 512,
        height = 512,
        debug = false
    })
end

local function destroyDui()
    if not dui then return end
    dui:remove()
    dui = nil
    isVisible = false
    drawEnabled = false
end

local function toggleSeatbelt()
    seatbeltOn = not seatbeltOn
    if dui then
        dui:sendMessage({ seatbelt = seatbeltOn, seatbeltSound = Config.playSeatbeltSound, volume = Config.seatbeltVolume })
    end
end

local function toggleUnits()
    useMph = not useMph
    if dui then dui:sendMessage({ unit = useMph and 'MPH' or 'KPH' }) end
end

if Config.Seatbelt.enabled then
    RegisterCommand(Config.Seatbelt.command, function() toggleSeatbelt() end, false)
    RegisterKeyMapping('seatbelt', 'Toggle Seatbelt', 'keyboard', Config.Seatbelt.key)
end

RegisterCommand(Config.UnitSwitchCommand, function() toggleUnits() end, false)

-- Single adaptive main thread: handles visibility, create/destroy, payload sending, and drawing
CreateThread(function()
    local updateTick = 200 -- check driving / create dui interval
    local sendInterval = SEND_INTERVAL_MS
    local forceInterval = FORCE_SEND_MS
    local lastDrivingCheck = 0

    while true do
        local now = GetGameTimer()
        local ped = cache.ped or PlayerPedId()
        local driving = isDrivingVehicle(ped)

        -- Driving/visibility logic (run every updateTick ms)
        if now - lastDrivingCheck >= updateTick then
            lastDrivingCheck = now
            if driving then
                local veh = GetVehiclePedIsIn(ped, false)
                if not dui then createDui() end
                if not isVisible then showHud(true) end
                lastVehicle = veh
            else
                if isVisible then showHud(false) end
                lastVehicle = nil
            end
        end

        -- If HUD should be drawn and we have a vehicle, do drawing + sending logic
        if drawEnabled and dui and lastVehicle and DoesEntityExist(lastVehicle) then
            -- Update/send stats if interval passed
            if now - lastSend >= sendInterval then
                local data = getVehicleStats(lastVehicle)
                local shouldSend = false

                if not lastPayload then
                    shouldSend = true
                else
                    if math_abs((data.speed or 0) - (lastPayload.speed or 0)) >= CHANGE_THRESHOLDS.speed then shouldSend = true end
                    if math_abs((data.fuel or 0) - (lastPayload.fuel or 0)) >= CHANGE_THRESHOLDS.fuel then shouldSend = true end
                    if math_abs((data.health or 0) - (lastPayload.health or 0)) >= CHANGE_THRESHOLDS.health then shouldSend = true end
                    if math_abs((data.rpm or 0) - (lastPayload.rpm or 0)) >= CHANGE_THRESHOLDS.rpm then shouldSend = true end
                    if (data.gear or '') ~= (lastPayload.gear or '') then shouldSend = true end
                    if (data.unit or '') ~= (lastPayload.unit or '') then shouldSend = true end
                    if (data.seatbelt or false) ~= (lastPayload.seatbelt or false) then shouldSend = true end
                    if not shouldSend and (now - lastSend) >= forceInterval then shouldSend = true end
                end

                if shouldSend then
                    lastPayload = data
                    -- round only for network / NUI size reasons
                    lastPayload.speed = math_floor((lastPayload.speed or 0) + 0.5)
                    lastPayload.fuel = math_floor((lastPayload.fuel or 0) + 0.5)
                    lastPayload.health = math_floor((lastPayload.health or 0) + 0.5)
                    dui:sendMessage(lastPayload)
                    lastSend = now
                end
            end

            -- seatbelt crash / eject detection (improved: move ped out then apply stronger force)
            do
                local speedMps = GetEntitySpeed(lastVehicle)
                local speedUnits = (useMph and (speedMps * MPS_TO_MPH) or (speedMps * MPS_TO_KPH))
                local decel = prevSpeedUnits - speedUnits -- positive when vehicle slowed down
                local decelThreshold = 25.0 -- tune as needed
                local minSpeed = (Config.Seatbelt and Config.Seatbelt.speed) or 150

                if speedUnits >= minSpeed
                    and decel >= decelThreshold
                    and not seatbeltOn
                    and (GetGameTimer() - lastCrashTime) > crashCooldown
                then
                    lastCrashTime = GetGameTimer()

                    -- forward/right vectors from vehicle
                    local fx, fy, fz = table_unpack(GetEntityForwardVector(lastVehicle))
                    local rightX, rightY = fy, -fx

                    -- pick side (Config.invertSide flips)
                    local sideMul = Config.invertSide and -1 or 1

                    -- compute eject spawn point slightly outside vehicle (forward, right, up)
                    local fOffset = (Config.forwardOffset or 0.5) + 0.35
                    local rOffset = (Config.rightOffset or 1.1) + 0.45
                    local uOffset = (Config.upOffset or 0.35) + 0.6
                    local ex, ey, ez = table_unpack(GetOffsetFromEntityInWorldCoords(lastVehicle, fOffset, sideMul * rOffset, uOffset))

                    -- try to clear tasks and teleport ped slightly outside the vehicle so force sends them away
                    ClearPedTasksImmediately(ped)
                    SetEntityCoordsNoOffset(ped, ex, ey, ez, false, false, false)
                    Wait(30)

                    -- ragdoll and apply strong force scaled by decel (tune multipliers)
                    SetPedToRagdoll(ped, 4000, 4000, 0, false, false, false)
                    local forceMul = math_min(350.0, decel * 7.0) -- larger multiplier for more "fly" effect
                    local lateral = 0.45 -- side force portion
                    local upForce = math_max(12.0, forceMul * 0.9)

                    -- apply combined forward + lateral + upward impulse
                    ApplyForceToEntity(ped, 1,
                        fx * forceMul + rightX * forceMul * lateral,
                        fy * forceMul + rightY * forceMul * lateral,
                        upForce,
                        0.0, 0.0, 0.0,
                        0, true, true, true, true, true)

                    -- also set velocity to make the motion immediate (tweak scale)
                    SetEntityVelocity(ped, fx * (forceMul * 0.03), fy * (forceMul * 0.03), upForce * 0.04)

                    -- optional: play sound or camera shake here
                end

                prevSpeedUnits = speedUnits
            end

            -- Drawing: compute position and draw sprite with cached values
            local driver = GetPedInVehicleSeat(lastVehicle, -1)
            if driver and driver ~= 0 then
                local rightOffset = Config.rightOffset
                local upOffset = Config.upOffset
                local px, py, pz = table_unpack(GetEntityCoords(driver, false))
                local heading = GetEntityHeading(lastVehicle)
                local rad = math_rad(heading)
                local forwardX = -math.sin(rad)
                local forwardY =  math.cos(rad)
                local rightX =  forwardY
                local rightY = -forwardX
                local attachPosX = px + rightX * rightOffset
                local attachPosY = py + rightY * rightOffset
                local attachPosZ = pz + upOffset

                local onScreen, sx, sy = World3dToScreen2d(attachPosX, attachPosY, attachPosZ)
                if onScreen then
                    local cam = GetGameplayCamCoord()
                    local dx, dy, dz = attachPosX - cam.x, attachPosY - cam.y, attachPosZ - cam.z
                    local dist = math_sqrt(dx*dx + dy*dy + dz*dz)
                    local scaleFactor = distRef / math_max(1.0, dist)
                    local w = math_max(minScale, math_min(maxScale, baseW * scaleFactor))
                    local h = math_max(minScale, math_min(maxScale, baseH * scaleFactor))
                    DrawSprite(dui.dictName, dui.txtName, sx, sy, w, h, 0.0, 255, 255, 255, 220)
                end
            end

            Wait(0)
        else
            -- reset prevSpeedUnits when not in vehicle
            prevSpeedUnits = 0.0
            Wait(250)
        end
    end
end)

