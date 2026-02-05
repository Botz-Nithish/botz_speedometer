Config = {}

-- Units and toggles
Config.useMph = false  --Set True if you want to use MPH
Config.UnitSwitchCommand = 'speedunit'

-- DUI placement relative to driver ped
Config.rightOffset = 1.10
Config.upOffset = 0.35
Config.forwardOffset = 0.50


-- DUI sprite scaling
Config.baseW = 0.14
Config.baseH = 0.22
Config.distRef = 15.0
Config.minScale = 0.10
Config.maxScale = 0.30
Config.invertSide = true
-- Thresholds for dynamic colors (percent)
Config.fuelThresholds = { low = 30, mid = 60 }
Config.healthThresholds = { low = 30, mid = 60 }
Config.rpmThresholds = { mid = 60, high = 85 }

-- Seatbelt sounds
Config.playSeatbeltSound = true
Config.seatbeltVolume = 1.0

Config.Seatbelt = {
    enabled = true,
    key = 'B',
    command = 'seatbelt',
    volume = 1.0,
    sound = true,
    speed = 10,
}

