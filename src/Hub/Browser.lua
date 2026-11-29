local UI = require(script.Parent.Parent.Core.UI)
local Virtual = require(script.Parent.Parent.Core.Virtual)
local Browser = {}
Browser.__index = Browser
function Browser.new(page, catalog, config)
    config = config or {}
    local window, scope = page.Window, page.Scope:Child()
    local self = setmetatable({Page = page, Window = window, Scope = scope, Catalog = catalog, Rows = {}, Results = {}, Filter = 'All', Width = 700, Height = 500}, Browser)
    self.Root = scope:Give(UI.Frame(window, page.Root, 'GameBrowser', 'Shell')); self.Root.BackgroundTransparency = 1
    self.Search = UI.Box(window, self.Root, 'GameSearch', 'Search games, categories, or tags...')
    self.Count = UI.Text(window, self.Root, '', 13, 'Muted')
    self.Filters = {}
    for index, name in ipairs({'All games', 'Favorites', 'This game'}) do
        local button = UI.Button(window, self.Root, 'Filter_' .. index, name)
        self.Filters[index] = button
        scope:Connect(button.Activated, function() self.Filter = ({'All', 'Favorites', 'Current'})[index]; self:Refresh(true) end)
    end
    self.List = UI.Scroll(window, self.Root, 'GameList')
    self.Empty = UI.Text(window, self.List, 'No games match your search.', 16, 'Muted')
    self.Empty.TextXAlignment = Enum.TextXAlignment.Center
    self.Current = catalog:Detect(game.PlaceId, game.GameId)
    local queryTask
    scope:Connect(self.Search:GetPropertyChangedSignal('Text'), function()
        if queryTask then scope:Cancel(queryTask) end
        queryTask = scope:Delay(.12, function() queryTask = nil; self:Refresh(true) end)
    end)
    scope:Connect(self.List:GetPropertyChangedSignal('CanvasPosition'), function() self:RenderRows() end)
    scope:Connect(catalog.Changed, function() self:Refresh(false) end)
    self.OnSelect = config.OnSelect or function(record)
        local ok, err = window:OpenGame(catalog, record.Id)
        if not ok then window:Notify({Title = 'Could not open game', Content = err}) end
    end
    self:Refresh(true)
    return self
end
function Browser:Refresh(reset)
    if not self.Scope.Alive then return end
    self.Current = self.Catalog:Detect(game.PlaceId, game.GameId)
    local options = {Favorites = self.Filter == 'Favorites'}
    if self.Filter == 'Current' then
        if not self.Current then self.Results = {} else options.Current = self.Current; self.Results = self.Catalog:Search(self.Search.Text, options) end
    else self.Results = self.Catalog:Search(self.Search.Text, options) end
    self.Count.Text = string.format('%d of %d games', #self.Results, #self.Catalog.Records)
    self.Empty.Visible = #self.Results == 0
    self.List.CanvasSize = UDim2.fromOffset(0, #self.Results * 88)
    if reset then self.List.CanvasPosition = Vector2.zero end
    for index, button in ipairs(self.Filters) do button.BackgroundColor3 = self.Filter == ({'All', 'Favorites', 'Current'})[index] and self.Window.Theme.Selection or self.Window.Theme.Raised end
    self:RenderRows()
end
function Browser:RenderRows()
    if not self.Scope.Alive then return end
    local first, last, capacity = Virtual.Range(#self.Results, self.List.CanvasPosition.Y, math.max(1, self.Height - 132), 88, 2)
    for slot = 1, math.max(#self.Rows, capacity) do
        local row = self.Rows[slot]
        if not row and slot <= capacity then
            row = {Root = UI.Card(self.Window, self.List, 'GameRow_' .. slot)}
            row.Hit = UI.Button(self.Window, row.Root, 'Open', '', 'Card'); row.Hit.BackgroundTransparency = 1
            row.Icon = UI.Frame(self.Window, row.Root, 'GameIcon', 'Selection', 12); row.Icon.Active = false
            row.IconGlyph = UI.Text(self.Window, row.Icon, '', 16, 'Text', 'Medium'); row.IconGlyph.TextXAlignment = Enum.TextXAlignment.Center
            row.Name = UI.Text(self.Window, row.Root, '', 16, 'Text', 'Medium')
            row.Meta = UI.Text(self.Window, row.Root, '', 12, 'Muted')
            row.Save = UI.Button(self.Window, row.Root, 'Favorite', 'Save')
            self.Scope:Connect(row.Hit.Activated, function() if row.Record then self.OnSelect(row.Record) end end)
            self.Scope:Connect(row.Save.Activated, function() if row.Record then self.Catalog:SetFavorite(row.Record.Id, not self.Catalog.Favorites[row.Record.Id]) end end)
            self.Rows[slot] = row
        end
        if row then
            local index = first + slot - 1
            row.Record = slot <= capacity and self.Results[index] or nil
            row.Root.Visible = row.Record ~= nil and index <= last
            if row.Record then
                local record = row.Record
                row.Name.Text = record.Name
                row.Meta.Text = record.Category .. '  /  ' .. (record.Status == 'ComingSoon' and 'Coming soon' or record.Status)
                row.IconGlyph.Text = record.Name:sub(1, 1):upper()
                row.Save.Text = self.Catalog.Favorites[record.Id] and 'Saved' or 'Save'
                UI.Place(row.Root, 0, (index - 1) * 88, self.Width - 6, 78)
                UI.Place(row.Hit, 0, 0, self.Width - 108, 78)
                UI.Place(row.Icon, 14, 15, 46, 46)
                UI.Place(row.Name, 76, 15, math.max(40, self.Width - 190), 24)
                UI.Place(row.Meta, 76, 41, math.max(40, self.Width - 190), 20)
                UI.Place(row.Save, self.Width - 102, 22, 82, 34)
            end
        end
    end
end
function Browser:SetQuery(query) self.Search.Text = tostring(query); self:Refresh(true) end
function Browser:Layout(width, height)
    self.Width, self.Height = width, height
    UI.Place(self.Root, 0, 0, width, height)
    UI.Place(self.Search, 0, 0, width, 42)
    local filterWidth = math.min(138, (width - 16) / 3)
    for index, button in ipairs(self.Filters) do UI.Place(button, (index - 1) * (filterWidth + 8), 54, filterWidth, 34) end
    UI.Place(self.Count, 0, 96, width, 22)
    UI.Place(self.List, 0, 128, width, math.max(88, height - 128))
    UI.Place(self.Empty, 8, 28, width - 16, 44)
    self:RenderRows()
end
function Browser:GetDiagnostics()
    local visible = 0; for _, row in ipairs(self.Rows) do if row.Root.Visible then visible = visible + 1 end end
    return {CatalogEntries = #self.Catalog.Records, Matches = #self.Results, AllocatedRows = #self.Rows, VisibleRows = visible}
end
return Browser
local UI = require(script.Parent.Parent.Core.UI)
local Virtual = require(script.Parent.Parent.Core.Virtual)
local Browser = {}
Browser.__index = Browser
function Browser.new(page, catalog, config)
    config = config or {}
    local window, scope = page.Window, page.Scope:Child()
    local self = setmetatable({Page = page, Window = window, Scope = scope, Catalog = catalog, Rows = {}, Results = {}, Filter = 'All', Width = 700, Height = 500}, Browser)
    self.Root = scope:Give(UI.Frame(window, page.Root, 'GameBrowser', 'Shell')); self.Root.BackgroundTransparency = 1
    self.Search = UI.Box(window, self.Root, 'GameSearch', 'Search games, categories, or tags...')
    self.Count = UI.Text(window, self.Root, '', 13, 'Muted')
    self.Filters = {}
    for index, name in ipairs({'All games', 'Favorites', 'This game'}) do
        local button = UI.Button(window, self.Root, 'Filter_' .. index, name)
        self.Filters[index] = button
        scope:Connect(button.Activated, function() self.Filter = ({'All', 'Favorites', 'Current'})[index]; self:Refresh(true) end)
    end
    self.List = UI.Scroll(window, self.Root, 'GameList')
    self.Empty = UI.Text(window, self.List, 'No games match your search.', 16, 'Muted')
    self.Empty.TextXAlignment = Enum.TextXAlignment.Center
    self.Current = catalog:Detect(game.PlaceId, game.GameId)
    local queryTask
    scope:Connect(self.Search:GetPropertyChangedSignal('Text'), function()
        if queryTask then scope:Cancel(queryTask) end
        queryTask = scope:Delay(.12, function() queryTask = nil; self:Refresh(true) end)
    end)
    scope:Connect(self.List:GetPropertyChangedSignal('CanvasPosition'), function() self:RenderRows() end)
    scope:Connect(catalog.Changed, function() self:Refresh(false) end)
    self.OnSelect = config.OnSelect or function(record)
        local ok, err = window:OpenGame(catalog, record.Id)
        if not ok then window:Notify({Title = 'Could not open game', Content = err}) end
    end
    self:Refresh(true)
    return self
end
function Browser:Refresh(reset)
    local options = {Favorites = self.Filter == 'Favorites'}
    if self.Filter == 'Current' then
        if not self.Current then self.Results = {} else options.Current = self.Current; self.Results = self.Catalog:Search(self.Search.Text, options) end
    else self.Results = self.Catalog:Search(self.Search.Text, options) end
    self.Count.Text = string.format('%d of %d games', #self.Results, #self.Catalog.Records)
    self.Empty.Visible = #self.Results == 0
    self.List.CanvasSize = UDim2.fromOffset(0, #self.Results * 88)
    if reset then self.List.CanvasPosition = Vector2.zero end
    for index, button in ipairs(self.Filters) do button.BackgroundColor3 = self.Filter == ({'All', 'Favorites', 'Current'})[index] and self.Window.Theme.Selection or self.Window.Theme.Raised end
    self:RenderRows()
end
function Browser:RenderRows()
    if not self.Scope.Alive then return end
    local first, last, capacity = Virtual.Range(#self.Results, self.List.CanvasPosition.Y, math.max(1, self.Height - 132), 88, 2)
    for slot = 1, math.max(#self.Rows, capacity) do
        local row = self.Rows[slot]
        if not row and slot <= capacity then
            row = {Root = UI.Card(self.Window, self.List, 'GameRow_' .. slot)}
            row.Hit = UI.Button(self.Window, row.Root, 'Open', '', 'Card'); row.Hit.BackgroundTransparency = 1
            row.Icon = UI.Button(self.Window, row.Root, 'GameIcon', '', 'Selection', 12); row.Icon.Active = false; row.Icon.Selectable = false
            row.Name = UI.Text(self.Window, row.Root, '', 16, 'Text', 'Medium')
            row.Meta = UI.Text(self.Window, row.Root, '', 12, 'Muted')
            row.Save = UI.Button(self.Window, row.Root, 'Favorite', 'Save')
            self.Scope:Connect(row.Hit.Activated, function() if row.Record then self.OnSelect(row.Record) end end)
            self.Scope:Connect(row.Save.Activated, function() if row.Record then self.Catalog:SetFavorite(row.Record.Id, not self.Catalog.Favorites[row.Record.Id]) end end)
            self.Rows[slot] = row
        end
        if row then
            local index = first + slot - 1
            row.Record = slot <= capacity and self.Results[index] or nil
            row.Root.Visible = row.Record ~= nil and index <= last
            if row.Record then
                local record = row.Record
                row.Name.Text = record.Name
                row.Meta.Text = record.Category .. '  /  ' .. (record.Status == 'ComingSoon' and 'Coming soon' or record.Status)
                row.Icon.Text = record.Name:sub(1, 1):upper()
                row.Save.Text = self.Catalog.Favorites[record.Id] and 'Saved' or 'Save'
                UI.Place(row.Root, 0, (index - 1) * 88, self.Width - 6, 78)
                UI.Place(row.Hit, 0, 0, self.Width - 108, 78)
                UI.Place(row.Icon, 14, 15, 46, 46)
                UI.Place(row.Name, 76, 15, math.max(40, self.Width - 190), 24)
                UI.Place(row.Meta, 76, 41, math.max(40, self.Width - 190), 20)
                UI.Place(row.Save, self.Width - 102, 22, 82, 34)
            end
        end
    end
end
function Browser:SetQuery(query) self.Search.Text = tostring(query); self:Refresh(true) end
function Browser:Layout(width, height)
    self.Width, self.Height = width, height
    UI.Place(self.Root, 0, 0, width, height)
    UI.Place(self.Search, 0, 0, width, 42)
    local filterWidth = math.min(138, (width - 16) / 3)
    for index, button in ipairs(self.Filters) do UI.Place(button, (index - 1) * (filterWidth + 8), 54, filterWidth, 34) end
    UI.Place(self.Count, 0, 96, width, 22)
    UI.Place(self.List, 0, 128, width, math.max(88, height - 128))
    UI.Place(self.Empty, 8, 28, width - 16, 44)
    self:RenderRows()
end
function Browser:GetDiagnostics()
    local visible = 0; for _, row in ipairs(self.Rows) do if row.Root.Visible then visible = visible + 1 end end
    return {CatalogEntries = #self.Catalog.Records, Matches = #self.Results, AllocatedRows = #self.Rows, VisibleRows = visible}
end
return Browser
