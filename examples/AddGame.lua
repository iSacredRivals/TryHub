-- Use this function after creating a window. Replace identifiers with your own.
return function(SweetUI, Window)
    local Catalog = SweetUI:CreateCatalog({{
        Id = 'my-experience',
        Name = 'My Experience',
        Category = 'Adventure',
        PlaceIds = {123456789}, -- Replace this sample with your real place ID.
        UniverseIds = {},
        Build = function(context)
            local Section = context.Page:Section('Settings')
            Section:Toggle({Name = 'Show preview', Flag = 'Preview', Default = false, Callback = function(enabled)
                print('Preview:', enabled)
            end})
            -- Use context.Scope:Connect(...) or context.Scope:Spawn(...) for work
            -- that should stop when this module is unloaded.
        end,
    }})
    Window:AddGameBrowser(Catalog)
    -- Metadata lookup does not build or execute the module.
    local Current = Catalog:Detect(game.PlaceId, game.GameId)
    if Current then print('Current experience:', Current.Name) end
    return Catalog
end
