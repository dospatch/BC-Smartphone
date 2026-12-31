Config = {}
Config.Debug = false
Config.Framework = 'qb'
Config.PhoneItem = 'phone'
Config.OpenCommand = 'phone'
Config.OpenKey = 'F1'
Config.RequirePhoneItem = true
Config.DefaultWallpaper = 'aurora'
Config.MaxMessageLength = 500
Config.MaxServiceRequestLength = 500
Config.CallRingTimeout = 30
Config.MaxPhotosPerCharacter = 30
Config.MaxPhotoBytes = 2500000

Config.Apps = {
    phone = true, messages = true, contacts = true, camera = true,
    gallery = true, gps = true, marketplace = true, services = true, settings = true
}

Config.ServiceJobs = {
    police = { label = 'Police Department', job = 'police' },
    ems = { label = 'Emergency Medical Services', job = 'ambulance' },
    mechanic = { label = 'Mechanic', job = 'mechanic' },
    taxi = { label = 'Taxi', job = 'taxi' }
}
Config.MarketplaceCategories = { 'Vehicles', 'Housing', 'Electronics', 'Services', 'Other' }


-- Enable live two-way phone calls through the installed pma-voice resource.
Config.UsePmaVoice = true
