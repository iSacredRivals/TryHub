local Signal = require(script.Parent.Parent.Core.Signal)
local Catalog = {}
Catalog.__index = Catalog
local function identifiers(values)
    local result = {}
    for _, value in ipairs(values or {}) do
        assert(type(value) == 'number' and value > 0 and value % 1 == 0 and value < 2 ^ 53, 'Game identifiers must be positive safe integers')
        result[#result + 1] = value
    end
    return result
end
function Catalog.new()
    return setmetatable({Records = {}, ById = {}, ByPlace = {}, ByUniverse = {}, Favorites = {}, Changed = Signal.new(), Destroyed = false}, Catalog)
end
function Catalog:RegisterBatch(entries)
    assert(not self.Destroyed, 'Catalog is destroyed')
    local pending, ids, places, universes = {}, {}, {}, {}
    for _, original in ipairs(entries) do
        assert(type(original) == 'table', 'Each game must be a configuration table')
        local entry = table.clone(original)
        if entry.Id == nil and type(entry.Name) == 'string' then entry.Id = entry.Name:lower():gsub('[^%w]+', '-'):gsub('^-', ''):gsub('-$', '') end
        if entry.PlaceIds == nil and entry.PlaceId ~= nil then entry.PlaceIds = {entry.PlaceId} end
        if entry.UniverseIds == nil and entry.UniverseId ~= nil then entry.UniverseIds = {entry.UniverseId} end
        if entry.Module ~= nil then
            assert(entry.Build == nil, 'Use either Build or Module for a game')
            assert(typeof(entry.Module) == 'Instance' and entry.Module:IsA('ModuleScript'), 'Module must be a ModuleScript')
            local module = entry.Module
            entry.Build = function(context)
                local loaded = require(module)
                if type(loaded) == 'function' then return loaded(context) end
                assert(type(loaded) == 'table' and type(loaded.Build) == 'function', 'Game ModuleScript must return a function or a table with Build')
                return loaded.Build(context)
            end
        end
        assert(type(entry.Id) == 'string' and entry.Id:match('^[%w_-]+$'), 'Game Id must contain letters, numbers, underscores or hyphens')
        assert(type(entry.Name) == 'string' and entry.Name ~= '', 'Game Name is required')
        assert(not self.ById[entry.Id] and not ids[entry.Id], 'Duplicate game Id: ' .. entry.Id)
        assert(entry.Build == nil or type(entry.Build) == 'function', 'Build must be a function')
        local record = {Id = entry.Id, Name = entry.Name, Description = entry.Description or '', Category = entry.Category or 'Other',
            Status = entry.Status or 'Ready', Tags = table.clone(entry.Tags or {}), PlaceIds = identifiers(entry.PlaceIds), UniverseIds = identifiers(entry.UniverseIds), Build = entry.Build}
        assert(record.Status == 'Ready' or record.Status == 'Maintenance' or record.Status == 'ComingSoon', 'Invalid game status')
        for _, tag in ipairs(record.Tags) do assert(type(tag) == 'string', 'Tags must be strings') end
        record.SearchText = string.lower(record.Name .. ' ' .. record.Id .. ' ' .. record.Category .. ' ' .. table.concat(record.Tags, ' '))
        for _, place in ipairs(record.PlaceIds) do assert(not self.ByPlace[place] and not places[place], 'Duplicate place identifier'); places[place] = record end
        for _, universe in ipairs(record.UniverseIds) do assert(not self.ByUniverse[universe] and not universes[universe], 'Duplicate universe identifier'); universes[universe] = record end
        ids[entry.Id] = record; pending[#pending + 1] = record
    end
    for _, record in ipairs(pending) do self.Records[#self.Records + 1] = record; self.ById[record.Id] = record end
    for key, record in pairs(places) do self.ByPlace[key] = record end
    for key, record in pairs(universes) do self.ByUniverse[key] = record end
    table.sort(self.Records, function(a, b)
        local left, right = a.Name:lower(), b.Name:lower()
        return left < right or (left == right and a.Id < b.Id)
    end)
    self.Changed:Fire('register', #pending)
    return self
end
function Catalog:Register(entry) self:RegisterBatch({entry}); return self.ById[entry.Id or entry.Name:lower():gsub('[^%w]+', '-'):gsub('^-', ''):gsub('-$', '')] end
function Catalog:Get(id) return self.ById[id] end
function Catalog:Detect(placeId, universeId) return self.ByPlace[placeId] or self.ByUniverse[universeId] end
function Catalog:Search(query, options)
    options = options or {}
    local tokens, results = {}, {}
    for token in tostring(query or ''):lower():gmatch('%S+') do tokens[#tokens + 1] = token end
    for _, record in ipairs(self.Records) do
        local matches = (not options.Favorites or self.Favorites[record.Id]) and (not options.Category or record.Category == options.Category)
            and (not options.Status or record.Status == options.Status) and (not options.Current or record == options.Current)
        if matches then
            for _, token in ipairs(tokens) do if not record.SearchText:find(token, 1, true) then matches = false; break end end
        end
        if matches then results[#results + 1] = record end
    end
    return results
end
function Catalog:SetFavorite(id, favorite)
    assert(self.ById[id], 'Unknown game: ' .. tostring(id))
    local value = favorite == true
    if (self.Favorites[id] == true) == value then return end
    self.Favorites[id] = value and true or nil
    self.Changed:Fire('favorite', id, value)
end
function Catalog:GetFavorites()
    local result = {}; for id in pairs(self.Favorites) do result[#result + 1] = id end; table.sort(result); return result
end
function Catalog:RestoreFavorites(ids)
    local values = {}
    for _, id in ipairs(ids or {}) do if self.ById[id] then values[id] = true end end
    self.Favorites = values; self.Changed:Fire('favorites')
end
function Catalog:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true; self.Changed:Destroy(); self.Records = {}; self.ById = {}; self.ByPlace = {}; self.ByUniverse = {}; self.Favorites = {}
end
return Catalog
local Signal = require(script.Parent.Parent.Core.Signal)
local Catalog = {}
Catalog.__index = Catalog
local function identifiers(values)
    local result = {}
    for _, value in ipairs(values or {}) do
        assert(type(value) == 'number' and value > 0 and value % 1 == 0 and value < 2 ^ 53, 'Game identifiers must be positive safe integers')
        result[#result + 1] = value
    end
    return result
end
function Catalog.new()
    return setmetatable({Records = {}, ById = {}, ByPlace = {}, ByUniverse = {}, Favorites = {}, Changed = Signal.new(), Destroyed = false}, Catalog)
end
function Catalog:RegisterBatch(entries)
    assert(not self.Destroyed, 'Catalog is destroyed')
    local pending, ids, places, universes = {}, {}, {}, {}
    for _, entry in ipairs(entries) do
        assert(type(entry.Id) == 'string' and entry.Id:match('^[%w_-]+$'), 'Game Id must contain letters, numbers, underscores or hyphens')
        assert(type(entry.Name) == 'string' and entry.Name ~= '', 'Game Name is required')
        assert(not self.ById[entry.Id] and not ids[entry.Id], 'Duplicate game Id: ' .. entry.Id)
        assert(entry.Build == nil or type(entry.Build) == 'function', 'Build must be a function')
        local record = {Id = entry.Id, Name = entry.Name, Description = entry.Description or '', Category = entry.Category or 'Other',
            Status = entry.Status or 'Ready', Tags = table.clone(entry.Tags or {}), PlaceIds = identifiers(entry.PlaceIds), UniverseIds = identifiers(entry.UniverseIds), Build = entry.Build}
        assert(record.Status == 'Ready' or record.Status == 'Maintenance' or record.Status == 'ComingSoon', 'Invalid game status')
        for _, tag in ipairs(record.Tags) do assert(type(tag) == 'string', 'Tags must be strings') end
        record.SearchText = string.lower(record.Name .. ' ' .. record.Id .. ' ' .. record.Category .. ' ' .. table.concat(record.Tags, ' '))
        for _, place in ipairs(record.PlaceIds) do assert(not self.ByPlace[place] and not places[place], 'Duplicate place identifier'); places[place] = record end
        for _, universe in ipairs(record.UniverseIds) do assert(not self.ByUniverse[universe] and not universes[universe], 'Duplicate universe identifier'); universes[universe] = record end
        ids[entry.Id] = record; pending[#pending + 1] = record
    end
    for _, record in ipairs(pending) do self.Records[#self.Records + 1] = record; self.ById[record.Id] = record end
    for key, record in pairs(places) do self.ByPlace[key] = record end
    for key, record in pairs(universes) do self.ByUniverse[key] = record end
    table.sort(self.Records, function(a, b)
        local left, right = a.Name:lower(), b.Name:lower()
        return left < right or (left == right and a.Id < b.Id)
    end)
    self.Changed:Fire('register', #pending)
    return self
end
function Catalog:Register(entry) self:RegisterBatch({entry}); return self.ById[entry.Id] end
function Catalog:Get(id) return self.ById[id] end
function Catalog:Detect(placeId, universeId) return self.ByPlace[placeId] or self.ByUniverse[universeId] end
function Catalog:Search(query, options)
    options = options or {}
    local tokens, results = {}, {}
    for token in tostring(query or ''):lower():gmatch('%S+') do tokens[#tokens + 1] = token end
    for _, record in ipairs(self.Records) do
        local matches = (not options.Favorites or self.Favorites[record.Id]) and (not options.Category or record.Category == options.Category)
            and (not options.Status or record.Status == options.Status) and (not options.Current or record == options.Current)
        if matches then
            for _, token in ipairs(tokens) do if not record.SearchText:find(token, 1, true) then matches = false; break end end
        end
        if matches then results[#results + 1] = record end
    end
    return results
end
function Catalog:SetFavorite(id, favorite)
    assert(self.ById[id], 'Unknown game: ' .. tostring(id))
    local value = favorite == true
    if (self.Favorites[id] == true) == value then return end
    self.Favorites[id] = value and true or nil
    self.Changed:Fire('favorite', id, value)
end
function Catalog:GetFavorites()
    local result = {}; for id in pairs(self.Favorites) do result[#result + 1] = id end; table.sort(result); return result
end
function Catalog:RestoreFavorites(ids)
    local values = {}
    for _, id in ipairs(ids or {}) do if self.ById[id] then values[id] = true end end
    self.Favorites = values; self.Changed:Fire('favorites')
end
function Catalog:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true; self.Changed:Destroy(); self.Records = {}; self.ById = {}; self.ByPlace = {}; self.ByUniverse = {}; self.Favorites = {}
end
return Catalog
