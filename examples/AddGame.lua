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
