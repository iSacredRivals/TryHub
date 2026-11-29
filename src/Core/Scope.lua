-- Own every connection, task, instance, and child scope at the point of creation.
local Scope = {}
Scope.__index = Scope
local function dispose(item)
    local kind = typeof(item)
    if type(item) == 'function' then item()
    elseif kind == 'RBXScriptConnection' or (type(item) == 'table' and item.Disconnect) then item:Disconnect()
    elseif kind == 'Instance' or (type(item) == 'table' and item.Destroy) then item:Destroy()
    elseif type(item) == 'thread' and coroutine.status(item) ~= 'dead' then
        if coroutine.running() == item then task.defer(function() pcall(task.cancel, item) end)
        else task.cancel(item) end
    end
end
function Scope.new() return setmetatable({Alive = true, _items = {}, _next = 0}, Scope) end
function Scope:Give(item)
    if not item then return item end
    if not self.Alive then pcall(dispose, item); return item end
    self._next = self._next + 1
    self._items[self._next] = item
    return item
end
function Scope:Connect(signal, fn)
    return self:Give(signal:Connect(function(...) if self.Alive then fn(...) end end))
end
function Scope:Child()
    local child = Scope.new()
    self._next = self._next + 1
    child._parent, child._parentKey = self, self._next
    self._items[self._next] = child
    if not self.Alive then child:Destroy() end
    return child
end
function Scope:Spawn(fn)
    if not self.Alive then return nil end
    self._next = self._next + 1
    local key = self._next
    local thread = coroutine.create(function()
        local ok, err = pcall(fn)
        self._items[key] = nil
        if not ok then warn('[SweetUI task] ' .. tostring(err)) end
    end)
    self._items[key] = thread
    task.spawn(thread)
    return thread
end
function Scope:Delay(seconds, fn)
    if not self.Alive then return nil end
    self._next = self._next + 1
    local key = self._next
    local thread = task.delay(seconds, function()
        if self.Alive then
            local ok, err = pcall(fn)
            if not ok then warn('[SweetUI task] ' .. tostring(err)) end
        end
        self._items[key] = nil
    end)
    self._items[key] = thread
    return thread
end
function Scope:Cancel(thread)
    for key, item in pairs(self._items) do if item == thread then self._items[key] = nil; break end end
    if thread and coroutine.status(thread) ~= 'dead' and coroutine.running() ~= thread then pcall(task.cancel, thread) end
end
function Scope:Destroy()
    if not self.Alive then return end
    self.Alive = false
    if self._parent then self._parent._items[self._parentKey] = nil; self._parent = nil end
    local items = self._items
    self._items = {}
    local keys = {}
    for key in pairs(items) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return a > b end)
    for _, index in ipairs(keys) do
        if items[index] then
            local ok, err = pcall(dispose, items[index])
            if not ok then warn('[SweetUI cleanup] ' .. tostring(err)) end
        end
    end
end
return Scope
-- Own every connection, task, instance, and child scope at the point of creation.
local Scope = {}
Scope.__index = Scope
local function dispose(item)
    local kind = typeof(item)
    if type(item) == 'function' then item()
    elseif kind == 'RBXScriptConnection' or (type(item) == 'table' and item.Disconnect) then item:Disconnect()
    elseif kind == 'Instance' or (type(item) == 'table' and item.Destroy) then item:Destroy()
    elseif type(item) == 'thread' and coroutine.status(item) ~= 'dead' and coroutine.running() ~= item then task.cancel(item) end
end
function Scope.new() return setmetatable({Alive = true, _items = {}, _next = 0}, Scope) end
function Scope:Give(item)
    if not item then return item end
    if not self.Alive then pcall(dispose, item); return item end
    self._next = self._next + 1
    self._items[self._next] = item
    return item
end
function Scope:Connect(signal, fn)
    return self:Give(signal:Connect(function(...) if self.Alive then fn(...) end end))
end
function Scope:Child()
    local child = Scope.new()
    self._next = self._next + 1
    child._parent, child._parentKey = self, self._next
    self._items[self._next] = child
    if not self.Alive then child:Destroy() end
    return child
end
function Scope:Spawn(fn)
    if not self.Alive then return nil end
    self._next = self._next + 1
    local key = self._next
    local thread = coroutine.create(function()
        local ok, err = pcall(fn)
        self._items[key] = nil
        if not ok then warn('[SweetUI task] ' .. tostring(err)) end
    end)
    self._items[key] = thread
    task.spawn(thread)
    return thread
end
function Scope:Delay(seconds, fn)
    if not self.Alive then return nil end
    self._next = self._next + 1
    local key = self._next
    local thread = task.delay(seconds, function()
        self._items[key] = nil
        if self.Alive then fn() end
    end)
    self._items[key] = thread
    return thread
end
function Scope:Cancel(thread)
    for key, item in pairs(self._items) do if item == thread then self._items[key] = nil; break end end
    if thread and coroutine.status(thread) ~= 'dead' and coroutine.running() ~= thread then pcall(task.cancel, thread) end
end
function Scope:Destroy()
    if not self.Alive then return end
    self.Alive = false
    if self._parent then self._parent._items[self._parentKey] = nil; self._parent = nil end
    local items = self._items
    self._items = {}
    local keys = {}
    for key in pairs(items) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return a > b end)
    for _, index in ipairs(keys) do
        if items[index] then
            local ok, err = pcall(dispose, items[index])
            if not ok then warn('[SweetUI cleanup] ' .. tostring(err)) end
        end
    end
end
return Scope
