local Signal = require(script.Parent.Signal)
local Store = {}
Store.__index = Store
local function copy(value, seen)
    if type(value) ~= 'table' then return value end
    seen = seen or {}
    assert(not seen[value], 'Cyclic state is not supported')
    seen[value] = true
    local result = {}
    for key, item in pairs(value) do result[key] = copy(item, seen) end
    seen[value] = nil
    return result
end
local function same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= 'table' then return a == b end
    for key, value in pairs(a) do if not same(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end
local function encode(value, seen, depth)
    assert(depth < 32, 'State nesting is too deep')
    local kind = typeof(value)
    if kind == 'Color3' then return {Type = 'Color3', R = value.R, G = value.G, B = value.B} end
    if kind == 'EnumItem' then return {Type = 'Enum', Enum = tostring(value.EnumType):gsub('^Enum%.', ''), Name = value.Name} end
    if kind == 'number' then assert(value == value and math.abs(value) < math.huge, 'State must contain finite numbers'); return value end
    if kind == 'boolean' or kind == 'string' then return value end
    assert(kind == 'table', 'Unsupported state type: ' .. kind)
    assert(not seen[value], 'Cyclic state is not supported')
    seen[value] = true
    local result, count = {}, 0
    for key, item in pairs(value) do
        assert(type(key) == 'string' or (type(key) == 'number' and key > 0 and key % 1 == 0), 'Invalid state key')
        count = count + 1; assert(count <= 20000, 'Too many state values')
        result[key] = encode(item, seen, depth + 1)
    end
    seen[value] = nil
    return result
end
local function decode(value, depth)
    assert(depth < 32, 'State nesting is too deep')
    if type(value) == 'number' then assert(value == value and math.abs(value) < math.huge, 'Non-finite state') end
    if type(value) ~= 'table' then return value end
    if value.Type == 'Color3' then
        for _, key in ipairs({'R', 'G', 'B'}) do assert(type(value[key]) == 'number' and value[key] >= 0 and value[key] <= 1, 'Invalid color') end
        return Color3.new(value.R, value.G, value.B)
    elseif value.Type == 'Enum' then
        assert(value.Enum == 'KeyCode' or value.Enum == 'UserInputType', 'Unsupported enum')
        return Enum[value.Enum][value.Name]
    end
    local result = {}
    for key, item in pairs(value) do result[key] = decode(item, depth + 1) end
    return result
end
function Store.new()
    return setmetatable({Values = {}, Bindings = {}, Changed = Signal.new(), Destroyed = false}, Store)
end
function Store:Get(key) return copy(self.Values[key]) end
function Store:Bind(key, default, normalize, render, callback)
    assert(type(key) == 'string' and key ~= '', 'Flag must be a nonempty string')
    assert(not self.Bindings[key], 'Duplicate flag: ' .. key)
    local ok, initial = normalize(default)
    assert(ok, initial)
    local saved = self.Values[key]
    if saved ~= nil then
        local valid, value = normalize(saved)
        if valid then initial = value end
    end
    local binding = {Default = copy(default), Normalize = normalize, Render = render, Callback = callback}
    self.Bindings[key] = binding
    self.Values[key] = copy(initial)
    render(copy(initial))
    return function() if self.Bindings[key] == binding then self.Bindings[key] = nil end end
end
function Store:Set(key, value, silent)
    if self.Destroyed then return false, 'Store is destroyed' end
    if type(key) ~= 'string' or key == '' then return false, 'Flag must be a nonempty string' end
    local binding = self.Bindings[key]
    if binding then
        local called, valid, normalized = pcall(binding.Normalize, value)
        if not called then return false, tostring(valid) end
        if not valid then return false, normalized end
        value = normalized
    end
    local valid, serialized = pcall(encode, value, {}, 0)
    if not valid then return false, tostring(serialized) end
    local previous = self.Values[key]
    if same(previous, value) then return true end
    self.Values[key] = copy(value)
    if binding then binding.Render(copy(value)) end
    self.Changed:Fire(key, copy(value), copy(previous))
    if not self.Destroyed and self.Bindings[key] == binding and binding and binding.Callback and not silent then
        local ok, err = pcall(binding.Callback, copy(value))
        if not ok then warn('[SweetUI callback] ' .. tostring(err)) end
    end
    return true
end
function Store:Reset(key)
    local binding = self.Bindings[key]
    if not binding then return false, 'Unknown flag' end
    return self:Set(key, copy(binding.Default))
end
function Store:Export()
    local ok, result = pcall(function()
        return game:GetService('HttpService'):JSONEncode({Library = 'SweetUI', Version = 1, Values = encode(self.Values, {}, 0)})
    end)
    if ok then return result end
    return nil, tostring(result)
end
function Store:Import(json, silent)
    if self.Destroyed then return false, 'Store is destroyed' end
    if type(json) ~= 'string' or #json > 2 * 1024 * 1024 then return false, 'Invalid profile size' end
    local ok, values = pcall(function()
        local payload = game:GetService('HttpService'):JSONDecode(json)
        assert(type(payload) == 'table' and payload.Library == 'SweetUI' and payload.Version == 1 and type(payload.Values) == 'table', 'Unsupported profile')
        return decode(payload.Values, 0)
    end)
    if not ok then return false, tostring(values) end
    if type(values) ~= 'table' then return false, 'Profile values must be a dictionary' end
    local pending = {}
    for key, value in pairs(values) do
        if type(key) ~= 'string' or key == '' then return false, 'Invalid flag name' end
        local binding = self.Bindings[key]
        if binding then
            local called, valid, normalized = pcall(binding.Normalize, value)
            if not called then return false, key .. ': ' .. tostring(valid) end
            if not valid then return false, key .. ': ' .. tostring(normalized) end
            value = normalized
        end
        pending[key] = copy(value)
    end
    -- Validate the entire import before mutating state or calling any callback.
    local changes = {}
    for key, value in pairs(pending) do
        if not same(self.Values[key], value) then changes[#changes + 1] = {key, copy(value), copy(self.Values[key])} end
    end
    for _, change in ipairs(changes) do self.Values[change[1]] = copy(change[2]) end
    for _, change in ipairs(changes) do
        local binding = self.Bindings[change[1]]
        if binding then binding.Render(copy(change[2])) end
    end
    for _, change in ipairs(changes) do
        self.Changed:Fire(change[1], copy(change[2]), copy(change[3]))
        local binding = self.Bindings[change[1]]
        if not silent and binding and binding.Callback then
            local ran, err = pcall(binding.Callback, copy(change[2]))
            if not ran then warn('[SweetUI callback] ' .. tostring(err)) end
        end
    end
    return true
end
function Store:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true; self.Changed:Destroy(); self.Bindings = {}; self.Values = {}
end
Store.Copy, Store.Same = copy, same
return Store
local Signal = require(script.Parent.Signal)
local Store = {}
Store.__index = Store
local function copy(value, seen)
    if type(value) ~= 'table' then return value end
    seen = seen or {}
    assert(not seen[value], 'Cyclic state is not supported')
    seen[value] = true
    local result = {}
    for key, item in pairs(value) do result[key] = copy(item, seen) end
    seen[value] = nil
    return result
end
local function same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= 'table' then return a == b end
    for key, value in pairs(a) do if not same(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end
local function encode(value, seen, depth)
    assert(depth < 32, 'State nesting is too deep')
    local kind = typeof(value)
    if kind == 'Color3' then return {Type = 'Color3', R = value.R, G = value.G, B = value.B} end
    if kind == 'EnumItem' then return {Type = 'Enum', Enum = tostring(value.EnumType):gsub('^Enum%.', ''), Name = value.Name} end
    if kind == 'number' then assert(value == value and math.abs(value) < math.huge, 'State must contain finite numbers'); return value end
    if kind == 'boolean' or kind == 'string' then return value end
    assert(kind == 'table', 'Unsupported state type: ' .. kind)
    assert(not seen[value], 'Cyclic state is not supported')
    seen[value] = true
    local result, count = {}, 0
    for key, item in pairs(value) do
        assert(type(key) == 'string' or (type(key) == 'number' and key > 0 and key % 1 == 0), 'Invalid state key')
        count = count + 1; assert(count <= 20000, 'Too many state values')
        result[key] = encode(item, seen, depth + 1)
    end
    seen[value] = nil
    return result
end
local function decode(value, depth)
    assert(depth < 32, 'State nesting is too deep')
    if type(value) == 'number' then assert(value == value and math.abs(value) < math.huge, 'Non-finite state') end
    if type(value) ~= 'table' then return value end
    if value.Type == 'Color3' then
        for _, key in ipairs({'R', 'G', 'B'}) do assert(type(value[key]) == 'number' and value[key] >= 0 and value[key] <= 1, 'Invalid color') end
        return Color3.new(value.R, value.G, value.B)
    elseif value.Type == 'Enum' then
        assert(value.Enum == 'KeyCode' or value.Enum == 'UserInputType', 'Unsupported enum')
        return Enum[value.Enum][value.Name]
    end
    local result = {}
    for key, item in pairs(value) do result[key] = decode(item, depth + 1) end
    return result
end
function Store.new()
    return setmetatable({Values = {}, Bindings = {}, Changed = Signal.new(), Destroyed = false}, Store)
end
function Store:Get(key) return copy(self.Values[key]) end
function Store:Bind(key, default, normalize, render, callback)
    assert(type(key) == 'string' and key ~= '', 'Flag must be a nonempty string')
    assert(not self.Bindings[key], 'Duplicate flag: ' .. key)
    local ok, initial = normalize(default)
    assert(ok, initial)
    local saved = self.Values[key]
    if saved ~= nil then
        local valid, value = normalize(saved)
        if valid then initial = value end
    end
    local binding = {Default = copy(default), Normalize = normalize, Render = render, Callback = callback}
    self.Bindings[key] = binding
    self.Values[key] = copy(initial)
    render(copy(initial))
    return function() if self.Bindings[key] == binding then self.Bindings[key] = nil end end
end
function Store:Set(key, value, silent)
    if self.Destroyed then return false, 'Store is destroyed' end
    if type(key) ~= 'string' or key == '' then return false, 'Flag must be a nonempty string' end
    local binding = self.Bindings[key]
    if binding then
        local valid, normalized = binding.Normalize(value)
        if not valid then return false, normalized end
        value = normalized
    end
    local valid, serialized = pcall(encode, value, {}, 0)
    if not valid then return false, tostring(serialized) end
    local previous = self.Values[key]
    if same(previous, value) then return true end
    self.Values[key] = copy(value)
    if binding then binding.Render(copy(value)) end
    self.Changed:Fire(key, copy(value), copy(previous))
    if not self.Destroyed and self.Bindings[key] == binding and binding and binding.Callback and not silent then
        local ok, err = pcall(binding.Callback, copy(value))
        if not ok then warn('[SweetUI callback] ' .. tostring(err)) end
    end
    return true
end
function Store:Reset(key)
    local binding = self.Bindings[key]
    if not binding then return false, 'Unknown flag' end
    return self:Set(key, copy(binding.Default))
end
function Store:Export()
    local ok, result = pcall(function()
        return game:GetService('HttpService'):JSONEncode({Library = 'SweetUI', Version = 1, Values = encode(self.Values, {}, 0)})
    end)
    if ok then return result end
    return nil, tostring(result)
end
function Store:Import(json, silent)
    if self.Destroyed then return false, 'Store is destroyed' end
    if type(json) ~= 'string' or #json > 2 * 1024 * 1024 then return false, 'Invalid profile size' end
    local ok, values = pcall(function()
        local payload = game:GetService('HttpService'):JSONDecode(json)
        assert(type(payload) == 'table' and payload.Library == 'SweetUI' and payload.Version == 1 and type(payload.Values) == 'table', 'Unsupported profile')
        return decode(payload.Values, 0)
    end)
    if not ok then return false, tostring(values) end
    if type(values) ~= 'table' then return false, 'Profile values must be a dictionary' end
    local pending = {}
    for key, value in pairs(values) do
        if type(key) ~= 'string' or key == '' then return false, 'Invalid flag name' end
        local binding = self.Bindings[key]
        if binding then
            local valid, normalized = binding.Normalize(value)
            if not valid then return false, key .. ': ' .. tostring(normalized) end
            value = normalized
        end
        pending[key] = copy(value)
    end
    -- Validate the entire import before mutating state or calling any callback.
    local changes = {}
    for key, value in pairs(pending) do
        if not same(self.Values[key], value) then changes[#changes + 1] = {key, copy(value), copy(self.Values[key])} end
    end
    for _, change in ipairs(changes) do self.Values[change[1]] = copy(change[2]) end
    for _, change in ipairs(changes) do
        local binding = self.Bindings[change[1]]
        if binding then binding.Render(copy(change[2])) end
    end
    for _, change in ipairs(changes) do
        self.Changed:Fire(change[1], copy(change[2]), copy(change[3]))
        local binding = self.Bindings[change[1]]
        if not silent and binding and binding.Callback then
            local ran, err = pcall(binding.Callback, copy(change[2]))
            if not ran then warn('[SweetUI callback] ' .. tostring(err)) end
        end
    end
    return true
end
function Store:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true; self.Changed:Destroy(); self.Bindings = {}; self.Values = {}
end
Store.Copy, Store.Same = copy, same
return Store
