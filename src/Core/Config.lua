-- One argument parser for sections, direct page controls, and declarative setup.
local Config = {}
Config.Kinds = {'Toggle','Button','Slider','Dropdown','Input','Keybind','ColorPicker','Gauge','Label','Paragraph'}
local kinds = {}
for _, kind in ipairs(Config.Kinds) do kinds[kind:lower()] = kind end
function Config.Kind(value)
    return type(value) == 'string' and kinds[value:lower():gsub('[%s_-]', '')] or nil
end
function Config.Named(value, fallback)
    if value == nil then return {Name = fallback} end
    if type(value) == 'string' then return {Name = value} end
    assert(type(value) == 'table', 'Expected a name or configuration table')
    return table.clone(value)
end
function Config.Control(kind, options, a, b, c)
    if type(options) == 'table' then return table.clone(options) end
    assert(options == nil or type(options) == 'string', kind .. ' expects a name or configuration table')
    local config = {Name = options or kind}
    if type(a) == 'function' then config.Callback = a; return config end
    if kind == 'Slider' then
        config.Range = a
        if type(b) == 'function' then config.Callback = b else config.Default, config.Callback = b, c end
    elseif kind == 'Dropdown' then
        config.Options = a
        if type(b) == 'function' then config.Callback = b else config.Default, config.Callback = b, c end
    elseif kind == 'Paragraph' then config.Content = a
    elseif kind == 'Gauge' then config.Max, config.Default = a, b
    elseif kind == 'Keybind' then config.Key, config.Callback = a, b
    elseif kind == 'ColorPicker' then config.Color, config.Callback = a, b
    elseif kind ~= 'Label' and kind ~= 'Button' then config.Default, config.Callback = a, b end
    return config
end
return Config
