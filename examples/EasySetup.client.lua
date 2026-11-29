-- One configuration table can build the whole interface.
local SweetUI = require(game:GetService('ReplicatedStorage'):WaitForChild('SweetUI'))
return SweetUI:Create({
    Name = 'My Hub',
    Pages = {{
        Name = 'Main',
        Controls = {
            {Type = 'toggle', Name = 'Enabled', Default = false, Flag = 'Enabled', Callback = function(value)
                print('Enabled:', value)
            end},
            {Type = 'slider', Name = 'Intensity', Range = {0, 100}, Default = 50, Flag = 'Intensity'},
            {Type = 'dropdown', Name = 'Mode', Options = {'Soft', 'Bright', 'Pulse'}, Default = 'Soft'},
        },
    }, {
        Name = 'Settings',
        Controls = {{Type = 'paragraph', Name = 'Welcome', Content = 'Add more controls to either page.'}},
    }},
})
