# TryHub / SweetUI

**SweetUI** is the reusable Roblox UI library inside TryHub. It keeps the black glass, spacious sidebar, white accents, rounded cards, and dashboard gauges from the Sweet Bounty interface.

It includes a searchable game catalog designed for 1,000+ metadata entries, favorites, lazy game modules, profiles, mobile navigation, and reusable controls. Each window has independent state and theme settings.

The catalog demo contains **1,200 synthetic entries and two example modules**. It does not contain 1,200 working game scripts.

## What changed in 1.1

- Short control forms, direct page controls, declarative page setup, and automatic game registration.
- Hidden sections now disable their hotkeys and release held bindings.
- Existing favorites survive browser attachment; the current-game filter updates after later registrations.
- Successful module loads return `true, nil`; bundled builds support lazy external ModuleScripts.
- Tiny slider increments, numeric-input validation, nested modal input locks, and delayed-task cleanup are repaired.
- Original configuration-table APIs remain supported.

## Try the demo

In an environment that provides `game:HttpGet` and `loadstring`:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/iSacredRivals/TryHub/main/dist/HubDemo.lua"))()
```

In **Roblox Studio**, create a ModuleScript named `SweetUI` in `ReplicatedStorage`, paste [dist/SweetUI.lua](dist/SweetUI.lua) into it, then run [examples/Quickstart.client.lua](examples/Quickstart.client.lua) as a LocalScript under `StarterPlayerScripts`.

For the complete demo in Studio, paste [dist/HubDemo.lua](dist/HubDemo.lua) into a LocalScript after installing the ModuleScript. Studio does not require HTTP access for this route.

## Your first interface

```lua
local SweetUI = require(game:GetService("ReplicatedStorage"):WaitForChild("SweetUI"))
local Window = SweetUI:Create("My Hub")
local Main = Window:Tab("Main")

Main:Toggle("Enabled", false, function(value)
    print("Enabled:", value)
end)
Main:Slider("Intensity", {0, 100}, 50)
Main:Dropdown("Mode", {"Soft", "Bright", "Pulse"}, "Soft")
Main:Button("Say hello", function()
    Window:Notify({Title = "Hello!", Content = "Your interface is ready."})
end)
```

Sections are optional. Controls added directly to a page share one automatic Controls section. Configuration tables still work when you need options such as a saved `Flag`:

```lua
Main:Toggle({Name = "Enabled", Default = false, Flag = "Enabled", Callback = function(value)
    print(value)
end})
```

You can also build an entire interface with one configuration table; see [EasySetup.client.lua](examples/EasySetup.client.lua). A `Flag` names a saved value. Give each control a unique flag within its game or window.

## Add a game

```lua
Window:AddGame({
    Name = "My Game",
    PlaceId = 123456789, -- replace this sample ID
    Build = function(Game)
        Game:Toggle({Name = "Preview", Flag = "Preview", Default = false})
    end,
})
```

The first `AddGame` creates a catalog and Games page for you. IDs default to a name slug such as `my-game`; you can supply `Id` yourself. `PlaceId` and `UniverseId` accept one identifier, while the original `PlaceIds` and `UniverseIds` arrays still work.

For an existing ModuleScript, use `Module = yourModuleScript` instead of `Build`. It should return a function taking the game context. The ModuleScript is required only when opened. `Window:OpenCurrentGame()` detects and opens a registered match for the current place/universe.

`Build` runs when that game is opened. A small pool of rows renders the catalog; it does not create one GUI per registered game. Game flags receive a namespace such as `game.my-game.Preview`. Async builders have a default 15-second deadline, and pending loads are cancelled when another game is selected. A failed load leaves the previous module usable.

See [examples/AddGame.lua](examples/AddGame.lua), [API reference](docs/API.md), and [validation notes](docs/VALIDATION.md). Manual `CreateCatalog` / `AddGameBrowser` setup remains available.

## Controls

Sections expose `Toggle`, `Slider`, `Dropdown`, `Input`, `Keybind`, `ColorPicker`, `Gauge`, `Button`, `Label`, and `Paragraph`. `CreateToggle`, `AddToggle`, and equivalent aliases are also available.

Controls provide `Get`, `Set(value, silent)`, `SetVisible`, `SetDisabled`, `SetTitle`, `SetDescription`, and `Destroy`. Buttons, labels, and paragraphs do not store values. A second argument of `true` suppresses a value-change callback.

`Page:Stats(...)` builds large dashboard metrics. Gauges use the segmented circular design from the original interface.

## Profiles

```lua
local ok, message = Window:SaveProfile("my-preset")
Window:LoadProfile("my-preset", true)
Window:SetAutoSave(true, 1, "my-preset") -- debounce changes for one second
```

File APIs are optional. Without them, profile saving uses memory for the current session and returns a message saying so. Studio applications can use `ExportProfile`, `ImportProfile`, or supply a storage adapter. Invalid imports are validated before state is applied.

## Build and verify

Install Python 3 and [Lune 0.10.5](https://github.com/lune-org/lune/releases/tag/v0.10.5), then run:

```sh
python3 scripts/check.py
```

Set `LUNE` to its executable path when it is not on `PATH`. This builds both distributions, compiles the Lua/Luau files, and runs source and bundle regressions. CI runs the same command.

For the interactive browser preview of the actual Lua GUI tree:

```sh
python3 preview/serve.py
```

Open `http://127.0.0.1:8766/`. This preview uses the headless test runtime; it is not Roblox's renderer. Test the final interface in Roblox before release.

## Files

| Location | Purpose |
| --- | --- |
| `dist/SweetUI.lua` | Standalone library / ModuleScript source |
| `dist/HubDemo.lua` | Ready-to-run catalog demo |
| `src/` | Modular source |
| `examples/` | Beginner examples and module template |
| `tests/` | Deterministic runtime and regressions |
| `preview/` | Interactive browser rendering of the Lua GUI tree |
| `docs/` | API and validation details |

MIT License. Darling & SacredRivals.
# TryHub / SweetUI

**SweetUI** is the reusable Roblox UI library inside TryHub. It keeps the black glass, spacious sidebar, white accents, rounded cards, and dashboard gauges from the Sweet Bounty interface.

It includes a searchable game catalog designed for 1,000+ metadata entries, favorites, lazy game modules, profiles, mobile navigation, and reusable controls. Each window has independent state and theme settings.

The catalog demo contains **1,200 synthetic entries and two example modules**. It does not contain 1,200 working game scripts.

## Try the demo

In an environment that provides `game:HttpGet` and `loadstring`:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/iSacredRivals/TryHub/main/dist/HubDemo.lua"))()
```

In **Roblox Studio**, create a ModuleScript named `SweetUI` in `ReplicatedStorage`, paste [dist/SweetUI.lua](dist/SweetUI.lua) into it, then run [examples/Quickstart.client.lua](examples/Quickstart.client.lua) as a LocalScript under `StarterPlayerScripts`.

For the complete demo in Studio, paste [dist/HubDemo.lua](dist/HubDemo.lua) into a LocalScript after installing the ModuleScript. Studio does not require HTTP access for this route.

## Your first interface

```lua
local SweetUI = require(game:GetService("ReplicatedStorage"):WaitForChild("SweetUI"))
local Window = SweetUI:CreateWindow({Name = "My Hub", Subtitle = "By me"})
local Page = Window:Page({Name = "Dashboard", Description = "Welcome back."})
local Section = Page:Section("Settings")

local Enabled = Section:Toggle({
    Name = "Enabled",
    Default = false,
    Flag = "Enabled",
    Callback = function(value)
        print("Enabled:", value)
    end,
})

Section:Slider({Name = "Intensity", Range = {0, 100}, Default = 50, Flag = "Intensity"})
Section:Button({Name = "Say hello", Text = "Show", Callback = function()
    Window:Notify({Title = "Hello!", Content = "Your interface is ready."})
end})
```

`Window` is the whole interface, `Page` is a sidebar destination, and `Section` groups related controls. A `Flag` names a saved value. Use a unique flag for each control within its game or window.

## Add a game

```lua
local Catalog = SweetUI:CreateCatalog({{
    Id = "my-game",
    Name = "My Game",
    Category = "Adventure",
    PlaceIds = {123456789}, -- replace this sample ID
    Build = function(context)
        context.Page:Section("Settings"):Toggle({Name = "Preview", Flag = "Preview", Default = false})
    end,
}})
Window:AddGameBrowser(Catalog)
```

`Build` runs when that game is opened. A small pool of visible rows renders the catalog; it does not create one GUI per registered game. Game flags receive a namespace such as `game.my-game.Preview`.

Async builders have a default 15-second deadline. Selecting a different game cancels a pending build. If a build fails, its temporary UI is removed and the previous module remains usable. Own background tasks and event connections with `context.Scope` so switching games releases them.

See [examples/AddGame.lua](examples/AddGame.lua), [API reference](docs/API.md), and [validation notes](docs/VALIDATION.md).

## Controls

Sections expose `Toggle`, `Slider`, `Dropdown`, `Input`, `Keybind`, `ColorPicker`, `Gauge`, `Button`, `Label`, and `Paragraph`. `CreateToggle`, `AddToggle`, and equivalent aliases are also available.

Controls provide `Get`, `Set(value, silent)`, `SetVisible`, `SetDisabled`, `SetTitle`, `SetDescription`, and `Destroy`. Buttons, labels, and paragraphs do not store values. A second argument of `true` suppresses a value-change callback.

`Page:Stats(...)` builds large dashboard metrics. Gauges use the segmented circular design from the original interface.

## Profiles

```lua
local ok, message = Window:SaveProfile("my-preset")
Window:LoadProfile("my-preset", true)
Window:SetAutoSave(true, 1, "my-preset") -- debounce changes for one second
```

File APIs are optional. Without them, profile saving uses memory for the current session and returns a message saying so. Studio applications can use `ExportProfile`, `ImportProfile`, or supply a storage adapter. Invalid imports are validated before state is applied.

## Build and verify

Install Python 3 and [Lune 0.10.5](https://github.com/lune-org/lune/releases/tag/v0.10.5), then run:

```sh
python3 scripts/check.py
```

Set `LUNE` to its executable path when it is not on `PATH`. This builds both distributions, compiles the Lua/Luau files, and runs source and bundle regressions. CI runs the same command.

For the interactive browser preview of the actual Lua GUI tree:

```sh
python3 preview/serve.py
```

Open `http://127.0.0.1:8766/`. This preview uses the headless test runtime; it is not Roblox's renderer. Test the final interface in Roblox before release.

## Files

| Location | Purpose |
| --- | --- |
| `dist/SweetUI.lua` | Standalone library / ModuleScript source |
| `dist/HubDemo.lua` | Ready-to-run catalog demo |
| `src/` | Modular source |
| `examples/` | Beginner examples and module template |
| `tests/` | Deterministic runtime and regressions |
| `preview/` | Interactive browser rendering of the Lua GUI tree |
| `docs/` | API and validation details |

MIT License. Darling & SacredRivals.
