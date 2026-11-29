local UI = require(script.Parent.Parent.Core.UI)
local Config = require(script.Parent.Parent.Core.Config)
local Controls = require(script.Parent.Controls)
local Stats = require(script.Parent.Stats)
local Page = {}
Page.__index = Page
function Page.new(window, config)
    config = Config.Named(config, 'Page')
    local scope = window.Scope:Child()
    local self = setmetatable({Window = window, Scope = scope, Name = config.Name or 'Page', Description = config.Description or '',
        Namespace = config.Namespace or '', Sections = {}, Visible = true, Destroyed = false}, Page)
    self.Root = scope:Give(UI.Frame(window, window.Content, 'Page_' .. self.Name, 'Shell'))
    self.Root.BackgroundTransparency = 1; self.Root.Visible = false
    scope:Connect(self.Root.Destroying, function() self:Destroy() end)
    scope:Give(function() self.Destroyed = true end)
    return self
end
function Page:Section(config)
    assert(not self.Destroyed, 'Page is destroyed')
    config = Config.Named(config, 'Section')
    local scope = self.Scope:Child()
    local section = {Page = self, Window = self.Window, Scope = scope, Controls = {}, Name = config.Name or 'Section', Wide = config.Wide == true, Visible = true}
    section.Root = scope:Give(UI.Frame(self.Window, self.Root, 'Section_' .. section.Name, 'Shell'))
    section.Root.BackgroundTransparency = 1
    section.Header = UI.Text(self.Window, section.Root, section.Name, 18, 'Text', 'Medium')
    function section:SetVisible(value)
        if self.Destroyed then return end
        self.Visible = value == true; self.Root.Visible = self.Visible
        for _, control in ipairs(self.Controls) do
            if not self.Visible then control:CancelInteraction() end
            if control.Binding then control.Binding:SetEnabled(control:IsInteractive()) end
        end
        self.Window:Relayout()
    end
    function section:Destroy()
        if self.Destroyed then return end
        self.Destroyed = true; scope:Destroy()
        local index = table.find(self.Page.Sections, self)
        if index then table.remove(self.Page.Sections, index) end
        self.Window:Relayout()
    end
    function section:Layout(width)
        UI.Place(self.Header, 2, 0, width - 4, 30)
        local y = 42
        for _, control in ipairs(self.Controls) do if control.Visible and not control.Destroyed then y = y + control:Layout(width, y) + 12 end end
        return y
    end
    for _, name in ipairs(Controls.Kinds) do
        section[name] = function(owner, options, ...) return Controls.Create(owner, name, Config.Control(name, options, ...)) end
        section['Create' .. name] = section[name]
        section['Add' .. name] = section[name]
    end
    scope:Connect(section.Root.Destroying, function() section:Destroy() end)
    scope:Give(function() section.Destroyed = true; section.Controls = {} end)
    self.Sections[#self.Sections + 1] = section
    self.Window:Relayout()
    return section
end
Page.CreateSection, Page.CreateCard = Page.Section, Page.Section
function Page:_DefaultControls()
    assert(not self.Destroyed, 'Page is destroyed')
    if not self._defaultSection or self._defaultSection.Destroyed then
        self._defaultSection = self:Section({Name = 'Controls'})
    end
    return self._defaultSection
end
for _, kind in ipairs(Controls.Kinds) do
    Page[kind] = function(self, ...) local section = self:_DefaultControls(); return section[kind](section, ...) end
    Page['Create' .. kind] = Page[kind]
    Page['Add' .. kind] = Page[kind]
end
function Page:Build(definition)
    local function add(owner, entries)
        for index, entry in ipairs(entries or {}) do
            assert(type(entry) == 'table', 'Control ' .. index .. ' must be a table')
            local kind = Config.Kind(entry.Type or entry.Kind)
            assert(kind, 'Unknown control type at control ' .. index .. ': ' .. tostring(entry.Type or entry.Kind))
            owner[kind](owner, entry)
        end
    end
    add(self, definition.Controls)
    for _, config in ipairs(definition.Sections or {}) do
        local section = self:Section(config)
        add(section, config.Controls)
    end
    return self
end
function Page:Stats(entries) return Stats.Create(self, entries) end
function Page:Select() return self.Window:SelectPage(self) end
Page.Activate = Page.Select
function Page:SetTitle(title)
    if self.Destroyed then return end
    self.Name = tostring(title)
    if self.Nav then self.Nav.Title.Text = self.Name end
    if self.Window.ActivePage == self then self.Window.Title.Text = self.Name end
end
function Page:Layout(width, height)
    self.Width, self.Height = width, height
    if self.Browser then self.Browser:Layout(width, height); self.Root.Size = UDim2.fromOffset(width, height); return height end
    local columns = width >= 700 and 2 or 1
    local columnWidth = (width - (columns - 1) * 16) / columns
    local y, col, rowHeight = 2, 0, 0
    for _, section in ipairs(self.Sections) do
        if section.Visible and not section.Destroyed then
            if section.Wide and col > 0 then y, col, rowHeight = y + rowHeight + 16, 0, 0 end
            local sectionWidth = section.Wide and width or columnWidth
            local sectionHeight = section:Layout(sectionWidth)
            UI.Place(section.Root, col * (columnWidth + 16), y, sectionWidth, sectionHeight)
            if section.Wide or columns == 1 then y = y + sectionHeight + 16
            elseif col == 0 then col, rowHeight = 1, sectionHeight
            else y, col, rowHeight = y + math.max(rowHeight, sectionHeight) + 16, 0, 0 end
        end
    end
    if col > 0 then y = y + rowHeight + 16 end
    self.Root.Size = UDim2.fromOffset(width, y)
    return y
end
function Page:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    self.Scope:Destroy()
    local window = self.Window
    local index = table.find(window.Pages, self)
    if index then table.remove(window.Pages, index) end
    if self.Nav then self.Nav.Scope:Destroy() end
    if window.ActivePage == self then
        window.ActivePage = nil
        if not window.Destroyed then
            for _, page in ipairs(window.Pages) do
                if not page.Destroyed and not page.Pending and (page.Nav or page == window.GamePage) then window:SelectPage(page); break end
            end
        end
    end
    window:Relayout()
end
return Page
local UI = require(script.Parent.Parent.Core.UI)
local Controls = require(script.Parent.Controls)
local Stats = require(script.Parent.Stats)
local Page = {}
Page.__index = Page
function Page.new(window, config)
    config = config or {}
    local scope = window.Scope:Child()
    local self = setmetatable({Window = window, Scope = scope, Name = config.Name or 'Page', Description = config.Description or '',
        Namespace = config.Namespace or '', Sections = {}, Visible = true, Destroyed = false}, Page)
    self.Root = scope:Give(UI.Frame(window, window.Content, 'Page_' .. self.Name, 'Shell'))
    self.Root.BackgroundTransparency = 1; self.Root.Visible = false
    scope:Connect(self.Root.Destroying, function() self:Destroy() end)
    scope:Give(function() self.Destroyed = true end)
    return self
end
function Page:Section(config)
    assert(not self.Destroyed, 'Page is destroyed')
    if type(config) == 'string' then config = {Name = config} end
    config = config or {}
    local scope = self.Scope:Child()
    local section = {Page = self, Window = self.Window, Scope = scope, Controls = {}, Name = config.Name or 'Section', Wide = config.Wide == true, Visible = true}
    section.Root = scope:Give(UI.Frame(self.Window, self.Root, 'Section_' .. section.Name, 'Shell'))
    section.Root.BackgroundTransparency = 1
    section.Header = UI.Text(self.Window, section.Root, section.Name, 18, 'Text', 'Medium')
    function section:SetVisible(value) self.Visible = value == true; self.Root.Visible = self.Visible; self.Window:Relayout() end
    function section:Destroy()
        if self.Destroyed then return end
        self.Destroyed = true; scope:Destroy()
        local index = table.find(self.Page.Sections, self)
        if index then table.remove(self.Page.Sections, index) end
        self.Window:Relayout()
    end
    function section:Layout(width)
        UI.Place(self.Header, 2, 0, width - 4, 30)
        local y = 42
        for _, control in ipairs(self.Controls) do if control.Visible and not control.Destroyed then y = y + control:Layout(width, y) + 12 end end
        return y
    end
    for _, name in ipairs(Controls.Kinds) do
        section[name] = function(owner, options) return Controls.Create(owner, name, type(options) == 'string' and {Name = options} or options) end
        section['Create' .. name] = section[name]
        section['Add' .. name] = section[name]
    end
    scope:Connect(section.Root.Destroying, function() section:Destroy() end)
    scope:Give(function() section.Destroyed = true; section.Controls = {} end)
    self.Sections[#self.Sections + 1] = section
    self.Window:Relayout()
    return section
end
Page.CreateSection, Page.CreateCard = Page.Section, Page.Section
function Page:Stats(entries) return Stats.Create(self, entries) end
function Page:Select() return self.Window:SelectPage(self) end
Page.Activate = Page.Select
function Page:SetTitle(title)
    if self.Destroyed then return end
    self.Name = tostring(title)
    if self.Nav then self.Nav.Title.Text = self.Name end
    if self.Window.ActivePage == self then self.Window.Title.Text = self.Name end
end
function Page:Layout(width, height)
    self.Width, self.Height = width, height
    if self.Browser then self.Browser:Layout(width, height); self.Root.Size = UDim2.fromOffset(width, height); return height end
    local columns = width >= 700 and 2 or 1
    local columnWidth = (width - (columns - 1) * 16) / columns
    local y, col, rowHeight = 2, 0, 0
    for _, section in ipairs(self.Sections) do
        if section.Visible and not section.Destroyed then
            if section.Wide and col > 0 then y, col, rowHeight = y + rowHeight + 16, 0, 0 end
            local sectionWidth = section.Wide and width or columnWidth
            local sectionHeight = section:Layout(sectionWidth)
            UI.Place(section.Root, col * (columnWidth + 16), y, sectionWidth, sectionHeight)
            if section.Wide or columns == 1 then y = y + sectionHeight + 16
            elseif col == 0 then col, rowHeight = 1, sectionHeight
            else y, col, rowHeight = y + math.max(rowHeight, sectionHeight) + 16, 0, 0 end
        end
    end
    if col > 0 then y = y + rowHeight + 16 end
    self.Root.Size = UDim2.fromOffset(width, y)
    return y
end
function Page:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    self.Scope:Destroy()
    local window = self.Window
    local index = table.find(window.Pages, self)
    if index then table.remove(window.Pages, index) end
    if self.Nav then self.Nav.Scope:Destroy() end
    if window.ActivePage == self then
        window.ActivePage = nil
        if not window.Destroyed and window.Pages[1] then window:SelectPage(window.Pages[1]) end
    end
    window:Relayout()
end
return Page
