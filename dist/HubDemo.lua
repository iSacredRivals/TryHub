-- TryHub / SweetUI demonstration. The catalog entries are synthetic.
local module = game:GetService('ReplicatedStorage'):FindFirstChild('SweetUI')
local SweetUI
if module then SweetUI = require(module)
else
    assert(type(loadstring) == 'function', 'Install SweetUI as a ModuleScript in ReplicatedStorage')
    SweetUI = assert(loadstring(game:HttpGet('https://raw.githubusercontent.com/iSacredRivals/TryHub/main/dist/SweetUI.lua')))()
end
local CreateHub = (function()
-- A catalog stress demo. These 1,200 entries are synthetic, not supported games.
return function(SweetUI)
    local Window = SweetUI:CreateWindow({Name = 'TryHub', Subtitle = 'By Darling', Footer = 'SweetUI / TryHub', Width = 1140, Height = 768})
    local Home = Window:Page({Name = 'Dashboard', Description = 'One workspace. Every experience.', Icon = 'Dashboard'})
    local metrics = Home:Stats({
        {Id = 'catalog', Label = 'Demo entries', Value = 1200},
        {Id = 'modules', Label = 'Example modules', Value = 2},
        {Id = 'favorites', Label = 'Saved games', Value = 0},
        {Id = 'version', Label = 'SweetUI version', Value = SweetUI.Version},
    })
    local overview = Home:Section('Workspace')
    overview:Gauge({Name = 'Interface scale', Description = 'Readable controls on every screen.', Value = 100, Max = 100})
    overview:Paragraph({Name = 'Your next hub starts here.', Content = 'Browse a large catalog without loading every game module. Add your own modules as you build them.'})
    local preferences = Home:Section('Quick preferences')
    preferences:Toggle({Name = 'Show notifications', Description = 'Keep useful feedback close.', Flag = 'Notifications', Default = true})
    preferences:Slider({Name = 'Interface intensity', Description = 'A reusable slider with precise steps.', Flag = 'Intensity', Range = {0, 100}, Default = 60, Suffix = '%'})
    preferences:Button({Name = 'Browse the catalog', Description = 'Find a game by name, category, or tag.', Text = 'Explore', Callback = function() Window:SelectPage(Window.GamesPage) end})
    local Catalog = SweetUI:CreateCatalog()
    local function gameModule(context)
        local controls = context.Page:Section('Experience settings')
        controls:Toggle({Name = 'Preview enabled', Description = 'An example flag unique to this game.', Flag = 'Enabled', Default = false})
        controls:Slider({Name = 'Intensity', Description = 'Connect this value to your own feature.', Flag = 'Intensity', Range = {.5, 10.5}, Step = 1, Default = 2.5})
        controls:Dropdown({Name = 'Appearance', Options = {'Soft', 'Bright', 'Pulse'}, Flag = 'Appearance', Default = 'Soft'})
        local input = context.Page:Section('Input and display')
        input:Input({Name = 'Preset name', Flag = 'Preset', Default = 'My preset', MaxLength = 40})
        input:ColorPicker({Name = 'Accent', Flag = 'Accent', Color = '#DCDCDC', Callback = function(color) Window:SetAccent(color) end})
        input:Keybind({Name = 'Hold preview', Key = Enum.KeyCode.P, Hold = true, Flag = 'PreviewKey', Callback = function(held)
            if held then Window:Notify({Title = 'Preview active', Content = 'Release P to stop the preview.'}) end
        end})
        input:Button({Name = 'Back to games', Text = 'Back', Callback = function() Window:SelectPage(Window.GamesPage) end})
    end
    local entries = {}
    for index = 1, 1200 do
        entries[index] = {
            Id = 'demo-' .. index, Name = string.format('Demo Game %04d', index),
            Description = 'Synthetic catalog entry for testing. Add a real module to support a game.',
            Category = ({'Adventure', 'Creative', 'Simulator', 'Social'})[(index - 1) % 4 + 1],
            Tags = {'demo', 'synthetic'}, Status = index <= 2 and 'Ready' or 'ComingSoon',
            Build = index <= 2 and gameModule or nil,
        }
    end
    Catalog:RegisterBatch(entries)
    Window.GamesPage, Window.GameBrowser = Window:AddGameBrowser(Catalog)
    Window.Scope:Connect(Catalog.Changed, function() metrics.favorites:Set(#Catalog:GetFavorites()) end)
    Window.Scope:Give(Catalog)
    local Settings = Window:Page({Name = 'Settings', Description = 'Make the workspace yours.', Icon = 'Settings'})
    local theme = Settings:Section('Appearance')
    theme:ColorPicker({Name = 'Accent color', Flag = 'ThemeAccent', Color = '#DCDCDC', Callback = function(color) Window:SetAccent(color) end})
    theme:Keybind({Name = 'Toggle interface', Key = Enum.KeyCode.RightControl, Flag = 'ToggleKey', OnChanged = function(key) Window:SetToggleKey(key) end})
    theme:Toggle({Name = 'Auto-save profile', Description = 'Save changes after a short pause.', Default = false, Callback = function(value) Window:SetAutoSave(value, 1, 'tryhub') end})
    local profile = Settings:Section('Profiles')
    profile:Button({Name = 'Save profile', Text = 'Save', Callback = function()
        local ok, message = Window:SaveProfile('tryhub'); Window:Notify({Title = ok and 'Profile saved' or 'Save failed', Content = message})
    end})
    profile:Button({Name = 'Load profile', Text = 'Load', Callback = function()
        local ok, message = Window:LoadProfile('tryhub', false); Window:Notify({Title = ok and 'Profile loaded' or 'Load failed', Content = message or 'Your saved values are ready.'})
    end})
    profile:Button({Name = 'Unload interface', Text = 'Unload', Callback = function()
        Window:Confirm({Title = 'Close TryHub?', Content = 'This closes the interface and releases its resources.', Callback = function(confirmed) if confirmed then Window:Destroy() end end})
    end})
    local About = Window:Page({Name = 'About', Description = 'Built from the Sweet Bounty design.', Icon = 'Grid'})
    About:Section({Name = 'SweetUI', Wide = true}):Paragraph({Name = 'An interface you can make your own.', Content = 'This is a UI framework and a catalog demonstration. The demo contains 1,200 synthetic entries and two example modules. It does not contain 1,200 working game scripts.'})
    Home:Select()
    return {Library = SweetUI, Window = Window, Catalog = Catalog, Home = Home}
end

end)()
return CreateHub(SweetUI)
