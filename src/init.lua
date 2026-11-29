-- SweetUI / TryHub. Black glass UI extracted from the Sweet Bounty visual design.
local Window = require(script.Components.Window)
local Catalog = require(script.Hub.Catalog)
local Config = require(script.Core.Config)
local SweetUI = {Version = '1.1.0', Windows = {}}
function SweetUI:CreateWindow(config)
    config = Config.Named(config, 'SweetUI')
    local window = Window.new(config)
    self.Windows[#self.Windows + 1] = window
    window.OnDestroyed = function()
        local index = table.find(self.Windows, window)
        if index then table.remove(self.Windows, index) end
    end
    local ok, err = pcall(function()
        for _, definition in ipairs(config.Pages or config.Tabs or {}) do window:Page(definition):Build(definition) end
        for _, entry in ipairs(config.Games or {}) do window:AddGame(entry) end
    end)
    if not ok then window:Destroy(); error('SweetUI setup: ' .. tostring(err), 2) end
    return window
end
SweetUI.Create = SweetUI.CreateWindow
function SweetUI:CreateCatalog(entries)
    local catalog = Catalog.new()
    if entries then catalog:RegisterBatch(entries) end
    return catalog
end
function SweetUI:Destroy()
    local windows = table.clone(self.Windows)
    for _, window in ipairs(windows) do window:Destroy() end
end
return SweetUI
-- SweetUI / TryHub. Black glass UI extracted from the Sweet Bounty visual design.
local Window = require(script.Components.Window)
local Catalog = require(script.Hub.Catalog)
local SweetUI = {Version = '1.0.0', Windows = {}}
function SweetUI:CreateWindow(config)
    local window = Window.new(config)
    self.Windows[#self.Windows + 1] = window
    window.OnDestroyed = function()
        local index = table.find(self.Windows, window)
        if index then table.remove(self.Windows, index) end
    end
    return window
end
function SweetUI:CreateCatalog(entries)
    local catalog = Catalog.new()
    if entries then catalog:RegisterBatch(entries) end
    return catalog
end
function SweetUI:Destroy()
    local windows = table.clone(self.Windows)
    for _, window in ipairs(windows) do window:Destroy() end
end
return SweetUI
