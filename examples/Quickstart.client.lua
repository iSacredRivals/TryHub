-- Studio: put dist/SweetUI.lua into ReplicatedStorage as a ModuleScript named SweetUI.
-- Run this as a LocalScript in StarterPlayerScripts.
local SweetUI = require(game:GetService('ReplicatedStorage'):WaitForChild('SweetUI'))
local Window = SweetUI:Create('My Hub')
local Main = Window:Tab('Dashboard')

-- Add controls directly to a page. Sections are optional.
local Enabled = Main:Toggle({
    Name = 'Enabled', Default = false, Flag = 'Enabled',
    Callback = function(value) print('Enabled:', value) end,
})
Main:Slider('Intensity', {0, 100}, 50, function(value) print('Intensity:', value) end)
Main:Dropdown('Mode', {'Soft', 'Bright', 'Pulse'}, 'Soft')
Main:Button('Say hello', function()
    Window:Notify({Title = 'Hello!', Content = 'Your first SweetUI interface is working.'})
end)
Enabled:Set(true, true) -- Update silently without running the callback.
return Window
-- Studio: put dist/SweetUI.lua in ReplicatedStorage as a ModuleScript named SweetUI.
-- Run this file as a LocalScript in StarterPlayerScripts.
local SweetUI = require(game:GetService('ReplicatedStorage'):WaitForChild('SweetUI'))
local Window = SweetUI:CreateWindow({Name = 'My Hub', Subtitle = 'By me'})
local Page = Window:Page({Name = 'Dashboard', Description = 'Welcome to my first hub.'})
local Section = Page:Section('My first controls')
local Enabled = Section:Toggle({Name = 'Enabled', Default = false, Flag = 'Enabled', Callback = function(value)
    print('Enabled:', value)
end})
Section:Slider({Name = 'Intensity', Range = {0, 100}, Step = 1, Default = 50, Flag = 'Intensity', Callback = function(value)
    print('Intensity:', value)
end})
Section:Button({Name = 'Show a notification', Text = 'Show', Callback = function()
    Window:Notify({Title = 'Hello!', Content = 'Your first SweetUI interface is working.'})
end})
-- You can also change a control from your code:
Enabled:Set(true, true) -- The second true updates silently, without running Callback.
return Window
