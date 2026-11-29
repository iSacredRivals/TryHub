local UI = {}
function UI.New(class, props, parent)
    local instance = Instance.new(class)
    for key, value in pairs(props or {}) do instance[key] = value end
    instance.Parent = parent
    return instance
end
function UI.Corner(root, radius) return UI.New('UICorner', {CornerRadius = UDim.new(0, radius or 16)}, root) end
function UI.Place(root, x, y, width, height)
    root.Position = UDim2.fromOffset(x, y)
    root.Size = UDim2.fromOffset(math.max(0, width), math.max(0, height))
end
function UI.Bind(window, root, props)
    window._themeBindings[root] = props
    for property, token in pairs(props) do root[property] = window.Theme[token] end
    return root
end
function UI.Frame(window, parent, name, token, radius)
    local root = UI.New('Frame', {Name = name, BackgroundColor3 = window.Theme[token or 'Card'], BorderSizePixel = 0, Size = UDim2.fromScale(1, 1)}, parent)
    UI.Bind(window, root, {BackgroundColor3 = token or 'Card'})
    if radius then UI.Corner(root, radius) end
    return root
end
function UI.Stroke(window, root, transparency, token)
    return UI.Bind(window, UI.New('UIStroke', {Color = window.Theme[token or 'Accent'], Transparency = transparency or .88, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, root), {Color = token or 'Accent'})
end
function UI.Text(window, parent, text, size, token, weight)
    return UI.Bind(window, UI.New('TextLabel', {
        Name = 'Text', BackgroundTransparency = 1, BorderSizePixel = 0,
        Text = tostring(text or ''), TextSize = size or 14, TextColor3 = window.Theme[token or 'Text'],
        FontFace = window.Fonts[weight or 'Regular'], TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        Size = UDim2.fromScale(1, 1), Active = false,
    }, parent), {TextColor3 = token or 'Text'})
end
function UI.Button(window, parent, name, text, token, radius)
    local root = UI.New('TextButton', {
        Name = name, Text = text or '', TextSize = 14, FontFace = window.Fonts.Medium,
        TextColor3 = window.Theme.Text, BackgroundColor3 = window.Theme[token or 'Selection'],
        BorderSizePixel = 0, AutoButtonColor = false, Active = true, Selectable = true,
        Size = UDim2.fromOffset(44, 40),
    }, parent)
    UI.Corner(root, radius or 10)
    UI.Bind(window, root, {TextColor3 = 'Text', BackgroundColor3 = token or 'Selection'})
    return root
end
function UI.Box(window, parent, name, placeholder)
    local root = UI.New('TextBox', {
        Name = name, Text = '', PlaceholderText = placeholder or '', ClearTextOnFocus = false,
        FontFace = window.Fonts.Regular, TextSize = 14, TextColor3 = window.Theme.Text,
        PlaceholderColor3 = window.Theme.Soft, BackgroundColor3 = window.Theme.Selection,
        BorderSizePixel = 0, TextXAlignment = Enum.TextXAlignment.Left,
        Size = UDim2.fromOffset(200, 40), ClipsDescendants = true,
    }, parent)
    UI.Corner(root, 10)
    UI.New('UIPadding', {PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)}, root)
    return UI.Bind(window, root, {TextColor3 = 'Text', PlaceholderColor3 = 'Soft', BackgroundColor3 = 'Selection'})
end
function UI.Card(window, parent, name)
    local root = UI.Frame(window, parent, name, 'Card', 22)
    root.BackgroundTransparency = .28
    UI.Stroke(window, root, .88)
    local sheen = UI.Frame(window, root, 'GlassHighlight', 'Accent', 22)
    sheen.BackgroundTransparency = .97
    UI.New('UIGradient', {Rotation = 90, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)})}, sheen)
    return root
end
function UI.Scroll(window, parent, name)
    return UI.Bind(window, UI.New('ScrollingFrame', {
        Name = name, BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = window.Theme.Accent,
        CanvasSize = UDim2.new(), CanvasPosition = Vector2.zero,
        ScrollingDirection = Enum.ScrollingDirection.Y, Active = true, ClipsDescendants = true,
        ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
    }, parent), {ScrollBarImageColor3 = 'Accent'})
end
function UI.Measure(text, width, size)
    if text == '' then return 0 end
    local ok, result = pcall(function()
        return game:GetService('TextService'):GetTextSize(text, size, Enum.Font.Gotham, Vector2.new(math.max(1, width), 10000)).Y
    end)
    return math.max(size + 4, ok and math.ceil(result) + 4 or math.ceil(#text * size * .54 / math.max(1, width)) * (size + 4))
end
function UI.Icon(window, parent, name, token)
    local root = UI.Frame(window, parent, 'Icon_' .. name, token or 'Muted')
    root.BackgroundTransparency = 1
    root.Size = UDim2.fromOffset(22, 22)
    local function line(ax, ay, bx, by)
        local dx, dy = bx - ax, by - ay
        local shape = UI.Frame(window, root, 'Line', token or 'Muted', 1)
        shape.AnchorPoint = Vector2.new(.5, .5)
        UI.Place(shape, (ax + bx) / 2, (ay + by) / 2, math.sqrt(dx * dx + dy * dy), 1.5)
        shape.Rotation = math.deg(math.atan2(dy, dx))
    end
    if name == 'Close' then line(5, 5, 17, 17); line(17, 5, 5, 17)
    elseif name == 'Settings' then
        for row = 0, 2 do line(3, 5 + row * 6, 19, 5 + row * 6); line(7 + (row % 2) * 6, 3 + row * 6, 7 + (row % 2) * 6, 7 + row * 6) end
    elseif name == 'Search' then
        local circle = UI.Frame(window, root, 'Circle', token or 'Muted', 8)
        circle.BackgroundTransparency = 1; UI.Place(circle, 3, 3, 12, 12); UI.Stroke(window, circle, 0, token or 'Muted'); line(14, 14, 20, 20)
    elseif name == 'Menu' then line(3, 5, 19, 5); line(3, 11, 19, 11); line(3, 17, 19, 17)
    else
        for row = 0, 1 do for col = 0, 1 do
            local cell = UI.Frame(window, root, 'Cell', token or 'Muted', 2)
            cell.BackgroundTransparency = 1; UI.Place(cell, 3 + col * 10, 3 + row * 10, 6, 6); UI.Stroke(window, cell, 0, token or 'Muted')
        end end
    end
    return root
end
return UI
