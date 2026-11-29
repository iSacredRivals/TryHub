local Scope = require(script.Parent.Parent.Core.Scope)
local Signal = require(script.Parent.Parent.Core.Signal)
local Store = require(script.Parent.Parent.Core.Store)
local Input = require(script.Parent.Parent.Core.Input)
local Theme = require(script.Parent.Parent.Core.Theme)
local Storage = require(script.Parent.Parent.Core.Storage)
local UI = require(script.Parent.Parent.Core.UI)
local Page = require(script.Parent.Page)
local Browser = require(script.Parent.Parent.Hub.Browser)
local Catalog = require(script.Parent.Parent.Hub.Catalog)
local Window = {}
Window.__index = Window
function Window.new(config)
    config = config or {}
    assert(type(config) == 'table', 'Window configuration must be a table')
    for _, key in ipairs({'Width', 'Height'}) do
        local value = config[key]
        assert(value == nil or (type(value) == 'number' and value == value and value >= 280 and value < 10000), key .. ' must be a finite number of at least 280')
    end
    local player = game:GetService('Players').LocalPlayer
    assert(player, 'SweetUI runs on the client; require it from a LocalScript')
    local parent = config.Parent or player:FindFirstChildOfClass('PlayerGui') or player:WaitForChild('PlayerGui', 10)
    assert(parent and typeof(parent) == 'Instance', 'PlayerGui or a valid Parent is required')
    local scope = Scope.new()
    local self = setmetatable({Scope = scope, Config = config, Name = config.Name or config.Title or 'SweetUI', Pages = {}, Visible = true,
        Destroyed = false, Theme = Theme.Resolve(config.Theme), ThemeChanged = scope:Give(Signal.new()), State = scope:Give(Store.new()),
        _themeBindings = setmetatable({}, {__mode = 'k'}), _gameGeneration = 0, Toasts = {}, Storage = Storage.new(config.Storage)}, Window)
    self.Changed = self.State.Changed
    local family = config.FontFamily or 'rbxasset://fonts/families/Roboto.json'
    self.Fonts = {Regular = Font.new(family, Enum.FontWeight.Regular, Enum.FontStyle.Normal), Medium = Font.new(family, Enum.FontWeight.Medium, Enum.FontStyle.Normal), Bold = Font.new(family, Enum.FontWeight.Bold, Enum.FontStyle.Normal)}
    self.Input = Input.new(scope)
    self.Gui = scope:Give(UI.New('ScreenGui', {Name = 'SweetUI_' .. self.Name:gsub('[^%w_]', '_'), ResetOnSpawn = false,
        IgnoreGuiInset = true, DisplayOrder = config.DisplayOrder or 80, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}))
    self.Gui.Parent = parent
    self.Dim = UI.Frame(self, self.Gui, 'Backdrop', 'Shell'); self.Dim.BackgroundTransparency = .75; self.Dim.Visible = config.Dim ~= false
    if config.Blur ~= false then self.Blur = scope:Give(UI.New('BlurEffect', {Name = 'SweetUI_Blur', Size = config.BlurSize or 3, Enabled = true}, game:GetService('Lighting'))) end
    self.Shell = UI.Card(self, self.Gui, 'Window'); self.Shell.BackgroundTransparency = .18; self.Shell.ClipsDescendants = true; self.Shell.Active = true
    UI.Corner(self.Shell, 28); self.Shell.AnchorPoint = Vector2.new(.5, .5)
    self.Scale = UI.New('UIScale', {Scale = 1}, self.Shell)
    self.Sidebar = UI.Card(self, self.Shell, 'Sidebar'); self.Sidebar.BackgroundTransparency = .26
    self.BrandIcon = UI.Button(self, self.Sidebar, 'Brand', 'S', 'Selection', 12); self.BrandIcon.TextSize = 22
    if config.Logo then
        self.BrandIcon.Text = ''
        UI.New('ImageLabel', {Name = 'Logo', Image = tostring(config.Logo), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Fit}, self.BrandIcon)
    end
    self.Brand = UI.Text(self, self.Sidebar, self.Name, 18, 'Text', 'Medium')
    self.Edition = UI.Text(self, self.Sidebar, config.Subtitle or 'By Darling', 11, 'Muted')
    self.NavLabel = UI.Text(self, self.Sidebar, 'WORKSPACE', 10, 'Soft', 'Medium')
    self.NavSearch = UI.Box(self, self.Sidebar, 'PageSearch', 'Find a page...')
    self.Nav = UI.Scroll(self, self.Sidebar, 'Navigation')
    self.Footer = UI.Text(self, self.Sidebar, config.Footer or 'Made for every experience.', 11, 'Soft')
    self.Main = UI.Frame(self, self.Shell, 'Main', 'Shell'); self.Main.BackgroundTransparency = 1
    self.Header = UI.Frame(self, self.Main, 'DragArea', 'Shell'); self.Header.BackgroundTransparency = 1; self.Header.Active = true
    self.Title = UI.Text(self, self.Header, 'Welcome', 30, 'Text', 'Bold')
    self.Subtitle = UI.Text(self, self.Header, 'Welcome, ' .. player.DisplayName, 14, 'Muted')
    self.Profile = UI.Button(self, self.Main, 'Profile', player.DisplayName:sub(1, 1):upper(), 'Raised', 12)
    self.Photo = UI.New('ImageLabel', {Name = 'Avatar', Image = 'rbxthumb://type=AvatarHeadShot&id=' .. player.UserId .. '&w=150&h=150', BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1)}, self.Profile); UI.Corner(self.Photo, 12)
    self.ProfileName = UI.Text(self, self.Main, player.DisplayName, 14, 'Text', 'Medium')
    self.ProfileHandle = UI.Text(self, self.Main, '@' .. player.Name, 12, 'Muted')
    self.Menu = UI.Button(self, self.Main, 'Menu', '', 'Selection'); UI.Place(UI.Icon(self, self.Menu, 'Menu'), 9, 9, 22, 22)
    self.Minimize = UI.Button(self, self.Main, 'Minimize', '-', 'Selection', 8)
    self.Close = UI.Button(self, self.Main, 'Close', '', 'Selection', 8); UI.Place(UI.Icon(self, self.Close, 'Close'), 7, 7, 22, 22)
    self.Content = UI.Scroll(self, self.Main, 'Content')
    self.Restore = UI.Button(self, self.Gui, 'RestoreSweetUI', 'S', 'Selection', 12); self.Restore.Visible = false; self.Restore.TextSize = 22
    UI.Stroke(self, self.Restore, .7)
    self.ToggleKey = config.ToggleKey or Enum.KeyCode.RightControl
    scope:Connect(self.Menu.Activated, function() self.DrawerOpen = not self.DrawerOpen; self:Layout() end)
    scope:Connect(self.Minimize.Activated, function() self:Hide() end)
    scope:Connect(self.Restore.Activated, function() self:Show() end)
    scope:Connect(self.Close.Activated, function() self:Destroy() end)
    scope:Connect(self.NavSearch:GetPropertyChangedSignal('Text'), function() self:_LayoutNav() end)
    local service = game:GetService('UserInputService')
    scope:Connect(service.InputBegan, function(input, processed)
        if processed or service:GetFocusedTextBox() then return end
        if self.Modal then
            if input.KeyCode == Enum.KeyCode.Escape then self.Modal:Resolve(false)
            elseif input.KeyCode == Enum.KeyCode.Return then self.Modal:Resolve(true) end
        elseif input.KeyCode == self.ToggleKey then self:Toggle() end
    end)
    scope:Connect(self.Header.InputBegan, function(input)
        if self.Compact or config.Draggable == false then return end
        local origin, start = self.Offset or Vector2.zero, input.Position
        self.Input:BeginDrag(input, function(position)
            self.Offset = origin + Vector2.new(position.X - start.X, position.Y - start.Y); self:Layout()
        end, nil, self)
    end)
    local cameraConnection
    local function bindCamera()
        if cameraConnection then cameraConnection:Disconnect() end
        local camera = workspace.CurrentCamera
        if camera then cameraConnection = camera:GetPropertyChangedSignal('ViewportSize'):Connect(function() self:Layout() end) end
        self:Layout()
    end
    scope:Connect(workspace:GetPropertyChangedSignal('CurrentCamera'), bindCamera)
    scope:Give(function() if cameraConnection then cameraConnection:Disconnect() end end)
    scope:Connect(self.Gui.Destroying, function() self:Destroy() end)
    scope:Give(function() self.Destroyed = true; self._gameGeneration = self._gameGeneration + 1 end)
    scope:Connect(self.State.Changed, function()
        if self._autoSaveDelay then
            if self._saveTask then scope:Cancel(self._saveTask) end
            self._saveTask = scope:Delay(self._autoSaveDelay, function()
                self._saveTask = nil
                local ok, err = self:SaveProfile(self._profileName)
                if not ok then self:_Report(err) end
            end)
        end
    end)
    bindCamera()
    return self
end
function Window:_Report(message)
    warn('[SweetUI] ' .. tostring(message))
    if self.Config.OnError then pcall(self.Config.OnError, tostring(message)) end
end
function Window:Relayout()
    if self.Destroyed or self._layoutTask then return end
    self._layoutTask = self.Scope:Delay(0, function() self._layoutTask = nil; self:Layout() end)
end
function Window:_LayoutNav()
    local query = self.NavSearch.Text:lower()
    local y = 0
    for _, page in ipairs(self.Pages) do
        if page.Nav then
            local visible = not page.Destroyed and page.Name:lower():find(query, 1, true) ~= nil
            page.Nav.Button.Visible = visible
            if visible then UI.Place(page.Nav.Button, 0, y, 196, 50); y = y + 58 end
        end
    end
    self.Nav.CanvasSize = UDim2.fromOffset(0, y)
end
function Window:Page(config)
    assert(not self.Destroyed, 'Window is destroyed')
    if type(config) == 'string' then config = {Name = config} end
    config = config or {}
    local page = Page.new(self, config)
    self.Pages[#self.Pages + 1] = page
    if not config.Hidden then
        local scope = page.Scope:Child()
        local button = scope:Give(UI.Button(self, self.Nav, 'Page_' .. page.Name, '', 'Sidebar', 14)); button.BackgroundTransparency = 1
        local fill = UI.Frame(self, button, 'Selected', 'Selection', 14)
        local marker = UI.Frame(self, fill, 'Marker', 'Accent', 2); UI.Place(marker, 0, 15, 2, 20)
        local glyph = UI.Icon(self, button, config.Icon or 'Grid'); UI.Place(glyph, 15, 14, 22, 22)
        local title = UI.Text(self, button, page.Name, 16, 'Muted', 'Medium'); UI.Place(title, 48, 0, 144, 50)
        page.Nav = {Scope = scope, Button = button, Fill = fill, Title = title}
        scope:Connect(button.Activated, function() self:SelectPage(page) end)
    end
    if not self.ActivePage and not config.Hidden then self:SelectPage(page) end
    self:Relayout()
    return page
end
Window.CreateTab = Window.Page
Window.Tab = Window.Page
function Window:SelectPage(page)
    if self.Destroyed or page.Destroyed or page.Window ~= self then return false end
    for _, item in ipairs(self.Pages) do
        item.Root.Visible = item == page
        if item.Nav then item.Nav.Fill.Visible = item == page; item.Nav.Title.TextColor3 = item == page and self.Theme.Text or self.Theme.Muted end
        if item ~= page then for _, section in ipairs(item.Sections) do for _, control in ipairs(section.Controls) do if control.Expanded then control.Expanded = false end end end end
    end
    self.ActivePage = page; self.Title.Text = page.Name; self.Subtitle.Text = page.Description
    self.Content.CanvasPosition = Vector2.zero; self.DrawerOpen = false; self:Layout()
    return true
end
function Window:Layout()
    if self.Destroyed then return end
    local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
    self.Compact = viewport.X < 760
    local width = math.max(280, math.min(self.Config.Width or 1140, viewport.X - 24))
    local height = math.max(280, math.min(self.Config.Height or 768, viewport.Y - 24))
    local fit = math.min(1, (viewport.X - 12) / width, (viewport.Y - 12) / height)
    self.Scale.Scale = fit
    local offset = self.Compact and Vector2.zero or (self.Offset or Vector2.zero)
    offset = Vector2.new(math.clamp(offset.X, -viewport.X / 2 + 100, viewport.X / 2 - 100), math.clamp(offset.Y, -viewport.Y / 2 + height * fit / 2 + 8, math.max(0, viewport.Y / 2 - 64)))
    self.Offset = offset
    UI.Place(self.Shell, viewport.X / 2 + offset.X, viewport.Y / 2 + offset.Y, width, height)
    local sidebarWidth, padding = 220, 18
    UI.Place(self.Sidebar, padding, padding, sidebarWidth, height - padding * 2)
    self.Sidebar.Visible = not self.Compact or self.DrawerOpen
    self.Sidebar.ZIndex = self.Compact and 20 or 1
    if self.Compact then
        for _, child in ipairs(self.Sidebar:GetDescendants()) do if child:IsA('GuiObject') then child.ZIndex = 21 end end
    end
    UI.Place(self.BrandIcon, 16, 24, 40, 40); UI.Place(self.Brand, 69, 20, 140, 28); UI.Place(self.Edition, 69, 48, 140, 20)
    UI.Place(self.NavLabel, 26, 94, 170, 20); UI.Place(self.NavSearch, 12, 126, 196, 36)
    UI.Place(self.Nav, 12, 178, 196, math.max(40, height - 270)); UI.Place(self.Footer, 20, height - 82, 180, 24)
    self:_LayoutNav()
    local mainX = self.Compact and padding or padding + sidebarWidth + 22
    local mainWidth = width - mainX - padding
    UI.Place(self.Main, mainX, padding, mainWidth, height - padding * 2)
    self.Menu.Visible = self.Compact
    local titleX = self.Compact and 52 or 0
    UI.Place(self.Menu, 0, 8, 40, 40)
    UI.Place(self.Header, titleX, 0, mainWidth - titleX - 96, 88)
    UI.Place(self.Title, 0, 6, mainWidth - titleX - 100, 40); self.Title.TextSize = self.Compact and 24 or 30
    UI.Place(self.Subtitle, 0, 48, mainWidth - titleX - 100, 24)
    UI.Place(self.Minimize, mainWidth - 86, 8, 36, 36); UI.Place(self.Close, mainWidth - 40, 8, 36, 36)
    local showProfile = mainWidth >= 760
    self.Profile.Visible, self.ProfileName.Visible, self.ProfileHandle.Visible = showProfile, showProfile, showProfile
    if showProfile then
        UI.Place(self.Profile, mainWidth - 286, 8, 42, 42); UI.Place(self.ProfileName, mainWidth - 232, 7, 136, 24); UI.Place(self.ProfileHandle, mainWidth - 232, 32, 136, 22)
        self.Title.Size = UDim2.fromOffset(mainWidth - 310, 40); self.Subtitle.Size = UDim2.fromOffset(mainWidth - 310, 24)
    end
    local contentHeight = math.max(100, height - 136)
    UI.Place(self.Content, 0, 100, mainWidth, contentHeight)
    if self.ActivePage then
        local canvas = self.ActivePage:Layout(mainWidth - 6, contentHeight)
        self.Content.CanvasSize = UDim2.fromOffset(0, canvas)
        self.Content.ScrollingEnabled = self.ActivePage.Browser == nil
    end
    UI.Place(self.Restore, 16, viewport.Y - 66, 48, 48)
    for index, toast in ipairs(self.Toasts) do UI.Place(toast.Root, viewport.X - math.min(350, viewport.X - 24) - 12, viewport.Y - 20 - index * 90, math.min(350, viewport.X - 24), 78) end
end
function Window:SetTheme(colors)
    self.Theme = Theme.Resolve(colors)
    for instance, properties in pairs(self._themeBindings) do if instance.Parent then for property, token in pairs(properties) do instance[property] = self.Theme[token] end end end
    self.ThemeChanged:Fire(self.Theme)
    if self.ActivePage then self:SelectPage(self.ActivePage) end
end
function Window:SetAccent(color) local colors = table.clone(self.Theme); colors.Accent = color; self:SetTheme(colors) end
function Window:Show()
    if self.Destroyed then return end
    self.Visible = true; self.Shell.Visible = true; self.Restore.Visible = false; self.Dim.Visible = self.Config.Dim ~= false
    if self.Blur then self.Blur.Enabled = true end
    self.Input:SetEnabled(not self.Modal); self:Layout()
end
function Window:Hide()
    if self.Destroyed then return end
    if self.Modal then self.Modal:Resolve(false, true) end
    self.Visible = false; self.Shell.Visible = false; self.Restore.Visible = true; self.Dim.Visible = false
    if self.Blur then self.Blur.Enabled = false end
    self.Input:SetEnabled(false)
end
function Window:Toggle() if self.Visible then self:Hide() else self:Show() end end
function Window:SetTitle(title) self.Name = tostring(title); self.Brand.Text = self.Name end
function Window:SetSubtitle(subtitle) self.Edition.Text = tostring(subtitle) end
function Window:SetDraggable(enabled) self.Config.Draggable = enabled == true end
function Window:SetToggleKey(key) assert(typeof(key) == 'EnumItem' and tostring(key.EnumType) == 'Enum.KeyCode', 'Expected KeyCode'); self.ToggleKey = key end
function Window:Notify(config)
    if self.Destroyed then return nil end
    config = type(config) == 'string' and {Title = config} or config or {}
    while #self.Toasts >= 4 do self.Toasts[1]:Close() end
    local scope = self.Scope:Child()
    local toast = {Scope = scope, Window = self}
    toast.Root = scope:Give(UI.Card(self, self.Gui, 'Notification')); toast.Root.ZIndex = 100
    local title = UI.Text(self, toast.Root, config.Title or 'Notice', 14, 'Text', 'Medium'); title.ZIndex = 101; UI.Place(title, 16, 12, 280, 22); title.Size = UDim2.new(1, -64, 0, 22)
    local content = UI.Text(self, toast.Root, config.Content or '', 12, 'Muted'); content.ZIndex = 101; content.TextWrapped = true; UI.Place(content, 16, 36, 280, 32); content.Size = UDim2.new(1, -32, 0, 32)
    local close = UI.Button(self, toast.Root, 'Close', 'x'); close.ZIndex = 102; close.AnchorPoint = Vector2.new(1, 0); close.Position = UDim2.new(1, -8, 0, 8); close.Size = UDim2.fromOffset(24, 24)
    function toast:Close()
        if self.Closed then return end
        self.Closed = true; scope:Destroy(); local index = table.find(self.Window.Toasts, self); if index then table.remove(self.Window.Toasts, index) end; self.Window:Relayout()
    end
    scope:Connect(close.Activated, function() toast:Close() end)
    scope:Connect(toast.Root.Destroying, function() toast:Close() end)
    scope:Give(function() toast.Closed = true end)
    self.Toasts[#self.Toasts + 1] = toast
    if config.Duration ~= 0 then scope:Delay(config.Duration or 4, function() toast:Close() end) end
    self:Layout(); return toast
end
function Window:Confirm(config)
    if self.Destroyed then return nil end
    config = config or {}
    if self.Modal then self.Modal:Resolve(false) end
    local scope = self.Scope:Child()
    local modal = {Scope = scope, Window = self, Resolved = scope:Give(Signal.new())}
    local backdrop = scope:Give(UI.Frame(self, self.Gui, 'ModalBackdrop', 'Shell')); backdrop.BackgroundTransparency = .35; backdrop.ZIndex = 500
    local dialog = UI.Card(self, backdrop, 'Dialog'); dialog.ZIndex = 501; dialog.AnchorPoint = Vector2.new(.5, .5); dialog.Position = UDim2.fromScale(.5, .5); dialog.Size = UDim2.new(1, -32, 0, 220)
    UI.New('UISizeConstraint', {MaxSize = Vector2.new(420, 220)}, dialog)
    local title = UI.Text(self, dialog, config.Title or 'Confirm action', 20, 'Text', 'Bold'); title.ZIndex = 502; title.Size = UDim2.new(1, -40, 0, 32); title.Position = UDim2.fromOffset(20, 20)
    local description = UI.Text(self, dialog, config.Content or '', 14, 'Muted'); description.ZIndex = 502; description.TextWrapped = true; description.Size = UDim2.new(1, -40, 0, 78); description.Position = UDim2.fromOffset(20, 62)
    local cancel = UI.Button(self, dialog, 'Cancel', config.CancelText or 'Cancel'); cancel.ZIndex = 502; cancel.Position = UDim2.new(0, 20, 1, -60); cancel.Size = UDim2.new(.5, -26, 0, 40)
    local accept = UI.Button(self, dialog, 'Confirm', config.ConfirmText or 'Confirm'); accept.ZIndex = 502; accept.Position = UDim2.new(.5, 6, 1, -60); accept.Size = UDim2.new(.5, -26, 0, 40)
    function modal:Resolve(value, silent)
        if self.Done then return end
        self.Done = true
        self.Resolved:Fire(value == true)
        if self.Window.Modal == self then self.Window.Modal = nil end
        scope:Destroy(); self.Window.Input:SetEnabled(self.Window.Visible and not self.Window.Destroyed and not self.Window.Modal)
        if config.Callback and not silent then local ok, err = pcall(config.Callback, value == true); if not ok then self.Window:_Report(err) end end
    end
    scope:Connect(cancel.Activated, function() modal:Resolve(false) end); scope:Connect(accept.Activated, function() modal:Resolve(true) end)
    scope:Give(function() modal.Done = true end)
    self.Modal = modal; self.Input:SetEnabled(false)
    return modal
end
function Window:AddGameBrowser(catalog, config)
    assert(not self._catalog or self._catalog == catalog, 'Use one catalog per window')
    local page = self:Page({Name = (config and config.Name) or 'Games', Description = 'Find your next experience.', Icon = 'Grid'})
    page.Browser = Browser.new(page, catalog, config)
    if not self._catalog then
        self._catalog = catalog
        self.Scope:Give(self.State:Bind('@favorites', catalog:GetFavorites(), function(values)
            if type(values) ~= 'table' then return false, 'Expected favorite IDs' end
            for _, id in ipairs(values) do if type(id) ~= 'string' then return false, 'Expected favorite IDs' end end
            return true, values
        end, function(values)
            self._restoringFavorites = true; catalog:RestoreFavorites(values); self._restoringFavorites = false
        end))
        self.Scope:Connect(catalog.Changed, function(kind)
            if not self._restoringFavorites and (kind == 'favorite' or kind == 'favorites') then self.State:Set('@favorites', catalog:GetFavorites(), true) end
        end)
    end
    self:Relayout(); return page, page.Browser
end
function Window:AddGame(entry)
    assert(not self.Destroyed, 'Window is destroyed')
    if self._catalog then return self._catalog:Register(entry) end
    local catalog = Catalog.new()
    local ok, record = pcall(catalog.Register, catalog, entry)
    if not ok then catalog:Destroy(); error(record, 2) end
    self.Scope:Give(catalog)
    self.GamesPage, self.GameBrowser = self:AddGameBrowser(catalog)
    return record
end
function Window:OpenCurrentGame()
    if not self._catalog then return false, 'No games have been added' end
    local record = self._catalog:Detect(game.PlaceId, game.GameId)
    if not record then return false, 'This experience is not in the catalog' end
    return self:OpenGame(self._catalog, record.Id)
end
function Window:OpenGame(catalog, id)
    if self.Destroyed then return false, 'Window is destroyed' end
    local record = catalog:Get(id)
    if not record then return false, 'Game is not registered' end
    if record.Status ~= 'Ready' then return false, 'This module is ' .. record.Status end
    if not record.Build then return false, 'No module has been added for this game yet' end
    if self._pendingGame and self._pendingGame.Id == id then return false, 'This module is already loading' end
    if self._pendingGame then self._pendingGame.Cancel('Another module was selected') end
    if self.ActiveGameId == id and self.GamePage and not self.GamePage.Destroyed then self:SelectPage(self.GamePage); return true end
    self._gameGeneration = self._gameGeneration + 1
    local generation = self._gameGeneration
    local namespace, before = 'game.' .. id .. '.', {}
    for key, value in pairs(self.State.Values) do if key:sub(1, #namespace) == namespace then before[key] = Store.Copy(value) end end
    local staged = self:Page({Name = record.Name, Description = record.Description, Namespace = namespace, Hidden = true})
    staged.Pending = true
    local attempt = {Id = id, Scope = self.Scope:Child(), Page = staged, Done = false}
    attempt.Completed = attempt.Scope:Give(Signal.new())
    self._pendingGame = attempt
    local function finish(ok, err)
        if attempt.Done then return end
        attempt.Done = true
        ok = ok and not self.Destroyed and generation == self._gameGeneration
        if self._pendingGame == attempt then self._pendingGame = nil end
        if ok then
            staged.Pending = false
            for _, section in ipairs(staged.Sections) do for _, control in ipairs(section.Controls) do
                if control.Binding then control.Binding:SetEnabled(control:IsInteractive()) end
            end end
            local previous = self.GamePage
            self.GamePage, self.ActiveGameId = staged, id
            self:SelectPage(staged)
            if previous then previous:Destroy() end
        else
            staged:Destroy()
            if not self.Destroyed then
                for key in pairs(self.State.Values) do if key:sub(1, #namespace) == namespace then self.State.Values[key] = nil end end
                for key, value in pairs(before) do self.State.Values[key] = value end
            end
        end
        attempt.Ok = ok == true
        attempt.Error = not attempt.Ok and tostring(err or 'Module load was cancelled') or nil
        attempt.Completed:Fire(attempt.Ok, attempt.Error)
        attempt.Scope:Destroy()
    end
    attempt.Cancel = function(reason) finish(false, reason) end
    attempt.Scope:Delay(math.clamp(tonumber(self.Config.ModuleTimeout) or 15, 1, 120), function() finish(false, 'Module loading timed out') end)
    attempt.Scope:Spawn(function()
        local context = setmetatable({Window = self, Page = staged, Scope = staged.Scope, Game = record, State = self.State}, {
            __index = function(_, key)
                local method = staged[key]
                if type(method) == 'function' then return function(_, ...) return method(staged, ...) end end
            end,
        })
        local ok, err = pcall(record.Build, context)
        finish(ok, err)
    end)
    if not attempt.Done then attempt.Completed:Wait() end
    return attempt.Ok, attempt.Error
end
function Window:ExportProfile() return self.State:Export() end
function Window:ImportProfile(json, silent) return self.State:Import(json, silent) end
function Window:SaveProfile(name)
    name = name or self.Config.Profile or 'default'
    if not Storage.ValidName(name) then return false, 'Profile names use letters, numbers, underscores and hyphens' end
    local json, err = self:ExportProfile(); if not json then return false, err end
    return self.Storage:Write(name, json)
end
function Window:LoadProfile(name, silent)
    name = name or self.Config.Profile or 'default'
    if not Storage.ValidName(name) then return false, 'Invalid profile name' end
    local json, err = self.Storage:Read(name); if not json then return false, err end
    return self:ImportProfile(json, silent)
end
function Window:SetAutoSave(enabled, seconds, name)
    if self._saveTask then self.Scope:Cancel(self._saveTask); self._saveTask = nil end
    self._autoSaveDelay = enabled and math.clamp(tonumber(seconds) or 1, .5, 60) or nil
    self._profileName = name or self.Config.Profile or 'default'
end
function Window:GetDiagnostics()
    local bindings, scopes = 0, 0
    for _ in pairs(self.State.Bindings) do bindings = bindings + 1 end
    local function count(scope) if scope.Alive then scopes = scopes + 1; for _, item in pairs(scope._items) do if type(item) == 'table' and getmetatable(item) == Scope then count(item) end end end end
    count(self.Scope)
    return {Pages = #self.Pages, BoundFlags = bindings, LiveScopes = scopes, ActiveGame = self.ActiveGameId, Destroyed = self.Destroyed}
end
function Window:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true; self._gameGeneration = self._gameGeneration + 1
    self.Input:SetEnabled(false)
    if self._pendingGame then self._pendingGame.Cancel('Window was closed') end
    self.Scope:Destroy(); self.Pages = {}; self.Toasts = {}; self.Modal = nil
    if self.OnDestroyed then self.OnDestroyed(self) end
    if self.Config.OnClose then pcall(self.Config.OnClose) end
end
return Window
local Scope = require(script.Parent.Parent.Core.Scope)
local Signal = require(script.Parent.Parent.Core.Signal)
local Store = require(script.Parent.Parent.Core.Store)
local Input = require(script.Parent.Parent.Core.Input)
local Theme = require(script.Parent.Parent.Core.Theme)
local Storage = require(script.Parent.Parent.Core.Storage)
local UI = require(script.Parent.Parent.Core.UI)
local Page = require(script.Parent.Page)
local Browser = require(script.Parent.Parent.Hub.Browser)
local Window = {}
Window.__index = Window
function Window.new(config)
    config = config or {}
    assert(type(config) == 'table', 'Window configuration must be a table')
    for _, key in ipairs({'Width', 'Height'}) do
        local value = config[key]
        assert(value == nil or (type(value) == 'number' and value == value and value >= 280 and value < 10000), key .. ' must be a finite number of at least 280')
    end
    local player = game:GetService('Players').LocalPlayer
    assert(player, 'SweetUI runs on the client; require it from a LocalScript')
    local parent = config.Parent or player:FindFirstChildOfClass('PlayerGui') or player:WaitForChild('PlayerGui', 10)
    assert(parent and typeof(parent) == 'Instance', 'PlayerGui or a valid Parent is required')
    local scope = Scope.new()
    local self = setmetatable({Scope = scope, Config = config, Name = config.Name or config.Title or 'SweetUI', Pages = {}, Visible = true,
        Destroyed = false, Theme = Theme.Resolve(config.Theme), ThemeChanged = scope:Give(Signal.new()), State = scope:Give(Store.new()),
        _themeBindings = setmetatable({}, {__mode = 'k'}), _gameGeneration = 0, Toasts = {}, Storage = Storage.new(config.Storage)}, Window)
    self.Changed = self.State.Changed
    local family = config.FontFamily or 'rbxasset://fonts/families/Roboto.json'
    self.Fonts = {Regular = Font.new(family, Enum.FontWeight.Regular, Enum.FontStyle.Normal), Medium = Font.new(family, Enum.FontWeight.Medium, Enum.FontStyle.Normal), Bold = Font.new(family, Enum.FontWeight.Bold, Enum.FontStyle.Normal)}
    self.Input = Input.new(scope)
    self.Gui = scope:Give(UI.New('ScreenGui', {Name = 'SweetUI_' .. self.Name:gsub('[^%w_]', '_'), ResetOnSpawn = false,
        IgnoreGuiInset = true, DisplayOrder = config.DisplayOrder or 80, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}))
    self.Gui.Parent = parent
    self.Dim = UI.Frame(self, self.Gui, 'Backdrop', 'Shell'); self.Dim.BackgroundTransparency = .75; self.Dim.Visible = config.Dim ~= false
    if config.Blur ~= false then self.Blur = scope:Give(UI.New('BlurEffect', {Name = 'SweetUI_Blur', Size = config.BlurSize or 3, Enabled = true}, game:GetService('Lighting'))) end
    self.Shell = UI.Card(self, self.Gui, 'Window'); self.Shell.BackgroundTransparency = .18; self.Shell.ClipsDescendants = true; self.Shell.Active = true
    UI.Corner(self.Shell, 28); self.Shell.AnchorPoint = Vector2.new(.5, .5)
    self.Scale = UI.New('UIScale', {Scale = 1}, self.Shell)
    self.Sidebar = UI.Card(self, self.Shell, 'Sidebar'); self.Sidebar.BackgroundTransparency = .26
    self.BrandIcon = UI.Button(self, self.Sidebar, 'Brand', 'S', 'Selection', 12); self.BrandIcon.TextSize = 22
    if config.Logo then
        self.BrandIcon.Text = ''
        UI.New('ImageLabel', {Name = 'Logo', Image = tostring(config.Logo), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Fit}, self.BrandIcon)
    end
    self.Brand = UI.Text(self, self.Sidebar, self.Name, 18, 'Text', 'Medium')
    self.Edition = UI.Text(self, self.Sidebar, config.Subtitle or 'By Darling', 11, 'Muted')
    self.NavLabel = UI.Text(self, self.Sidebar, 'WORKSPACE', 10, 'Soft', 'Medium')
    self.NavSearch = UI.Box(self, self.Sidebar, 'PageSearch', 'Find a page...')
    self.Nav = UI.Scroll(self, self.Sidebar, 'Navigation')
    self.Footer = UI.Text(self, self.Sidebar, config.Footer or 'Made for every experience.', 11, 'Soft')
    self.Main = UI.Frame(self, self.Shell, 'Main', 'Shell'); self.Main.BackgroundTransparency = 1
    self.Header = UI.Frame(self, self.Main, 'DragArea', 'Shell'); self.Header.BackgroundTransparency = 1; self.Header.Active = true
    self.Title = UI.Text(self, self.Header, 'Welcome', 30, 'Text', 'Bold')
    self.Subtitle = UI.Text(self, self.Header, 'Welcome, ' .. player.DisplayName, 14, 'Muted')
    self.Profile = UI.Button(self, self.Main, 'Profile', player.DisplayName:sub(1, 1):upper(), 'Raised', 12)
    self.Photo = UI.New('ImageLabel', {Name = 'Avatar', Image = 'rbxthumb://type=AvatarHeadShot&id=' .. player.UserId .. '&w=150&h=150', BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1)}, self.Profile); UI.Corner(self.Photo, 12)
    self.ProfileName = UI.Text(self, self.Main, player.DisplayName, 14, 'Text', 'Medium')
    self.ProfileHandle = UI.Text(self, self.Main, '@' .. player.Name, 12, 'Muted')
    self.Menu = UI.Button(self, self.Main, 'Menu', '', 'Selection'); UI.Place(UI.Icon(self, self.Menu, 'Menu'), 9, 9, 22, 22)
    self.Minimize = UI.Button(self, self.Main, 'Minimize', '-', 'Selection', 8)
    self.Close = UI.Button(self, self.Main, 'Close', '', 'Selection', 8); UI.Place(UI.Icon(self, self.Close, 'Close'), 7, 7, 22, 22)
    self.Content = UI.Scroll(self, self.Main, 'Content')
    self.Restore = UI.Button(self, self.Gui, 'RestoreSweetUI', 'S', 'Selection', 12); self.Restore.Visible = false; self.Restore.TextSize = 22
    UI.Stroke(self, self.Restore, .7)
    self.ToggleKey = config.ToggleKey or Enum.KeyCode.RightControl
    scope:Connect(self.Menu.Activated, function() self.DrawerOpen = not self.DrawerOpen; self:Layout() end)
    scope:Connect(self.Minimize.Activated, function() self:Hide() end)
    scope:Connect(self.Restore.Activated, function() self:Show() end)
    scope:Connect(self.Close.Activated, function() self:Destroy() end)
    scope:Connect(self.NavSearch:GetPropertyChangedSignal('Text'), function() self:_LayoutNav() end)
    local service = game:GetService('UserInputService')
    scope:Connect(service.InputBegan, function(input, processed)
        if processed or service:GetFocusedTextBox() then return end
        if self.Modal then
            if input.KeyCode == Enum.KeyCode.Escape then self.Modal:Resolve(false)
            elseif input.KeyCode == Enum.KeyCode.Return then self.Modal:Resolve(true) end
        elseif input.KeyCode == self.ToggleKey then self:Toggle() end
    end)
    scope:Connect(self.Header.InputBegan, function(input)
        if self.Compact or config.Draggable == false then return end
        local origin, start = self.Offset or Vector2.zero, input.Position
        self.Input:BeginDrag(input, function(position)
            self.Offset = origin + Vector2.new(position.X - start.X, position.Y - start.Y); self:Layout()
        end, nil, self)
    end)
    local cameraConnection
    local function bindCamera()
        if cameraConnection then cameraConnection:Disconnect() end
        local camera = workspace.CurrentCamera
        if camera then cameraConnection = camera:GetPropertyChangedSignal('ViewportSize'):Connect(function() self:Layout() end) end
        self:Layout()
    end
    scope:Connect(workspace:GetPropertyChangedSignal('CurrentCamera'), bindCamera)
    scope:Give(function() if cameraConnection then cameraConnection:Disconnect() end end)
    scope:Connect(self.Gui.Destroying, function() self:Destroy() end)
    scope:Give(function() self.Destroyed = true; self._gameGeneration = self._gameGeneration + 1 end)
    scope:Connect(self.State.Changed, function()
        if self._autoSaveDelay then
            if self._saveTask then scope:Cancel(self._saveTask) end
            self._saveTask = scope:Delay(self._autoSaveDelay, function()
                self._saveTask = nil
                local ok, err = self:SaveProfile(self._profileName)
                if not ok then self:_Report(err) end
            end)
        end
    end)
    bindCamera()
    return self
end
function Window:_Report(message)
    warn('[SweetUI] ' .. tostring(message))
    if self.Config.OnError then pcall(self.Config.OnError, tostring(message)) end
end
function Window:Relayout()
    if self.Destroyed or self._layoutTask then return end
    self._layoutTask = self.Scope:Delay(0, function() self._layoutTask = nil; self:Layout() end)
end
function Window:_LayoutNav()
    local query = self.NavSearch.Text:lower()
    local y = 0
    for _, page in ipairs(self.Pages) do
        if page.Nav then
            local visible = not page.Destroyed and page.Name:lower():find(query, 1, true) ~= nil
            page.Nav.Button.Visible = visible
            if visible then UI.Place(page.Nav.Button, 0, y, 196, 50); y = y + 58 end
        end
    end
    self.Nav.CanvasSize = UDim2.fromOffset(0, y)
end
function Window:Page(config)
    assert(not self.Destroyed, 'Window is destroyed')
    if type(config) == 'string' then config = {Name = config} end
    config = config or {}
    local page = Page.new(self, config)
    self.Pages[#self.Pages + 1] = page
    if not config.Hidden then
        local scope = page.Scope:Child()
        local button = scope:Give(UI.Button(self, self.Nav, 'Page_' .. page.Name, '', 'Sidebar', 14)); button.BackgroundTransparency = 1
        local fill = UI.Frame(self, button, 'Selected', 'Selection', 14)
        local marker = UI.Frame(self, fill, 'Marker', 'Accent', 2); UI.Place(marker, 0, 15, 2, 20)
        local glyph = UI.Icon(self, button, config.Icon or 'Grid'); UI.Place(glyph, 15, 14, 22, 22)
        local title = UI.Text(self, button, page.Name, 16, 'Muted', 'Medium'); UI.Place(title, 48, 0, 144, 50)
        page.Nav = {Scope = scope, Button = button, Fill = fill, Title = title}
        scope:Connect(button.Activated, function() self:SelectPage(page) end)
    end
    if not self.ActivePage and not config.Hidden then self:SelectPage(page) end
    self:Relayout()
    return page
end
Window.CreateTab = Window.Page
function Window:SelectPage(page)
    if self.Destroyed or page.Destroyed or page.Window ~= self then return false end
    for _, item in ipairs(self.Pages) do
        item.Root.Visible = item == page
        if item.Nav then item.Nav.Fill.Visible = item == page; item.Nav.Title.TextColor3 = item == page and self.Theme.Text or self.Theme.Muted end
        if item ~= page then for _, section in ipairs(item.Sections) do for _, control in ipairs(section.Controls) do if control.Expanded then control.Expanded = false end end end end
    end
    self.ActivePage = page; self.Title.Text = page.Name; self.Subtitle.Text = page.Description
    self.Content.CanvasPosition = Vector2.zero; self.DrawerOpen = false; self:Layout()
    return true
end
function Window:Layout()
    if self.Destroyed then return end
    local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
    self.Compact = viewport.X < 760
    local width = math.max(280, math.min(self.Config.Width or 1140, viewport.X - 24))
    local height = math.max(280, math.min(self.Config.Height or 768, viewport.Y - 24))
    local fit = math.min(1, (viewport.X - 12) / width, (viewport.Y - 12) / height)
    self.Scale.Scale = fit
    local offset = self.Compact and Vector2.zero or (self.Offset or Vector2.zero)
    offset = Vector2.new(math.clamp(offset.X, -viewport.X / 2 + 100, viewport.X / 2 - 100), math.clamp(offset.Y, -viewport.Y / 2 + height * fit / 2 + 8, math.max(0, viewport.Y / 2 - 64)))
    self.Offset = offset
    UI.Place(self.Shell, viewport.X / 2 + offset.X, viewport.Y / 2 + offset.Y, width, height)
    local sidebarWidth, padding = 220, 18
    UI.Place(self.Sidebar, padding, padding, sidebarWidth, height - padding * 2)
    self.Sidebar.Visible = not self.Compact or self.DrawerOpen
    self.Sidebar.ZIndex = self.Compact and 20 or 1
    if self.Compact then
        for _, child in ipairs(self.Sidebar:GetDescendants()) do if child:IsA('GuiObject') then child.ZIndex = 21 end end
    end
    UI.Place(self.BrandIcon, 16, 24, 40, 40); UI.Place(self.Brand, 69, 20, 140, 28); UI.Place(self.Edition, 69, 48, 140, 20)
    UI.Place(self.NavLabel, 26, 94, 170, 20); UI.Place(self.NavSearch, 12, 126, 196, 36)
    UI.Place(self.Nav, 12, 178, 196, math.max(40, height - 270)); UI.Place(self.Footer, 20, height - 82, 180, 24)
    self:_LayoutNav()
    local mainX = self.Compact and padding or padding + sidebarWidth + 22
    local mainWidth = width - mainX - padding
    UI.Place(self.Main, mainX, padding, mainWidth, height - padding * 2)
    self.Menu.Visible = self.Compact
    local titleX = self.Compact and 52 or 0
    UI.Place(self.Menu, 0, 8, 40, 40)
    UI.Place(self.Header, titleX, 0, mainWidth - titleX - 96, 88)
    UI.Place(self.Title, 0, 6, mainWidth - titleX - 100, 40); self.Title.TextSize = self.Compact and 24 or 30
    UI.Place(self.Subtitle, 0, 48, mainWidth - titleX - 100, 24)
    UI.Place(self.Minimize, mainWidth - 86, 8, 36, 36); UI.Place(self.Close, mainWidth - 40, 8, 36, 36)
    local showProfile = mainWidth >= 760
    self.Profile.Visible, self.ProfileName.Visible, self.ProfileHandle.Visible = showProfile, showProfile, showProfile
    if showProfile then
        UI.Place(self.Profile, mainWidth - 286, 8, 42, 42); UI.Place(self.ProfileName, mainWidth - 232, 7, 136, 24); UI.Place(self.ProfileHandle, mainWidth - 232, 32, 136, 22)
        self.Title.Size = UDim2.fromOffset(mainWidth - 310, 40); self.Subtitle.Size = UDim2.fromOffset(mainWidth - 310, 24)
    end
    local contentHeight = math.max(100, height - 136)
    UI.Place(self.Content, 0, 100, mainWidth, contentHeight)
    if self.ActivePage then
        local canvas = self.ActivePage:Layout(mainWidth - 6, contentHeight)
        self.Content.CanvasSize = UDim2.fromOffset(0, canvas)
        self.Content.ScrollingEnabled = self.ActivePage.Browser == nil
    end
    UI.Place(self.Restore, 16, viewport.Y - 66, 48, 48)
    for index, toast in ipairs(self.Toasts) do UI.Place(toast.Root, viewport.X - math.min(350, viewport.X - 24) - 12, viewport.Y - 20 - index * 90, math.min(350, viewport.X - 24), 78) end
end
function Window:SetTheme(colors)
    self.Theme = Theme.Resolve(colors)
    for instance, properties in pairs(self._themeBindings) do if instance.Parent then for property, token in pairs(properties) do instance[property] = self.Theme[token] end end end
    self.ThemeChanged:Fire(self.Theme)
    if self.ActivePage then self:SelectPage(self.ActivePage) end
end
function Window:SetAccent(color) local colors = table.clone(self.Theme); colors.Accent = color; self:SetTheme(colors) end
function Window:Show()
    if self.Destroyed then return end
    self.Visible = true; self.Shell.Visible = true; self.Restore.Visible = false; self.Dim.Visible = self.Config.Dim ~= false
    if self.Blur then self.Blur.Enabled = true end
    self.Input:SetEnabled(not self.Modal); self:Layout()
end
function Window:Hide()
    if self.Destroyed then return end
    if self.Modal then self.Modal:Resolve(false, true) end
    self.Visible = false; self.Shell.Visible = false; self.Restore.Visible = true; self.Dim.Visible = false
    if self.Blur then self.Blur.Enabled = false end
    self.Input:SetEnabled(false)
end
function Window:Toggle() if self.Visible then self:Hide() else self:Show() end end
function Window:SetTitle(title) self.Name = tostring(title); self.Brand.Text = self.Name end
function Window:SetSubtitle(subtitle) self.Edition.Text = tostring(subtitle) end
function Window:SetDraggable(enabled) self.Config.Draggable = enabled == true end
function Window:SetToggleKey(key) assert(typeof(key) == 'EnumItem' and tostring(key.EnumType) == 'Enum.KeyCode', 'Expected KeyCode'); self.ToggleKey = key end
function Window:Notify(config)
    if self.Destroyed then return nil end
    config = type(config) == 'string' and {Title = config} or config or {}
    while #self.Toasts >= 4 do self.Toasts[1]:Close() end
    local scope = self.Scope:Child()
    local toast = {Scope = scope, Window = self}
    toast.Root = scope:Give(UI.Card(self, self.Gui, 'Notification')); toast.Root.ZIndex = 100
    local title = UI.Text(self, toast.Root, config.Title or 'Notice', 14, 'Text', 'Medium'); title.ZIndex = 101; UI.Place(title, 16, 12, 280, 22); title.Size = UDim2.new(1, -64, 0, 22)
    local content = UI.Text(self, toast.Root, config.Content or '', 12, 'Muted'); content.ZIndex = 101; content.TextWrapped = true; UI.Place(content, 16, 36, 280, 32); content.Size = UDim2.new(1, -32, 0, 32)
    local close = UI.Button(self, toast.Root, 'Close', 'x'); close.ZIndex = 102; close.AnchorPoint = Vector2.new(1, 0); close.Position = UDim2.new(1, -8, 0, 8); close.Size = UDim2.fromOffset(24, 24)
    function toast:Close()
        if self.Closed then return end
        self.Closed = true; scope:Destroy(); local index = table.find(self.Window.Toasts, self); if index then table.remove(self.Window.Toasts, index) end; self.Window:Relayout()
    end
    scope:Connect(close.Activated, function() toast:Close() end)
    scope:Connect(toast.Root.Destroying, function() toast:Close() end)
    scope:Give(function() toast.Closed = true end)
    self.Toasts[#self.Toasts + 1] = toast
    if config.Duration ~= 0 then scope:Delay(config.Duration or 4, function() toast:Close() end) end
    self:Layout(); return toast
end
function Window:Confirm(config)
    if self.Destroyed then return nil end
    config = config or {}
    if self.Modal then self.Modal:Resolve(false) end
    local scope = self.Scope:Child()
    local modal = {Scope = scope, Window = self, Resolved = scope:Give(Signal.new())}
    local backdrop = scope:Give(UI.Frame(self, self.Gui, 'ModalBackdrop', 'Shell')); backdrop.BackgroundTransparency = .35; backdrop.ZIndex = 500
    local dialog = UI.Card(self, backdrop, 'Dialog'); dialog.ZIndex = 501; dialog.AnchorPoint = Vector2.new(.5, .5); dialog.Position = UDim2.fromScale(.5, .5); dialog.Size = UDim2.new(1, -32, 0, 220)
    UI.New('UISizeConstraint', {MaxSize = Vector2.new(420, 220)}, dialog)
    local title = UI.Text(self, dialog, config.Title or 'Confirm action', 20, 'Text', 'Bold'); title.ZIndex = 502; title.Size = UDim2.new(1, -40, 0, 32); title.Position = UDim2.fromOffset(20, 20)
    local description = UI.Text(self, dialog, config.Content or '', 14, 'Muted'); description.ZIndex = 502; description.TextWrapped = true; description.Size = UDim2.new(1, -40, 0, 78); description.Position = UDim2.fromOffset(20, 62)
    local cancel = UI.Button(self, dialog, 'Cancel', config.CancelText or 'Cancel'); cancel.ZIndex = 502; cancel.Position = UDim2.new(0, 20, 1, -60); cancel.Size = UDim2.new(.5, -26, 0, 40)
    local accept = UI.Button(self, dialog, 'Confirm', config.ConfirmText or 'Confirm'); accept.ZIndex = 502; accept.Position = UDim2.new(.5, 6, 1, -60); accept.Size = UDim2.new(.5, -26, 0, 40)
    function modal:Resolve(value, silent)
        if self.Done then return end
        self.Done = true
        self.Resolved:Fire(value == true)
        if self.Window.Modal == self then self.Window.Modal = nil end
        scope:Destroy(); self.Window.Input:SetEnabled(self.Window.Visible and not self.Window.Destroyed)
        if config.Callback and not silent then local ok, err = pcall(config.Callback, value == true); if not ok then self.Window:_Report(err) end end
    end
    scope:Connect(cancel.Activated, function() modal:Resolve(false) end); scope:Connect(accept.Activated, function() modal:Resolve(true) end)
    scope:Give(function() modal.Done = true end)
    self.Modal = modal; self.Input:SetEnabled(false)
    return modal
end
function Window:AddGameBrowser(catalog, config)
    assert(not self._catalog or self._catalog == catalog, 'Use one catalog per window')
    local page = self:Page({Name = (config and config.Name) or 'Games', Description = 'Find your next experience.', Icon = 'Grid'})
    page.Browser = Browser.new(page, catalog, config)
    if not self._catalog then
        self._catalog = catalog
        self.Scope:Give(self.State:Bind('@favorites', {}, function(values)
            if type(values) ~= 'table' then return false, 'Expected favorite IDs' end
            for _, id in ipairs(values) do if type(id) ~= 'string' then return false, 'Expected favorite IDs' end end
            return true, values
        end, function(values)
            self._restoringFavorites = true; catalog:RestoreFavorites(values); self._restoringFavorites = false
        end))
        self.Scope:Connect(catalog.Changed, function(kind)
            if not self._restoringFavorites and (kind == 'favorite' or kind == 'favorites') then self.State:Set('@favorites', catalog:GetFavorites(), true) end
        end)
    end
    self:Relayout(); return page, page.Browser
end
function Window:OpenGame(catalog, id)
    if self.Destroyed then return false, 'Window is destroyed' end
    local record = catalog:Get(id)
    if not record then return false, 'Game is not registered' end
    if record.Status ~= 'Ready' then return false, 'This module is ' .. record.Status end
    if not record.Build then return false, 'No module has been added for this game yet' end
    if self._pendingGame and self._pendingGame.Id == id then return false, 'This module is already loading' end
    if self._pendingGame then self._pendingGame.Cancel('Another module was selected') end
    if self.ActiveGameId == id and self.GamePage and not self.GamePage.Destroyed then self:SelectPage(self.GamePage); return true end
    self._gameGeneration = self._gameGeneration + 1
    local generation = self._gameGeneration
    local namespace, before = 'game.' .. id .. '.', {}
    for key, value in pairs(self.State.Values) do if key:sub(1, #namespace) == namespace then before[key] = Store.Copy(value) end end
    local staged = self:Page({Name = record.Name, Description = record.Description, Namespace = namespace, Hidden = true})
    staged.Pending = true
    local attempt = {Id = id, Scope = self.Scope:Child(), Page = staged, Done = false}
    attempt.Completed = attempt.Scope:Give(Signal.new())
    self._pendingGame = attempt
    local function finish(ok, err)
        if attempt.Done then return end
        attempt.Done = true
        ok = ok and not self.Destroyed and generation == self._gameGeneration
        if self._pendingGame == attempt then self._pendingGame = nil end
        if ok then
            staged.Pending = false
            for _, section in ipairs(staged.Sections) do for _, control in ipairs(section.Controls) do
                if control.Binding then control.Binding:SetEnabled(control.Visible and not control.Disabled) end
            end end
            local previous = self.GamePage
            self.GamePage, self.ActiveGameId = staged, id
            self:SelectPage(staged)
            if previous then previous:Destroy() end
        else
            staged:Destroy()
            if not self.Destroyed then
                for key in pairs(self.State.Values) do if key:sub(1, #namespace) == namespace then self.State.Values[key] = nil end end
                for key, value in pairs(before) do self.State.Values[key] = value end
            end
        end
        attempt.Ok, attempt.Error = ok == true, ok and nil or tostring(err or 'Module load was cancelled')
        attempt.Completed:Fire(attempt.Ok, attempt.Error)
        attempt.Scope:Destroy()
    end
    attempt.Cancel = function(reason) finish(false, reason) end
    attempt.Scope:Delay(math.clamp(tonumber(self.Config.ModuleTimeout) or 15, 1, 120), function() finish(false, 'Module loading timed out') end)
    attempt.Scope:Spawn(function()
        local ok, err = pcall(record.Build, {Window = self, Page = staged, Scope = staged.Scope, Game = record, State = self.State})
        finish(ok, err)
    end)
    if not attempt.Done then attempt.Completed:Wait() end
    return attempt.Ok, attempt.Error
end
function Window:ExportProfile() return self.State:Export() end
function Window:ImportProfile(json, silent) return self.State:Import(json, silent) end
function Window:SaveProfile(name)
    name = name or self.Config.Profile or 'default'
    if not Storage.ValidName(name) then return false, 'Profile names use letters, numbers, underscores and hyphens' end
    local json, err = self:ExportProfile(); if not json then return false, err end
    return self.Storage:Write(name, json)
end
function Window:LoadProfile(name, silent)
    name = name or self.Config.Profile or 'default'
    if not Storage.ValidName(name) then return false, 'Invalid profile name' end
    local json, err = self.Storage:Read(name); if not json then return false, err end
    return self:ImportProfile(json, silent)
end
function Window:SetAutoSave(enabled, seconds, name)
    if self._saveTask then self.Scope:Cancel(self._saveTask); self._saveTask = nil end
    self._autoSaveDelay = enabled and math.clamp(tonumber(seconds) or 1, .5, 60) or nil
    self._profileName = name or self.Config.Profile or 'default'
end
function Window:GetDiagnostics()
    local bindings, scopes = 0, 0
    for _ in pairs(self.State.Bindings) do bindings = bindings + 1 end
    local function count(scope) if scope.Alive then scopes = scopes + 1; for _, item in pairs(scope._items) do if type(item) == 'table' and getmetatable(item) == Scope then count(item) end end end end
    count(self.Scope)
    return {Pages = #self.Pages, BoundFlags = bindings, LiveScopes = scopes, ActiveGame = self.ActiveGameId, Destroyed = self.Destroyed}
end
function Window:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true; self._gameGeneration = self._gameGeneration + 1
    self.Input:SetEnabled(false)
    if self._pendingGame then self._pendingGame.Cancel('Window was closed') end
    self.Scope:Destroy(); self.Pages = {}; self.Toasts = {}; self.Modal = nil
    if self.OnDestroyed then self.OnDestroyed(self) end
    if self.Config.OnClose then pcall(self.Config.OnClose) end
end
return Window
