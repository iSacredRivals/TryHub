-- One input dispatcher per window, irrespective of catalog/control size.
local function call(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then warn('[SweetUI input] ' .. tostring(err)) end
end
local Input = {}
Input.__index = Input
function Input.new(scope)
    local service = game:GetService('UserInputService')
    local self = setmetatable({Enabled = true, Bindings = {}, Service = service}, Input)
    scope:Connect(service.InputBegan, function(input, processed) self:_Began(input, processed) end)
    scope:Connect(service.InputChanged, function(input)
        local drag = self.Drag
        if drag and (input == drag.Input or (drag.Input.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then drag.Move(input.Position) end
    end)
    scope:Connect(service.InputEnded, function(input)
        if self.Drag and input == self.Drag.Input then self:EndDrag(false) end
        for binding in pairs(self.Bindings) do
            if binding.Held and self:Matches(input, binding.Key) then self:_Release(binding) end
        end
    end)
    scope:Connect(service.WindowFocusReleased, function() self:Cancel() end)
    scope:Give(function() self:Cancel(); self.Bindings = {} end)
    return self
end
function Input:Matches(input, key)
    return key and key ~= Enum.KeyCode.Unknown and (input.KeyCode == key or input.UserInputType == key)
end
function Input:_Release(binding)
    if binding.Held then binding.Held = false; call(binding.Callback, false) end
end
function Input:EndDrag(cancelled)
    local drag = self.Drag; self.Drag = nil
    if drag and drag.Finish then drag.Finish(cancelled) end
end
function Input:Cancel()
    self:EndDrag(true)
    if self.Capturing then local fn = self.Capturing; self.Capturing = nil; fn(nil) end
    for binding in pairs(self.Bindings) do self:_Release(binding) end
end
function Input:SetEnabled(enabled)
    self.Enabled = enabled == true
    if not self.Enabled then self:Cancel() end
end
function Input:Capture(callback)
    self:Cancel()
    self.Capturing = callback
end
function Input:BeginDrag(input, move, finish, owner)
    if not self.Enabled or self.Drag then return false end
    if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return false end
    self.Drag = {Input = input, Move = move, Finish = finish, Owner = owner}
    move(input.Position)
    return true
end
function Input:_Began(input, processed)
    if not self.Enabled then return end
    if self.Capturing then
        local callback = self.Capturing
        if input.KeyCode == Enum.KeyCode.Escape then self.Capturing = nil; callback(nil); return end
        local key = input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode or input.UserInputType
        if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete then key = Enum.KeyCode.Unknown end
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement then return end
        self.Capturing = nil; callback(key); return
    end
    if processed or self.Service:GetFocusedTextBox() then return end
    for binding in pairs(self.Bindings) do
        if binding.Enabled and self:Matches(input, binding.Key) then
            if binding.Hold then
                if not binding.Held then binding.Held = true; call(binding.Callback, true) end
            else call(binding.Callback, binding.Key) end
        end
    end
end
function Input:Bind(scope, key, hold, callback)
    local binding = {Key = key, Hold = hold, Callback = callback, Enabled = true}
    self.Bindings[binding] = true
    scope:Give(function() self:_Release(binding); self.Bindings[binding] = nil end)
    function binding:SetKey(nextKey) self.Router:_Release(self); self.Key = nextKey end
    function binding:SetEnabled(value) self.Enabled = value; if not value then self.Router:_Release(self) end end
    binding.Router = self
    return binding
end
return Input
