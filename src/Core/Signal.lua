--[[
    SweetUILibrary - Custom Signal Engine
    High-performance, memory-leak-safe event emitter implementation.
    Supports Connect, Once, Fire, Wait, Disconnect, and DisconnectAll.
]]

local Signal = {}
Signal.__index = Signal

local Connection = {}
Connection.__index = Connection

-- Creates a new active connection node
local function createConnection(signal, handler)
    local self = setmetatable({
        Connected = true,
        _signal = signal,
        _handler = handler,
        _next = nil,
        _prev = nil,
    }, Connection)

    return self
end

function Connection:Disconnect()
    if not self.Connected then
        return
    end

    self.Connected = false

    local signal = self._signal
    if signal then
        local prev = self._prev
        local nextNode = self._next

        if prev then
            prev._next = nextNode
        else
            signal._head = nextNode
        end

        if nextNode then
            nextNode._prev = prev
        end

        signal._count = math.max(0, signal._count - 1)
    end

    -- Clear references to prevent memory leaks and circular retention
    self._signal = nil
    self._handler = nil
    self._next = nil
    self._prev = nil
end

Connection.disconnect = Connection.Disconnect
Connection.Destroy = Connection.Disconnect
Connection.destroy = Connection.Disconnect

-- Signal constructor
function Signal.new()
    local self = setmetatable({
        _head = nil,
        _waiters = {},
        _count = 0,
        _isDestroyed = false,
    }, Signal)

    return self
end

-- Connects a listener callback to the signal
function Signal:Connect(handler)
    assert(type(handler) == "function", "Signal:Connect expects a function callback")

    if self._isDestroyed then
        error("Cannot connect to a destroyed Signal")
    end

    local connection = createConnection(self, handler)

    if not self._head then
        self._head = connection
    else
        local current = self._head
        while current._next do
            current = current._next
        end
        current._next = connection
        connection._prev = current
    end

    self._count = self._count + 1
    return connection
end

Signal.connect = Signal.Connect

-- Connects a listener that fires only once and immediately disconnects
function Signal:Once(handler)
    assert(type(handler) == "function", "Signal:Once expects a function callback")

    local connection
    connection = self:Connect(function(...)
        if connection and connection.Connected then
            connection:Disconnect()
        end
        handler(...)
    end)

    return connection
end

Signal.once = Signal.Once

-- Yields the current thread until the signal is fired, returning fired arguments
function Signal:Wait()
    if self._isDestroyed then
        return nil
    end

    local runningThread = coroutine.running()
    local connection
    connection = self:Connect(function(...)
        self._waiters[runningThread] = nil
        if connection and connection.Connected then
            connection:Disconnect()
        end
        if coroutine.status(runningThread) == "suspended" then
            task.spawn(runningThread, ...)
        end
    end)

    self._waiters[runningThread] = true
    return coroutine.yield()
end

Signal.wait = Signal.Wait

-- Fires all active connections with the provided arguments
function Signal:Fire(...)
    if self._isDestroyed then
        return
    end

    local snapshot = {}
    local current = self._head
    while current do
        snapshot[#snapshot + 1] = current
        current = current._next
    end
    for _, current in ipairs(snapshot) do
        if current.Connected and current._handler then
            local handler = current._handler
            if task and task.spawn then
                task.spawn(handler, ...)
            else
                local ok, err = pcall(handler, ...)
                if not ok then
                    warn("[SweetUI Signal Error]: " .. tostring(err))
                end
            end
        end
    end
end

Signal.fire = Signal.Fire

-- Disconnects all connected listeners without destroying the signal
function Signal:DisconnectAll()
    local current = self._head
    while current do
        local nextNode = current._next
        current:Disconnect()
        current = nextNode
    end
    self._head = nil
    self._count = 0
end

Signal.disconnectAll = Signal.DisconnectAll

-- Returns the count of active listeners
function Signal:GetCount()
    return self._count
end

-- Destroys the signal and cleans up all listeners
function Signal:Destroy()
    if self._isDestroyed then
        return
    end

    self._isDestroyed = true
    self:DisconnectAll()
    local waiters = self._waiters
    self._waiters = {}
    for thread in pairs(waiters) do
        if coroutine.status(thread) == "suspended" then task.spawn(thread, nil) end
    end
end

Signal.destroy = Signal.Destroy

setmetatable(Signal, {
    __call = function(_)
        return Signal.new()
    end,
})

return Signal
