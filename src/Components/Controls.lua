local UI = require(script.Parent.Parent.Core.UI)
local Virtual = require(script.Parent.Parent.Core.Virtual)
local Store = require(script.Parent.Parent.Core.Store)
local Controls = {}
local function finite(value) return type(value) == 'number' and value == value and math.abs(value) < math.huge end
local function precision(value)
    local mantissa, exponent = string.format('%.12g', value):lower():match('^([^e]+)e?([+-]?%d*)$')
    local fraction = mantissa and mantissa:match('%.(%d+)') or ''
    return math.clamp(#fraction - (tonumber(exponent) or 0), 0, 12)
end
local function parseKey(value)
    if typeof(value) == 'EnumItem' then
        local kind = tostring(value.EnumType)
        if kind == 'Enum.KeyCode' or (kind == 'Enum.UserInputType' and value.Name:match('^MouseButton')) then return true, value end
    elseif type(value) == 'string' then
        local ok, key = pcall(function() return Enum.KeyCode[value] end)
        if ok and key then return true, key end
    end
    return false, 'Expected a keyboard key or mouse button'
end
local function parseColor(value)
    if type(value) == 'string' then
        local hex = value:gsub('^#', '')
        if #hex == 3 then hex = hex:gsub('.', function(c) return c .. c end) end
        if #hex == 6 and hex:match('^%x+$') then return true, Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)) end
    elseif typeof(value) == 'Color3' and finite(value.R) and finite(value.G) and finite(value.B) then
        return true, Color3.new(math.clamp(value.R, 0, 1), math.clamp(value.G, 0, 1), math.clamp(value.B, 0, 1))
    end
    return false, 'Expected Color3 or a three/six digit hex color'
end
local function colorHex(color) return string.format('#%02X%02X%02X', math.floor(color.R * 255 + .5), math.floor(color.G * 255 + .5), math.floor(color.B * 255 + .5)) end
local function optionsList(values)
    assert(type(values) == 'table', 'Options must be an array')
    local result, seen = {}, {}
    for _, value in ipairs(values) do value = tostring(value); if not seen[value] then seen[value] = true; result[#result + 1] = value end end
    return result
end
local function describe(kind, config)
    local default = config.Default
    if config.CurrentValue ~= nil then default = config.CurrentValue end
    if kind == 'Gauge' then
        config._max = config.Max or 100
        assert(finite(config._max) and config._max > 0, 'Gauge Max must be positive')
        return default or config.Value or 0, function(value)
            if not finite(value) then return false, 'Expected finite gauge value' end
            return true, math.clamp(value, 0, config._max)
        end
    elseif kind == 'Toggle' then
        if default == nil then default = false end
        return default, function(value) if type(value) == 'boolean' then return true, value end; return false, 'Expected boolean' end
    elseif kind == 'Slider' then
        local range = config.Range or {config.Min or 0, config.Max or 100}
        local minimum, maximum, step = range[1], range[2], config.Step or config.Increment or 1
        assert(finite(minimum) and finite(maximum) and finite(maximum - minimum) and minimum < maximum, 'Slider requires an increasing finite range')
        assert(finite(step) and step > 0, 'Slider step must be positive and finite')
        config._min, config._max, config._step = minimum, maximum, step
        config._digits = math.max(precision(minimum), precision(step))
        if default == nil then default = minimum end
        return default, function(value)
            if not finite(value) then return false, 'Expected a finite number' end
            local snapped = minimum + math.floor((math.clamp(value, minimum, maximum) - minimum) / step + .5) * step
            local scale = 10 ^ config._digits
            return true, math.clamp(math.floor(snapped * scale + .5) / scale, minimum, maximum)
        end
    elseif kind == 'Input' then
        if default == nil then default = '' end
        return default, function(value)
            if type(value) ~= 'string' then return false, 'Expected text' end
            if config.MaxLength and #value > config.MaxLength then return false, 'Text exceeds MaxLength' end
            if config.NumbersOnly and value ~= '' and not finite(tonumber(value)) then return false, 'Expected finite numeric text' end
            if config.Validate then
                local ok, accepted, message = pcall(config.Validate, value)
                if not ok or accepted ~= true then return false, tostring(message or accepted or 'Invalid text') end
            end
            return true, value
        end
    elseif kind == 'Dropdown' then
        config._options = optionsList(config.Options or {})
        if default == nil then default = config.Multiple and {} or (config._options[1] or '') end
        return default, function(value)
            if not config.Multiple then
                if type(value) ~= 'string' then return false, 'Expected one option' end
                if value == '' or table.find(config._options, value) then return true, value end
                return false, 'Unknown option'
            end
            if type(value) ~= 'table' then return false, 'Expected an option array' end
            local selected, result, count = {}, {}, 0
            for _, item in ipairs(value) do
                if not table.find(config._options, item) then return false, 'Unknown option: ' .. tostring(item) end
                if not selected[item] then count = count + 1; selected[item] = true end
            end
            if count > (config.MaxOptions or math.huge) then return false, 'Selection exceeds MaxOptions' end
            for _, item in ipairs(config._options) do if selected[item] then result[#result + 1] = item end end
            return true, result
        end
    elseif kind == 'Keybind' then return default or config.Key or Enum.KeyCode.Unknown, parseKey
    elseif kind == 'ColorPicker' then return default or config.Color or Color3.fromRGB(220, 220, 220), parseColor
    end
    return nil, nil
end
function Controls.Create(section, kind, source)
    local config = table.clone(source or {})
    local onValue = config.Callback
    if kind == 'Keybind' then onValue = config.OnChanged end
    local default, normalize = describe(kind, config)
    if normalize then local ok, value = normalize(default); assert(ok, value); default = value end
    local window = section.Window
    if config.Flag then
        assert(type(config.Flag) == 'string' and config.Flag ~= '' and config.Flag:sub(1, 1) ~= '@', 'Flag must be a nonempty string without an @ prefix')
        assert(not window.State.Bindings[(section.Page.Namespace or '') .. config.Flag], 'Duplicate flag: ' .. config.Flag)
    end
    local scope = section.Scope:Child()
    local self = {Kind = kind, Name = config.Name or config.Title or kind, Config = config, Section = section, Scope = scope,
        Window = window, Visible = config.Visible ~= false, Disabled = config.Disabled == true, Destroyed = false, Expanded = false, Value = default}
    local root = scope:Give(UI.Card(window, section.Root, 'Control_' .. self.Name:gsub('[^%w_]', '_')))
    self.Instance = root
    root.ClipsDescendants = true; root.Visible = self.Visible
    self.Title = UI.Text(window, root, self.Name, 16, 'Text', 'Medium')
    self.Title.TextWrapped = true; self.Title.TextTruncate = Enum.TextTruncate.None
    self.Description = UI.Text(window, root, config.Description or '', 12, 'Muted')
    self.Description.TextWrapped = true; self.Description.TextTruncate = Enum.TextTruncate.None
    local function changed(value) self.Value = Store.Copy(value); if self.Render then self:Render(value) end end
    function self:Get() return Store.Copy(self.Value) end
    function self:Set(value, silent)
        if self.Destroyed then return false, 'Control is destroyed' end
        if not normalize then return false, 'This control has no value' end
        if self.Flag then return window.State:Set(self.Flag, value, silent) end
        local ok, valueOrError = normalize(value)
        if not ok then return false, valueOrError end
        if Store.Same(self.Value, valueOrError) then return true end
        changed(valueOrError)
        if not silent and onValue then
            local ran, err = pcall(onValue, self:Get())
            if not ran then window:_Report(err) end
        end
        return true
    end
    function self:IsInteractive()
        return not self.Destroyed and self.Visible and not self.Disabled and section.Visible and not section.Destroyed and not section.Page.Pending
    end
    function self:SetVisible(visible)
        if self.Destroyed then return end
        self.Visible = visible == true; root.Visible = self.Visible
        if self.Binding then self.Binding:SetEnabled(self:IsInteractive()) end
        if not self.Visible then self:CancelInteraction() end
        window:Relayout()
    end
    function self:SetDisabled(disabled)
        if self.Destroyed then return end
        self.Disabled = disabled == true
        for _, item in ipairs(root:GetDescendants()) do
            if item:IsA('GuiButton') then item.Interactable = not self.Disabled
            elseif item:IsA('TextBox') then item.TextEditable = not self.Disabled end
        end
        self.Title.TextTransparency = self.Disabled and .5 or 0
        self.Description.TextTransparency = self.Disabled and .5 or 0
        if self.Binding then self.Binding:SetEnabled(self:IsInteractive()) end
        if self.Disabled then self:CancelInteraction() end
    end
    function self:CancelInteraction()
        if window.Input.Drag and window.Input.Drag.Owner == self then window.Input:EndDrag(true) end
        if self.Binding then self.Binding.Router:_Release(self.Binding) end
        if self.Capturing and window.Input.Capturing then window.Input:Cancel() end
        if self.Expanded then self.Expanded = false; window:Relayout() end
    end
    function self:SetTitle(text) self.Name = tostring(text); self.Title.Text = self.Name; window:Relayout() end
    function self:SetDescription(text) self.Description.Text = tostring(text); window:Relayout() end
    function self:Destroy()
        if self.Destroyed then return end
        self.Destroyed = true; self:CancelInteraction(); scope:Destroy()
        local index = table.find(section.Controls, self)
        if index then table.remove(section.Controls, index) end
        window:Relayout()
    end
    scope:Connect(root.Destroying, function() self:Destroy() end)
    local function activate(button, callback)
        scope:Connect(button.Activated, function() if self:IsInteractive() then callback() end end)
    end
    local function relayout() window:Relayout() end
    if kind == 'Gauge' then
        self.Gauge = UI.Frame(window, root, 'Gauge', 'Card'); self.Gauge.BackgroundTransparency = 1
        self.Segments = {}
        for index = 1, 28 do
            local angle = -math.pi / 2 + (index - 1) * math.pi * 2 / 28
            local segment = UI.Frame(window, self.Gauge, 'Segment_' .. index, 'Accent', 2)
            segment.AnchorPoint = Vector2.new(.5, .5)
            UI.Place(segment, 40 + math.cos(angle) * 35, 40 + math.sin(angle) * 35, 7, 3); segment.Rotation = math.deg(angle)
            self.Segments[index] = segment
        end
        self.Percent = UI.Text(window, self.Gauge, '', 18, 'Accent', 'Bold'); self.Percent.TextXAlignment = Enum.TextXAlignment.Center
        self.Badge = UI.Text(window, root, '', 29, 'Text', 'Bold')
        function self:Render(value)
            local fraction = value / config._max
            self.Percent.Text = math.floor(fraction * 100 + .5) .. '%'; self.Badge.Text = tostring(value) .. (config.Suffix or '')
            for index, segment in ipairs(self.Segments) do segment.BackgroundTransparency = index <= math.floor(fraction * 28 + .5) and .08 or .88 end
        end
    elseif kind == 'Toggle' then
        self.Input = UI.Button(window, root, 'Switch', '', 'Raised', 16)
        self.Knob = UI.Frame(window, self.Input, 'Knob', 'Muted', 10)
        self.Indicator = UI.Text(window, root, 'OFF', 10, 'Muted', 'Medium'); self.Indicator.TextXAlignment = Enum.TextXAlignment.Center
        self.Tap = UI.Button(window, root, 'ToggleRow', '', 'Card'); self.Tap.BackgroundTransparency = 1
        function self:Render(value)
            self.Input.BackgroundColor3 = value and window.Theme.Accent or window.Theme.Selection
            self.Knob.BackgroundColor3 = value and window.Theme.Ink or window.Theme.Muted
            UI.Place(self.Knob, value and 24 or 4, 4, 20, 20)
            self.Indicator.Text = value and 'ON' or 'OFF'
        end
        activate(self.Input, function() self:Set(not self.Value) end); activate(self.Tap, function() self:Set(not self.Value) end)
    elseif kind == 'Button' then
        self.Input = UI.Button(window, root, 'Action', config.Text or 'Run')
        function self:Trigger()
            if not self:IsInteractive() or self.Busy then return false end
            self.Busy = true; self.Input.Text = 'Working...'
            scope:Spawn(function()
                local ok, err = pcall(config.Callback or function() end, self)
                if scope.Alive then self.Busy = false; self.Input.Text = config.Text or 'Run'; if not ok then window:_Report(err) end end
            end)
            return true
        end
        activate(self.Input, function() self:Trigger() end)
    elseif kind == 'Input' then
        self.Input = UI.Box(window, root, 'Input', config.Placeholder or 'Type here...')
        function self:Render(value) self.Input.Text = value end
        scope:Connect(self.Input.FocusLost, function(enter)
            if self.Disabled or self.Destroyed or not self.Visible then return end
            if config.OnEnter and not enter then self:Render(self.Value); return end
            local ok, err = self:Set(self.Input.Text)
            if not ok then self:Render(self.Value); window:Notify({Title = 'Check input', Content = err}) end
        end)
    elseif kind == 'Slider' then
        self.Input = UI.Button(window, root, 'Slider', '', 'Raised', 4); self.Input.BackgroundTransparency = 1
        self.Track = UI.Frame(window, self.Input, 'Track', 'Raised', 3)
        self.Fill = UI.Frame(window, self.Track, 'Fill', 'Accent', 3)
        self.Knob = UI.Frame(window, self.Track, 'Knob', 'Accent', 8); self.Knob.AnchorPoint = Vector2.new(.5, .5)
        self.Badge = UI.Text(window, root, '', 14, 'Accent', 'Medium'); self.Badge.TextXAlignment = Enum.TextXAlignment.Right
        function self:Render(value)
            local fraction = (value - config._min) / (config._max - config._min)
            self.Fill.Size = UDim2.fromScale(fraction, 1); self.Knob.Position = UDim2.fromScale(fraction, .5); self.Knob.Size = UDim2.fromOffset(16, 16)
            self.Badge.Text = string.format('%.' .. config._digits .. 'f', value) .. (config.Suffix or '')
        end
        scope:Connect(self.Input.InputBegan, function(input)
            if not self:IsInteractive() then return end
            if input.UserInputType == Enum.UserInputType.Keyboard then
                if input.KeyCode == Enum.KeyCode.Left then self:Set(self.Value - config._step)
                elseif input.KeyCode == Enum.KeyCode.Right then self:Set(self.Value + config._step) end
                return
            end
            window.Input:BeginDrag(input, function(position)
                local fraction = math.clamp((position.X - self.Track.AbsolutePosition.X) / math.max(1, self.Track.AbsoluteSize.X), 0, 1)
                self:Set(config._min + (config._max - config._min) * fraction)
            end, nil, self)
        end)
    elseif kind == 'Keybind' then
        self.Input = UI.Button(window, root, 'Key', '')
        self.Binding = window.Input:Bind(scope, default, config.Hold == true or config.HoldToInteract == true, function(value)
            local onTrigger = config.OnTrigger or config.Callback
            if onTrigger then local ok, err = pcall(onTrigger, value); if not ok then window:_Report(err) end end
        end)
        function self:Render(value) self.Binding:SetKey(value); self.Input.Text = value.Name == 'Unknown' and 'Unbound' or value.Name end
        activate(self.Input, function()
            self.Capturing = true; self.Input.Text = 'Press a key'
            window.Input:Capture(function(key)
                self.Capturing = false
                if not self.Destroyed then if key then self:Set(key) end; self:Render(self.Value) end
            end)
        end)
    elseif kind == 'Dropdown' then
        self.Input = UI.Button(window, root, 'Dropdown', '')
        self.Search = UI.Box(window, root, 'OptionSearch', 'Search options')
        self.List = UI.Scroll(window, root, 'Options'); self.Rows, self.Filtered = {}, {}
        function self:FilterOptions()
            self.Filtered = {}
            local query = self.Search.Text:lower()
            for _, value in ipairs(config._options) do if value:lower():find(query, 1, true) then self.Filtered[#self.Filtered + 1] = value end end
            self.List.CanvasPosition = Vector2.zero; self.List.CanvasSize = UDim2.fromOffset(0, #self.Filtered * 36)
            self:RefreshRows(); relayout()
        end
        function self:RefreshRows()
            local first, last, capacity = Virtual.Range(#self.Filtered, self.List.CanvasPosition.Y, 180, 36, 1)
            for slot = 1, math.max(#self.Rows, capacity) do
                local row = self.Rows[slot]
                if not row and slot <= capacity then
                    row = {Button = UI.Button(window, self.List, 'Option_' .. slot, '')}; self.Rows[slot] = row
                    activate(row.Button, function()
                        if not row.Value then return end
                        if config.Multiple then
                            local values = self:Get(); local index = table.find(values, row.Value)
                            if index then table.remove(values, index) else values[#values + 1] = row.Value end
                            local ok, err = self:Set(values); if not ok then window:Notify({Title = 'Selection limit', Content = err}) end
                        else self:Set(row.Value); self.Expanded = false; relayout() end
                    end)
                end
                if row then
                    local index = first + slot - 1; row.Value = slot <= capacity and self.Filtered[index] or nil
                    row.Button.Visible = row.Value ~= nil and index <= last
                    if row.Value then
                        local selected = config.Multiple and table.find(self.Value, row.Value) ~= nil or self.Value == row.Value
                        row.Button.Text = (selected and 'Selected  ' or '') .. row.Value
                        row.Button.BackgroundTransparency = selected and .1 or .75
                        UI.Place(row.Button, 0, (index - 1) * 36, math.max(0, self.Width - 32), 32)
                    end
                end
            end
        end
        function self:Render(value)
            self.Input.Text = config.Multiple and (#value > 0 and table.concat(value, ', ') or 'Choose options') or (value ~= '' and value or 'Choose an option')
            self:RefreshRows()
        end
        function self:Refresh(options, selection)
            local before = config._options; config._options = optionsList(options)
            local desired = selection
            if desired == nil then
                if config.Multiple then desired = {}; for _, item in ipairs(self.Value) do if table.find(config._options, item) then desired[#desired + 1] = item end end
                else desired = table.find(config._options, self.Value) and self.Value or (config._options[1] or '') end
            end
            local ok, err = self:Set(desired, true)
            if not ok then config._options = before; return false, err end
            self:FilterOptions(); return true
        end
        activate(self.Input, function() self.Expanded = not self.Expanded; relayout() end)
        scope:Connect(self.Search:GetPropertyChangedSignal('Text'), function() self:FilterOptions() end)
        scope:Connect(self.List:GetPropertyChangedSignal('CanvasPosition'), function() self:RefreshRows() end)
        self.Width = 300; self:FilterOptions()
    elseif kind == 'ColorPicker' then
        self.Input = UI.Button(window, root, 'Swatch', '', 'Accent')
        self.Gradient = UI.Frame(window, root, 'Saturation', 'Accent', 8)
        local white = UI.Frame(window, self.Gradient, 'White', 'Text', 8)
        white.BackgroundColor3 = Color3.new(1, 1, 1)
        UI.New('UIGradient', {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)})}, white)
        local black = UI.Frame(window, self.Gradient, 'Black', 'Ink', 8); black.BackgroundColor3 = Color3.new(0, 0, 0)
        UI.New('UIGradient', {Rotation = 90, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0)})}, black)
        self.Cursor = UI.Frame(window, self.Gradient, 'Cursor', 'Text', 5); self.Cursor.AnchorPoint = Vector2.new(.5, .5); self.Cursor.Size = UDim2.fromOffset(10, 10); UI.Stroke(window, self.Cursor, 0, 'Ink')
        self.Hue = UI.Frame(window, root, 'Hue', 'Accent', 8)
        local colors = {}; for index = 0, 6 do colors[#colors + 1] = ColorSequenceKeypoint.new(index / 6, Color3.fromHSV(index / 6, 1, 1)) end
        UI.New('UIGradient', {Rotation = 90, Color = ColorSequence.new(colors)}, self.Hue)
        self.Hex = UI.Box(window, root, 'Hex', '#FFFFFF')
        function self:Render(value)
            self.H, self.S, self.V = value:ToHSV()
            self.Input.BackgroundColor3 = value; self.Gradient.BackgroundColor3 = Color3.fromHSV(self.H, 1, 1)
            self.Cursor.Position = UDim2.fromScale(self.S, 1 - self.V); self.Hex.Text = colorHex(value)
        end
        activate(self.Input, function() self.Expanded = not self.Expanded; relayout() end)
        for _, item in ipairs({self.Gradient, self.Hue}) do
            item.Active = true
            scope:Connect(item.InputBegan, function(input)
                if not self:IsInteractive() then return end
                window.Input:BeginDrag(input, function(position)
                    if item == self.Hue then self.H = math.clamp((position.Y - item.AbsolutePosition.Y) / math.max(1, item.AbsoluteSize.Y), 0, .999999)
                    else self.S = math.clamp((position.X - item.AbsolutePosition.X) / math.max(1, item.AbsoluteSize.X), 0, 1); self.V = 1 - math.clamp((position.Y - item.AbsolutePosition.Y) / math.max(1, item.AbsoluteSize.Y), 0, 1) end
                    self:Set(Color3.fromHSV(self.H, self.S, self.V))
                end, nil, self)
            end)
        end
        scope:Connect(self.Hex.FocusLost, function()
            if self.Disabled then return end
            local ok, err = self:Set(self.Hex.Text)
            if not ok then self:Render(self.Value); window:Notify({Title = 'Invalid color', Content = err}) end
        end)
        function self:GetHex() return colorHex(self.Value) end
    elseif kind == 'Label' or kind == 'Paragraph' then
        self.Description.Text = config.Content or config.Description or ''
    end
    function self:Layout(width, y)
        self.Width = width
        local inline = kind == 'Toggle' or kind == 'Button' or kind == 'Keybind' or kind == 'ColorPicker'
        local textWidth = width - (inline and 126 or 32)
        local titleHeight = UI.Measure(self.Title.Text, textWidth, 16)
        local descriptionHeight = UI.Measure(self.Description.Text, textWidth, 12)
        local base = math.max(86, 30 + titleHeight + descriptionHeight)
        if kind == 'Slider' or kind == 'Dropdown' or kind == 'Input' then base = math.max(108, 66 + titleHeight + descriptionHeight) end
        local height = base
        if kind == 'Gauge' then height = 130 end
        if self.Expanded and kind == 'Dropdown' then height = height + 44 + math.min(180, math.max(36, #self.Filtered * 36)) end
        if self.Expanded and kind == 'ColorPicker' then height = height + 194 end
        UI.Place(root, 0, y, width, height)
        UI.Place(self.Title, 16, 12, textWidth, titleHeight)
        UI.Place(self.Description, 16, 16 + titleHeight, textWidth, descriptionHeight)
        self.Description.Visible = self.Description.Text ~= ''
        if kind == 'Gauge' then
            UI.Place(self.Gauge, 16, 25, 80, 80); UI.Place(self.Percent, 0, 0, 80, 80)
            UI.Place(self.Title, 118, 18, width - 134, 24); UI.Place(self.Badge, 118, 47, width - 134, 36); UI.Place(self.Description, 118, 88, width - 134, 24)
        elseif kind == 'Toggle' then
            UI.Place(self.Input, width - 64, 21, 48, 28); UI.Place(self.Indicator, width - 70, 53, 60, 16); UI.Place(self.Tap, 0, 0, width - 76, base)
        elseif kind == 'Button' or kind == 'Keybind' or kind == 'ColorPicker' then UI.Place(self.Input, width - 112, 25, 96, 36)
        elseif self.Input then UI.Place(self.Input, 16, base - 50, width - 32, 36) end
        if kind == 'Slider' then UI.Place(self.Track, 0, 16, width - 32, 5); UI.Place(self.Badge, width - 112, base - 75, 96, 24) end
        if kind == 'Dropdown' then
            self.Search.Visible = self.Expanded; self.List.Visible = self.Expanded
            UI.Place(self.Search, 16, base + 2, width - 32, 34)
            UI.Place(self.List, 16, base + 42, width - 32, height - base - 48); self:RefreshRows()
        elseif kind == 'ColorPicker' then
            self.Gradient.Visible, self.Hue.Visible, self.Hex.Visible = self.Expanded, self.Expanded, self.Expanded
            UI.Place(self.Gradient, 16, base + 4, width - 72, 130); UI.Place(self.Hue, width - 44, base + 4, 28, 130); UI.Place(self.Hex, 16, base + 144, width - 32, 36)
        end
        return height
    end
    if normalize then
        if config.Flag then
            assert(type(config.Flag) == 'string' and config.Flag ~= '' and config.Flag:sub(1, 1) ~= '@', 'Flag must be a nonempty string without an @ prefix')
            self.Flag = (section.Page.Namespace or '') .. config.Flag
            scope:Give(window.State:Bind(self.Flag, default, normalize, changed, onValue))
        else changed(default) end
    end
    scope:Connect(window.ThemeChanged, function() if self.Render then self:Render(self.Value) end end)
    scope:Give(function()
        self.Destroyed = true; self:CancelInteraction()
        local index = table.find(section.Controls, self)
        if index then table.remove(section.Controls, index) end
    end)
    section.Controls[#section.Controls + 1] = self
    self:SetDisabled(self.Disabled); relayout()
    return self
end
Controls.Kinds = {'Toggle', 'Button', 'Slider', 'Dropdown', 'Input', 'Keybind', 'ColorPicker', 'Gauge', 'Label', 'Paragraph'}
return Controls
local UI = require(script.Parent.Parent.Core.UI)
local Virtual = require(script.Parent.Parent.Core.Virtual)
local Store = require(script.Parent.Parent.Core.Store)
local Controls = {}
local function finite(value) return type(value) == 'number' and value == value and math.abs(value) < math.huge end
local function precision(value)
    for digits = 0, 8 do local n = value * 10 ^ digits; if math.abs(n - math.floor(n + .5)) < 1e-6 then return digits end end
    return 8
end
local function parseKey(value)
    if typeof(value) == 'EnumItem' then
        local kind = tostring(value.EnumType)
        if kind == 'Enum.KeyCode' or (kind == 'Enum.UserInputType' and value.Name:match('^MouseButton')) then return true, value end
    elseif type(value) == 'string' then
        local ok, key = pcall(function() return Enum.KeyCode[value] end)
        if ok and key then return true, key end
    end
    return false, 'Expected a keyboard key or mouse button'
end
local function parseColor(value)
    if type(value) == 'string' then
        local hex = value:gsub('^#', '')
        if #hex == 3 then hex = hex:gsub('.', function(c) return c .. c end) end
        if #hex == 6 and hex:match('^%x+$') then return true, Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)) end
    elseif typeof(value) == 'Color3' and finite(value.R) and finite(value.G) and finite(value.B) then
        return true, Color3.new(math.clamp(value.R, 0, 1), math.clamp(value.G, 0, 1), math.clamp(value.B, 0, 1))
    end
    return false, 'Expected Color3 or a three/six digit hex color'
end
local function colorHex(color) return string.format('#%02X%02X%02X', math.floor(color.R * 255 + .5), math.floor(color.G * 255 + .5), math.floor(color.B * 255 + .5)) end
local function optionsList(values)
    assert(type(values) == 'table', 'Options must be an array')
    local result, seen = {}, {}
    for _, value in ipairs(values) do value = tostring(value); if not seen[value] then seen[value] = true; result[#result + 1] = value end end
    return result
end
local function describe(kind, config)
    local default = config.Default
    if config.CurrentValue ~= nil then default = config.CurrentValue end
    if kind == 'Gauge' then
        config._max = config.Max or 100
        assert(finite(config._max) and config._max > 0, 'Gauge Max must be positive')
        return default or config.Value or 0, function(value)
            if not finite(value) then return false, 'Expected finite gauge value' end
            return true, math.clamp(value, 0, config._max)
        end
    elseif kind == 'Toggle' then
        if default == nil then default = false end
        return default, function(value) if type(value) == 'boolean' then return true, value end; return false, 'Expected boolean' end
    elseif kind == 'Slider' then
        local range = config.Range or {config.Min or 0, config.Max or 100}
        local minimum, maximum, step = range[1], range[2], config.Step or config.Increment or 1
        assert(finite(minimum) and finite(maximum) and minimum < maximum, 'Slider requires an increasing finite range')
        assert(finite(step) and step > 0, 'Slider step must be positive and finite')
        config._min, config._max, config._step = minimum, maximum, step
        config._digits = math.max(precision(minimum), precision(step))
        if default == nil then default = minimum end
        return default, function(value)
            if not finite(value) then return false, 'Expected a finite number' end
            local snapped = minimum + math.floor((math.clamp(value, minimum, maximum) - minimum) / step + .5) * step
            local scale = 10 ^ config._digits
            return true, math.clamp(math.floor(snapped * scale + .5) / scale, minimum, maximum)
        end
    elseif kind == 'Input' then
        if default == nil then default = '' end
        return default, function(value)
            if type(value) ~= 'string' then return false, 'Expected text' end
            if config.MaxLength and #value > config.MaxLength then return false, 'Text exceeds MaxLength' end
            if config.NumbersOnly and value ~= '' and not tonumber(value) then return false, 'Expected numeric text' end
            if config.Validate then
                local ok, accepted, message = pcall(config.Validate, value)
                if not ok or accepted ~= true then return false, tostring(message or accepted or 'Invalid text') end
            end
            return true, value
        end
    elseif kind == 'Dropdown' then
        config._options = optionsList(config.Options or {})
        if default == nil then default = config.Multiple and {} or (config._options[1] or '') end
        return default, function(value)
            if not config.Multiple then
                if type(value) ~= 'string' then return false, 'Expected one option' end
                if value == '' or table.find(config._options, value) then return true, value end
                return false, 'Unknown option'
            end
            if type(value) ~= 'table' then return false, 'Expected an option array' end
            local selected, result, count = {}, {}, 0
            for _, item in ipairs(value) do
                if not table.find(config._options, item) then return false, 'Unknown option: ' .. tostring(item) end
                if not selected[item] then count = count + 1; selected[item] = true end
            end
            if count > (config.MaxOptions or math.huge) then return false, 'Selection exceeds MaxOptions' end
            for _, item in ipairs(config._options) do if selected[item] then result[#result + 1] = item end end
            return true, result
        end
    elseif kind == 'Keybind' then return default or config.Key or Enum.KeyCode.Unknown, parseKey
    elseif kind == 'ColorPicker' then return default or config.Color or Color3.fromRGB(220, 220, 220), parseColor
    end
    return nil, nil
end
function Controls.Create(section, kind, source)
    local config = table.clone(source or {})
    local onValue = config.Callback
    if kind == 'Keybind' then onValue = config.OnChanged end
    local default, normalize = describe(kind, config)
    if normalize then local ok, value = normalize(default); assert(ok, value); default = value end
    local window = section.Window
    if config.Flag then
        assert(type(config.Flag) == 'string' and config.Flag ~= '' and config.Flag:sub(1, 1) ~= '@', 'Flag must be a nonempty string without an @ prefix')
        assert(not window.State.Bindings[(section.Page.Namespace or '') .. config.Flag], 'Duplicate flag: ' .. config.Flag)
    end
    local scope = section.Scope:Child()
    local self = {Kind = kind, Name = config.Name or config.Title or kind, Config = config, Section = section, Scope = scope,
        Window = window, Visible = config.Visible ~= false, Disabled = config.Disabled == true, Destroyed = false, Expanded = false, Value = default}
    local root = scope:Give(UI.Card(window, section.Root, 'Control_' .. self.Name:gsub('[^%w_]', '_')))
    self.Instance = root
    root.ClipsDescendants = true; root.Visible = self.Visible
    self.Title = UI.Text(window, root, self.Name, 16, 'Text', 'Medium')
    self.Title.TextWrapped = true; self.Title.TextTruncate = Enum.TextTruncate.None
    self.Description = UI.Text(window, root, config.Description or '', 12, 'Muted')
    self.Description.TextWrapped = true; self.Description.TextTruncate = Enum.TextTruncate.None
    local function changed(value) self.Value = Store.Copy(value); if self.Render then self:Render(value) end end
    function self:Get() return Store.Copy(self.Value) end
    function self:Set(value, silent)
        if self.Destroyed then return false, 'Control is destroyed' end
        if not normalize then return false, 'This control has no value' end
        if self.Flag then return window.State:Set(self.Flag, value, silent) end
        local ok, valueOrError = normalize(value)
        if not ok then return false, valueOrError end
        if Store.Same(self.Value, valueOrError) then return true end
        changed(valueOrError)
        if not silent and onValue then
            local ran, err = pcall(onValue, self:Get())
            if not ran then window:_Report(err) end
        end
        return true
    end
    function self:SetVisible(visible)
        if self.Destroyed then return end
        self.Visible = visible == true; root.Visible = self.Visible
        if self.Binding then self.Binding:SetEnabled(self.Visible and not self.Disabled and not section.Page.Pending) end
        if not self.Visible then self:CancelInteraction() end
        window:Relayout()
    end
    function self:SetDisabled(disabled)
        if self.Destroyed then return end
        self.Disabled = disabled == true
        for _, item in ipairs(root:GetDescendants()) do
            if item:IsA('GuiButton') then item.Interactable = not self.Disabled
            elseif item:IsA('TextBox') then item.TextEditable = not self.Disabled end
        end
        self.Title.TextTransparency = self.Disabled and .5 or 0
        self.Description.TextTransparency = self.Disabled and .5 or 0
        if self.Binding then self.Binding:SetEnabled(not self.Disabled and self.Visible and not section.Page.Pending) end
        if self.Disabled then self:CancelInteraction() end
    end
    function self:CancelInteraction()
        if window.Input.Drag and window.Input.Drag.Owner == self then window.Input:EndDrag(true) end
        if self.Binding then self.Binding.Router:_Release(self.Binding) end
        if self.Capturing and window.Input.Capturing then window.Input:Cancel() end
        if self.Expanded then self.Expanded = false; window:Relayout() end
    end
    function self:SetTitle(text) self.Name = tostring(text); self.Title.Text = self.Name; window:Relayout() end
    function self:SetDescription(text) self.Description.Text = tostring(text); window:Relayout() end
    function self:Destroy()
        if self.Destroyed then return end
        self.Destroyed = true; self:CancelInteraction(); scope:Destroy()
        local index = table.find(section.Controls, self)
        if index then table.remove(section.Controls, index) end
        window:Relayout()
    end
    scope:Connect(root.Destroying, function() self:Destroy() end)
    local function activate(button, callback)
        scope:Connect(button.Activated, function() if not self.Disabled and self.Visible and not self.Destroyed then callback() end end)
    end
    local function relayout() window:Relayout() end
    if kind == 'Gauge' then
        self.Gauge = UI.Frame(window, root, 'Gauge', 'Card'); self.Gauge.BackgroundTransparency = 1
        self.Segments = {}
        for index = 1, 28 do
            local angle = -math.pi / 2 + (index - 1) * math.pi * 2 / 28
            local segment = UI.Frame(window, self.Gauge, 'Segment_' .. index, 'Accent', 2)
            segment.AnchorPoint = Vector2.new(.5, .5)
            UI.Place(segment, 40 + math.cos(angle) * 35, 40 + math.sin(angle) * 35, 7, 3); segment.Rotation = math.deg(angle)
            self.Segments[index] = segment
        end
        self.Percent = UI.Text(window, self.Gauge, '', 18, 'Accent', 'Bold'); self.Percent.TextXAlignment = Enum.TextXAlignment.Center
        self.Badge = UI.Text(window, root, '', 29, 'Text', 'Bold')
        function self:Render(value)
            local fraction = value / config._max
            self.Percent.Text = math.floor(fraction * 100 + .5) .. '%'; self.Badge.Text = tostring(value) .. (config.Suffix or '')
            for index, segment in ipairs(self.Segments) do segment.BackgroundTransparency = index <= math.floor(fraction * 28 + .5) and .08 or .88 end
        end
    elseif kind == 'Toggle' then
        self.Input = UI.Button(window, root, 'Switch', '', 'Raised', 16)
        self.Knob = UI.Frame(window, self.Input, 'Knob', 'Muted', 10)
        self.Indicator = UI.Text(window, root, 'OFF', 10, 'Muted', 'Medium'); self.Indicator.TextXAlignment = Enum.TextXAlignment.Center
        self.Tap = UI.Button(window, root, 'ToggleRow', '', 'Card'); self.Tap.BackgroundTransparency = 1
        function self:Render(value)
            self.Input.BackgroundColor3 = value and window.Theme.Accent or window.Theme.Selection
            self.Knob.BackgroundColor3 = value and window.Theme.Ink or window.Theme.Muted
            UI.Place(self.Knob, value and 24 or 4, 4, 20, 20)
            self.Indicator.Text = value and 'ON' or 'OFF'
        end
        activate(self.Input, function() self:Set(not self.Value) end); activate(self.Tap, function() self:Set(not self.Value) end)
    elseif kind == 'Button' then
        self.Input = UI.Button(window, root, 'Action', config.Text or 'Run')
        function self:Trigger()
            if self.Disabled or self.Destroyed or self.Busy then return false end
            self.Busy = true; self.Input.Text = 'Working...'
            scope:Spawn(function()
                local ok, err = pcall(config.Callback or function() end, self)
                if scope.Alive then self.Busy = false; self.Input.Text = config.Text or 'Run'; if not ok then window:_Report(err) end end
            end)
            return true
        end
        activate(self.Input, function() self:Trigger() end)
    elseif kind == 'Input' then
        self.Input = UI.Box(window, root, 'Input', config.Placeholder or 'Type here...')
        function self:Render(value) self.Input.Text = value end
        scope:Connect(self.Input.FocusLost, function(enter)
            if self.Disabled or self.Destroyed or not self.Visible then return end
            if config.OnEnter and not enter then self:Render(self.Value); return end
            local ok, err = self:Set(self.Input.Text)
            if not ok then self:Render(self.Value); window:Notify({Title = 'Check input', Content = err}) end
        end)
    elseif kind == 'Slider' then
        self.Input = UI.Button(window, root, 'Slider', '', 'Raised', 4); self.Input.BackgroundTransparency = 1
        self.Track = UI.Frame(window, self.Input, 'Track', 'Raised', 3)
        self.Fill = UI.Frame(window, self.Track, 'Fill', 'Accent', 3)
        self.Knob = UI.Frame(window, self.Track, 'Knob', 'Accent', 8); self.Knob.AnchorPoint = Vector2.new(.5, .5)
        self.Badge = UI.Text(window, root, '', 14, 'Accent', 'Medium'); self.Badge.TextXAlignment = Enum.TextXAlignment.Right
        function self:Render(value)
            local fraction = (value - config._min) / (config._max - config._min)
            self.Fill.Size = UDim2.fromScale(fraction, 1); self.Knob.Position = UDim2.fromScale(fraction, .5); self.Knob.Size = UDim2.fromOffset(16, 16)
            self.Badge.Text = string.format('%.' .. config._digits .. 'f', value) .. (config.Suffix or '')
        end
        scope:Connect(self.Input.InputBegan, function(input)
            if self.Disabled or not self.Visible then return end
            if input.UserInputType == Enum.UserInputType.Keyboard then
                if input.KeyCode == Enum.KeyCode.Left then self:Set(self.Value - config._step)
                elseif input.KeyCode == Enum.KeyCode.Right then self:Set(self.Value + config._step) end
                return
            end
            window.Input:BeginDrag(input, function(position)
                local fraction = math.clamp((position.X - self.Track.AbsolutePosition.X) / math.max(1, self.Track.AbsoluteSize.X), 0, 1)
                self:Set(config._min + (config._max - config._min) * fraction)
            end, nil, self)
        end)
    elseif kind == 'Keybind' then
        self.Input = UI.Button(window, root, 'Key', '')
        self.Binding = window.Input:Bind(scope, default, config.Hold == true or config.HoldToInteract == true, function(value)
            local onTrigger = config.OnTrigger or config.Callback
            if onTrigger then local ok, err = pcall(onTrigger, value); if not ok then window:_Report(err) end end
        end)
        function self:Render(value) self.Binding:SetKey(value); self.Input.Text = value.Name == 'Unknown' and 'Unbound' or value.Name end
        activate(self.Input, function()
            self.Capturing = true; self.Input.Text = 'Press a key'
            window.Input:Capture(function(key)
                self.Capturing = false
                if not self.Destroyed then if key then self:Set(key) end; self:Render(self.Value) end
            end)
        end)
    elseif kind == 'Dropdown' then
        self.Input = UI.Button(window, root, 'Dropdown', '')
        self.Search = UI.Box(window, root, 'OptionSearch', 'Search options')
        self.List = UI.Scroll(window, root, 'Options'); self.Rows, self.Filtered = {}, {}
        function self:FilterOptions()
            self.Filtered = {}
            local query = self.Search.Text:lower()
            for _, value in ipairs(config._options) do if value:lower():find(query, 1, true) then self.Filtered[#self.Filtered + 1] = value end end
            self.List.CanvasPosition = Vector2.zero; self.List.CanvasSize = UDim2.fromOffset(0, #self.Filtered * 36)
            self:RefreshRows(); relayout()
        end
        function self:RefreshRows()
            local first, last, capacity = Virtual.Range(#self.Filtered, self.List.CanvasPosition.Y, 180, 36, 1)
            for slot = 1, math.max(#self.Rows, capacity) do
                local row = self.Rows[slot]
                if not row and slot <= capacity then
                    row = {Button = UI.Button(window, self.List, 'Option_' .. slot, '')}; self.Rows[slot] = row
                    activate(row.Button, function()
                        if not row.Value then return end
                        if config.Multiple then
                            local values = self:Get(); local index = table.find(values, row.Value)
                            if index then table.remove(values, index) else values[#values + 1] = row.Value end
                            local ok, err = self:Set(values); if not ok then window:Notify({Title = 'Selection limit', Content = err}) end
                        else self:Set(row.Value); self.Expanded = false; relayout() end
                    end)
                end
                if row then
                    local index = first + slot - 1; row.Value = slot <= capacity and self.Filtered[index] or nil
                    row.Button.Visible = row.Value ~= nil and index <= last
                    if row.Value then
                        local selected = config.Multiple and table.find(self.Value, row.Value) ~= nil or self.Value == row.Value
                        row.Button.Text = (selected and 'Selected  ' or '') .. row.Value
                        row.Button.BackgroundTransparency = selected and .1 or .75
                        UI.Place(row.Button, 0, (index - 1) * 36, math.max(0, self.Width - 32), 32)
                    end
                end
            end
        end
        function self:Render(value)
            self.Input.Text = config.Multiple and (#value > 0 and table.concat(value, ', ') or 'Choose options') or (value ~= '' and value or 'Choose an option')
            self:RefreshRows()
        end
        function self:Refresh(options, selection)
            local before = config._options; config._options = optionsList(options)
            local desired = selection
            if desired == nil then
                if config.Multiple then desired = {}; for _, item in ipairs(self.Value) do if table.find(config._options, item) then desired[#desired + 1] = item end end
                else desired = table.find(config._options, self.Value) and self.Value or (config._options[1] or '') end
            end
            local ok, err = self:Set(desired, true)
            if not ok then config._options = before; return false, err end
            self:FilterOptions(); return true
        end
        activate(self.Input, function() self.Expanded = not self.Expanded; relayout() end)
        scope:Connect(self.Search:GetPropertyChangedSignal('Text'), function() self:FilterOptions() end)
        scope:Connect(self.List:GetPropertyChangedSignal('CanvasPosition'), function() self:RefreshRows() end)
        self.Width = 300; self:FilterOptions()
    elseif kind == 'ColorPicker' then
        self.Input = UI.Button(window, root, 'Swatch', '', 'Accent')
        self.Gradient = UI.Frame(window, root, 'Saturation', 'Accent', 8)
        local white = UI.Frame(window, self.Gradient, 'White', 'Text', 8)
        white.BackgroundColor3 = Color3.new(1, 1, 1)
        UI.New('UIGradient', {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)})}, white)
        local black = UI.Frame(window, self.Gradient, 'Black', 'Ink', 8); black.BackgroundColor3 = Color3.new(0, 0, 0)
        UI.New('UIGradient', {Rotation = 90, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0)})}, black)
        self.Cursor = UI.Frame(window, self.Gradient, 'Cursor', 'Text', 5); self.Cursor.AnchorPoint = Vector2.new(.5, .5); self.Cursor.Size = UDim2.fromOffset(10, 10); UI.Stroke(window, self.Cursor, 0, 'Ink')
        self.Hue = UI.Frame(window, root, 'Hue', 'Accent', 8)
        local colors = {}; for index = 0, 6 do colors[#colors + 1] = ColorSequenceKeypoint.new(index / 6, Color3.fromHSV(index / 6, 1, 1)) end
        UI.New('UIGradient', {Rotation = 90, Color = ColorSequence.new(colors)}, self.Hue)
        self.Hex = UI.Box(window, root, 'Hex', '#FFFFFF')
        function self:Render(value)
            self.H, self.S, self.V = value:ToHSV()
            self.Input.BackgroundColor3 = value; self.Gradient.BackgroundColor3 = Color3.fromHSV(self.H, 1, 1)
            self.Cursor.Position = UDim2.fromScale(self.S, 1 - self.V); self.Hex.Text = colorHex(value)
        end
        activate(self.Input, function() self.Expanded = not self.Expanded; relayout() end)
        for _, item in ipairs({self.Gradient, self.Hue}) do
            item.Active = true
            scope:Connect(item.InputBegan, function(input)
                if self.Disabled or not self.Visible then return end
                window.Input:BeginDrag(input, function(position)
                    if item == self.Hue then self.H = math.clamp((position.Y - item.AbsolutePosition.Y) / math.max(1, item.AbsoluteSize.Y), 0, .999999)
                    else self.S = math.clamp((position.X - item.AbsolutePosition.X) / math.max(1, item.AbsoluteSize.X), 0, 1); self.V = 1 - math.clamp((position.Y - item.AbsolutePosition.Y) / math.max(1, item.AbsoluteSize.Y), 0, 1) end
                    self:Set(Color3.fromHSV(self.H, self.S, self.V))
                end, nil, self)
            end)
        end
        scope:Connect(self.Hex.FocusLost, function()
            if self.Disabled then return end
            local ok, err = self:Set(self.Hex.Text)
            if not ok then self:Render(self.Value); window:Notify({Title = 'Invalid color', Content = err}) end
        end)
        function self:GetHex() return colorHex(self.Value) end
    elseif kind == 'Label' or kind == 'Paragraph' then
        self.Description.Text = config.Content or config.Description or ''
    end
    function self:Layout(width, y)
        self.Width = width
        local inline = kind == 'Toggle' or kind == 'Button' or kind == 'Keybind' or kind == 'ColorPicker'
        local textWidth = width - (inline and 126 or 32)
        local titleHeight = UI.Measure(self.Title.Text, textWidth, 16)
        local descriptionHeight = UI.Measure(self.Description.Text, textWidth, 12)
        local base = math.max(86, 30 + titleHeight + descriptionHeight)
        if kind == 'Slider' or kind == 'Dropdown' or kind == 'Input' then base = math.max(108, 66 + titleHeight + descriptionHeight) end
        local height = base
        if kind == 'Gauge' then height = 130 end
        if self.Expanded and kind == 'Dropdown' then height = height + 44 + math.min(180, math.max(36, #self.Filtered * 36)) end
        if self.Expanded and kind == 'ColorPicker' then height = height + 194 end
        UI.Place(root, 0, y, width, height)
        UI.Place(self.Title, 16, 12, textWidth, titleHeight)
        UI.Place(self.Description, 16, 16 + titleHeight, textWidth, descriptionHeight)
        self.Description.Visible = self.Description.Text ~= ''
        if kind == 'Gauge' then
            UI.Place(self.Gauge, 16, 25, 80, 80); UI.Place(self.Percent, 0, 0, 80, 80)
            UI.Place(self.Title, 118, 18, width - 134, 24); UI.Place(self.Badge, 118, 47, width - 134, 36); UI.Place(self.Description, 118, 88, width - 134, 24)
        elseif kind == 'Toggle' then
            UI.Place(self.Input, width - 64, 21, 48, 28); UI.Place(self.Indicator, width - 70, 53, 60, 16); UI.Place(self.Tap, 0, 0, width - 76, base)
        elseif kind == 'Button' or kind == 'Keybind' or kind == 'ColorPicker' then UI.Place(self.Input, width - 112, 25, 96, 36)
        elseif self.Input then UI.Place(self.Input, 16, base - 50, width - 32, 36) end
        if kind == 'Slider' then UI.Place(self.Track, 0, 16, width - 32, 5); UI.Place(self.Badge, width - 112, base - 75, 96, 24) end
        if kind == 'Dropdown' then
            self.Search.Visible = self.Expanded; self.List.Visible = self.Expanded
            UI.Place(self.Search, 16, base + 2, width - 32, 34)
            UI.Place(self.List, 16, base + 42, width - 32, height - base - 48); self:RefreshRows()
        elseif kind == 'ColorPicker' then
            self.Gradient.Visible, self.Hue.Visible, self.Hex.Visible = self.Expanded, self.Expanded, self.Expanded
            UI.Place(self.Gradient, 16, base + 4, width - 72, 130); UI.Place(self.Hue, width - 44, base + 4, 28, 130); UI.Place(self.Hex, 16, base + 144, width - 32, 36)
        end
        return height
    end
    if normalize then
        if config.Flag then
            assert(type(config.Flag) == 'string' and config.Flag ~= '' and config.Flag:sub(1, 1) ~= '@', 'Flag must be a nonempty string without an @ prefix')
            self.Flag = (section.Page.Namespace or '') .. config.Flag
            scope:Give(window.State:Bind(self.Flag, default, normalize, changed, onValue))
        else changed(default) end
    end
    scope:Connect(window.ThemeChanged, function() if self.Render then self:Render(self.Value) end end)
    scope:Give(function()
        self.Destroyed = true; self:CancelInteraction()
        local index = table.find(section.Controls, self)
        if index then table.remove(section.Controls, index) end
    end)
    section.Controls[#section.Controls + 1] = self
    self:SetDisabled(self.Disabled); relayout()
    return self
end
Controls.Kinds = {'Toggle', 'Button', 'Slider', 'Dropdown', 'Input', 'Keybind', 'ColorPicker', 'Gauge', 'Label', 'Paragraph'}
return Controls
