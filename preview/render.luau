-- Render the ACTUAL SweetUI GUI tree in a local browser through the test runtime.
-- This verifies layout and interactions, not Roblox's renderer or physics.
local Runtime = require('../tests/runtime')
local fs, luau, serde, process = require('@lune/fs'), require('@lune/luau'), require('@lune/serde'), require('@lune/process')
local request = serde.decode('json', process.args[1] or '{}')
local rt = Runtime.new()
local ui = rt:Library(true)
local create = luau.load(fs.readFile('examples/Hub.lua'), {environment = rt.Env})()
local app = create(ui)
local win = app.Window
rt.Services.Workspace.CurrentCamera.ViewportSize = rt.Env.Vector2.new(request.width or 1440, request.height or 960)
rt.Env.advance(.3)
for _, action in ipairs(request.actions or {}) do
    local target = action.id and rt.Instances[tonumber(action.id)]
    if action.type == 'click' and target and not target._destroyed then target.Activated:Fire()
    elseif action.type == 'text' and target and not target._destroyed then
        target.Text = tostring(action.value or '')
        if action.commit then target.FocusLost:Fire(true) end
    elseif action.type == 'scroll' and target and not target._destroyed then target.CanvasPosition = rt.Env.Vector2.new(0, action.value or 0)
    elseif action.type == 'key' then
        local key = rt.Env.Enum.KeyCode[action.key]
        local input = {KeyCode = key, UserInputType = rt.Env.Enum.UserInputType.Keyboard, Position = rt.Env.Vector3.zero}
        rt.Services.UserInputService.InputBegan:Fire(input, false)
        rt.Services.UserInputService.InputEnded:Fire(input, false)
    elseif action.type == 'slider' and target and not target._destroyed then
        local track = target:FindFirstChild('Track', true)
        if track then
            local input = {KeyCode = rt.Env.Enum.KeyCode.Unknown, UserInputType = rt.Env.Enum.UserInputType.MouseButton1, Position = rt.Env.Vector3.new(track.AbsolutePosition.X + math.clamp(action.value, 0, 1) * track.AbsoluteSize.X, 0, 0)}
            target.InputBegan:Fire(input); rt.Services.UserInputService.InputEnded:Fire(input, false)
        end
    end
    rt.Env.advance(.2)
end
local props = {'Name','ClassName','Text','TextSize','TextWrapped','TextTruncate','TextXAlignment','TextYAlignment','TextTransparency','Visible','BackgroundColor3','BackgroundTransparency','BorderSizePixel','Size','Position','AnchorPoint','Rotation','ZIndex','CanvasSize','CanvasPosition','ScrollingEnabled','Scale','MaxSize','CornerRadius','Color','Thickness','Transparency','PlaceholderText','TextEditable','Interactable','Active','Selectable','Image','FontFace'}
local function value(v)
    local kind = typeof(v)
    if kind == 'Color3' then return {r = v.R, g = v.G, b = v.B}
    elseif kind == 'UDim2' then return {x = {scale = v.X.Scale, offset = v.X.Offset}, y = {scale = v.Y.Scale, offset = v.Y.Offset}}
    elseif kind == 'UDim' then return {scale = v.Scale, offset = v.Offset}
    elseif kind == 'Vector2' then return {x = v.X, y = v.Y}
    elseif kind == 'EnumItem' then return v.Name
    elseif kind == 'Font' then return tostring(v.Weight)
    elseif kind == 'NumberSequence' or kind == 'ColorSequence' then
        local keys = {}; for _, point in ipairs(v.Keypoints) do keys[#keys + 1] = {time = point.Time, value = value(point.Value)} end; return keys
    elseif kind == 'string' or kind == 'number' or kind == 'boolean' then return v end
    return nil
end
local function snapshot(instance)
    local node = {id = instance.PreviewId, props = {}, children = {}, events = {}}
    for _, property in ipairs(props) do node.props[property] = value(instance[property]) end
    for name, event in pairs(instance._events) do
        for _, listener in ipairs(event.Listeners) do if listener[1].Connected then node.events[name] = true end end
    end
    for _, child in ipairs(instance:GetChildren()) do if not child._destroyed then node.children[#node.children + 1] = snapshot(child) end end
    return node
end
local result = {tree = snapshot(win.Gui), diagnostics = win.GameBrowser:GetDiagnostics(), title = win.ActivePage and win.ActivePage.Name, capture = win.Input.Capturing ~= nil, destroyed = win.Destroyed}
print('SWEETUI_SNAPSHOT:' .. serde.encode('json', result))
