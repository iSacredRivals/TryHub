-- Call this after creating a window. Replace the sample place ID with your own.
return function(SweetUI, Window)
    return Window:AddGame({
        Name = 'My Experience', -- Id defaults to "my-experience".
        Category = 'Adventure',
        PlaceId = 123456789,
        Build = function(Game)
            -- Direct control helpers work on the supplied game context too.
            Game:Toggle({Name = 'Show preview', Flag = 'Preview', Default = false, Callback = function(enabled)
                print('Preview:', enabled)
            end})
            -- Own continuing work with Game.Scope:Connect(...) / :Spawn(...).
        end,
    })
    -- AddGame automatically creates the catalog and Games page on first use.
    -- For a ModuleScript, replace Build with Module = yourModuleScript.
end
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
