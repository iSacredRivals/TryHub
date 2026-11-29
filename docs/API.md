# SweetUI 1.1 API

## Short setup

`SweetUI:Create("My Hub")` aliases `CreateWindow`. `Window:Tab("Main")` aliases `Page`. Both still accept configuration tables.

Controls can be added directly to a page; one Controls section is created automatically. Sections remain available for grouping. The short forms work on pages, sections, and game build contexts:

| Method | Short form |
| --- | --- |
| Toggle | `Toggle(name, default, callback)` |
| Button | `Button(name, callback)` |
| Slider | `Slider(name, {min, max}, default, callback)` |
| Dropdown | `Dropdown(name, options, default, callback)` |
| Input | `Input(name, defaultText, callback)` |
| Keybind | `Keybind(name, key, callback)` |
| Color picker | `ColorPicker(name, color, callback)` |
| Gauge | `Gauge(name, maximum, value)` |
| Label | `Label(text)` |
| Paragraph | `Paragraph(title, content)` |

Callbacks/defaults may be omitted. Use the original table form for flags and extra options. A callback immediately after the name is also accepted for ordinary default-value controls.

`SweetUI:Create({Pages = {...}})` accepts page definitions with `Controls` and/or `Sections`. Each control definition supplies `Type` (case-insensitive) plus its normal options. `Tabs` aliases `Pages`. Invalid setup destroys the partial window and releases its resources before reporting the error. See `examples/EasySetup.client.lua`.

## Windows and pages

```lua
local Window = SweetUI:CreateWindow({
    Name = "TryHub", Subtitle = "By Darling", Width = 1140, Height = 768,
    ToggleKey = Enum.KeyCode.RightControl, Draggable = true,
    Blur = true, BlurSize = 3, Dim = true, ModuleTimeout = 15,
})
local Page = Window:Page({Name = "Dashboard", Description = "Welcome back."})
local Section = Page:Section({Name = "Settings", Wide = false})
```

`Window:CreateTab` aliases `Page`. `Page:CreateSection` and `CreateCard` alias `Section`. Sections use two columns when space permits and one on narrow screens. The sidebar becomes a drawer below 760 viewport pixels.

| Window method | Purpose |
| --- | --- |
| `Page(config)` | Create a page; returns the page object. |
| `SelectPage(page)` | Navigate to a page. |
| `Show`, `Hide`, `Toggle` | Change visibility. Hiding releases held input and closes modals silently. |
| `SetTitle`, `SetSubtitle` | Update branding. |
| `SetToggleKey(enum)` | Change the window shortcut. |
| `SetDraggable(boolean)` | Enable or disable desktop dragging. |
| `SetTheme(colors)` | Set this window's theme using the default palette plus overrides. |
| `SetAccent(color)` | Change its accent while preserving its other colors. |
| `Notify(config)` | Show a toast; returns a handle with `Close`. At most four are visible. |
| `Confirm(config)` | Show a modal; returns `Resolve(boolean)` and a `Resolved` signal. |
| `AddGameBrowser(catalog, options)` | Return a page and its browser. |
| `AddGame(entry)` | Register a game and create an owned catalog/browser on first use. |
| `OpenCurrentGame()` | Detect and open the current registered place/universe. |
| `OpenGame(catalog, id)` | Mount a game module; returns success and an optional error. May yield during loading. |
| `SaveProfile`, `LoadProfile` | Read/write a named profile. |
| `ExportProfile`, `ImportProfile` | Work with profile JSON directly. |
| `SetAutoSave(enabled, delay, name)` | Debounce profile changes; delay is 0.5–60 seconds. |
| `GetDiagnostics()` | Read page, scope, and binding counts for development. |
| `Destroy()` | Release the window and its owned UI, tasks, connections, input, blur, and state. |

Pages have direct control methods, `Build(definition)`, `Section`, `Stats`, `Select`/`Activate`, `SetTitle`, and `Destroy`. Sections have control constructors, `SetVisible`, and `Destroy`. A section's `Wide = true` spans the content width.

Use `Window.Changed:Connect(function(flag, value, previous) ... end)` for state changes, or `Window.State:Get(flag)` / `Set(flag, value, silent)` / `Reset(flag)`. Disconnect subscriptions you own, or register them through a scope.

Themes support `Shell`, `Sidebar`, `Card`, `Raised`, `Border`, `Selection`, `Text`, `Muted`, `Soft`, `Accent`, `Ink`, `Success`, and `Danger` Color3 tokens. Themes and state are independent between windows.

## Controls

All controls support `SetVisible`, `SetDisabled`, `SetTitle`, `SetDescription`, and idempotent `Destroy`. Value controls also support `Get` and `Set(value, silent)`. Programmatic updates still work while a control is disabled. `Visible = false` and `Disabled = true` are accepted initially.

| Constructor | Main fields / values |
| --- | --- |
| `Toggle` | `Default` boolean; callback receives a boolean. |
| `Slider` | `Range = {min, max}`, `Step`/`Increment`, `Default`, `Suffix`; finite numbers snap relative to the minimum. |
| `Dropdown` | `Options`, `Default`, `Multiple`, `MaxOptions`; one string or an array. Long option lists reuse rows. |
| `Input` | `Default`, `Placeholder`, `MaxLength`, `NumbersOnly`, `OnEnter`, `Validate`; callback receives text. |
| `Keybind` | `Key`, `Hold`, `Callback`, `OnChanged`; callback triggers with a key enum or held boolean. |
| `ColorPicker` | `Color` or `Default`; accepts Color3 or three/six digit hex. `GetHex` returns a hex string. |
| `Gauge` | `Value`/`Default`, `Max`, `Suffix`; segmented ring with a numeric value. |
| `Button` | `Text`, `Callback`; `Trigger` runs the action and prevents overlapping invocations. |
| `Label` | `Name`; informational text. |
| `Paragraph` | `Name`, `Content`; informational title and description. |

`Name`, `Description`, `Flag`, and `Callback` apply across value controls. `CurrentValue` overrides `Default` when both are supplied. Flags cannot begin with `@`; that prefix is reserved for library state. Duplicate flags fail before UI allocation.

Dropdowns accept only available options and reject excessive selections. Duplicate selections are removed. `Refresh(options, selection)` replaces options; omitted selection retains valid choices. Single selection uses `""` as its empty value; multiple selection uses `{}`.

Keybind callbacks use `Callback` or alias `OnTrigger`; rebinding invokes `OnChanged`. Click the badge to capture a key. Escape cancels; Backspace/Delete clears. Active holds release on rebind, focus loss, disabling, hiding, and destruction. Keybind controls on ordinary hidden pages remain hotkeys while the window is visible; explicitly hidden sections and controls disable their bindings.

Buttons execute within their control scope. Background actions stop when the owner is destroyed. Errors are reported through `warn` and optional window `OnError`.

```lua
local metrics = Page:Stats({
    {Id = "games", Label = "Games", Value = 1200},
    {Id = "version", Label = "Version", Value = SweetUI.Version},
})
metrics.games:Set(1201)
```

## Catalog and module lifecycle

```lua
local Catalog = SweetUI:CreateCatalog()
Catalog:Register({
    Id = "my-game", Name = "My Game", Category = "Adventure",
    PlaceIds = {123456789}, UniverseIds = {}, Tags = {"example"}, Status = "Ready",
    Build = function(context)
        context.Page:Section("Settings"):Toggle({Name = "Preview", Flag = "Preview", Default = false})
        context.Scope:Connect(game:GetService("RunService").Heartbeat, function() end)
    end,
})
```

When omitted, IDs are generated from the name, such as `My Game` → `my-game`. Explicit IDs use letters, digits, underscores, or hyphens. Singular `PlaceId`/`UniverseId` aliases the corresponding array. A `Module` field may replace `Build` with a lazy ModuleScript returning a function or `{Build = function(context) ... end}`. ModuleScript loading works in the standalone distribution too. Place/universe identifiers must be positive safe integers. Duplicate game/place/universe identifiers are rejected. `RegisterBatch(entries)` validates the entire batch before changing the catalog.

| Catalog method | Purpose |
| --- | --- |
| `Register` / `RegisterBatch` | Add metadata and optional builders. Registration does not execute builders. |
| `Get(id)` | Read a record. Treat records as immutable. |
| `Detect(placeId, universeId)` | Indexed lookup; place match takes precedence. |
| `Search(query, options)` | Literal, case-insensitive token search across name, ID, category, and tags. |
| `SetFavorite(id, boolean)` / `GetFavorites()` | Manage favorite IDs. |
| `RestoreFavorites(ids)` | Restore known favorites. |
| `Destroy()` | Release catalog data and its Changed signal. |

Search options include `Favorites`, `Category`, `Status`, and `Current` (a record). Status values are `Ready`, `Maintenance`, and `ComingSoon`. Only Ready records with a builder can open.

`Window:AddGameBrowser` creates All games / Favorites / This game filters. Browser methods include `SetQuery` and `GetDiagnostics`. A window uses one catalog; the caller owns the catalog's lifetime. The demo gives it to `Window.Scope` for automatic destruction.

Builders receive `{Window, Page, Scope, Game, State}` plus page method shortcuts such as `context:Toggle(...)` and `context:Section(...)`. Their page remains hidden until loading succeeds. Every flag receives `game.<id>.` automatically. A failed/timed-out/cancelled build removes temporary UI and restores its prior namespace values. The previous successful module stays available until another module commits.

Builders may yield while requiring their module or loading data. The default deadline is 15 seconds; configure `ModuleTimeout` up to 120. Keep continuing background work in the supplied scope:

```lua
context.Scope:Spawn(function()
    while context.Scope.Alive do
        task.wait(1)
        -- Update your own state here.
    end
end)
```

Selecting another game or destroying the window cancels an in-progress builder. Scope cleanup covers tasks, connections, child scopes, instances, and cleanup functions; external operations outside that scope remain your module's responsibility.

## Profiles and storage

Profiles contain typed JSON values, including colors and keybind enums. Imports validate all values before committing state. Observers see the committed batch. `ImportProfile(json, true)` suppresses control callbacks while retaining the Changed event.

File-capable hosts save under `SweetUI/<name>.json`; names contain only letters, digits, underscores, and hyphens. Disk write failures return errors. Without file APIs, the default adapter stores profiles only for the current session.

A custom adapter can be supplied as `Storage = adapter` with `adapter:Read(name)` returning JSON or `nil, error`, and `adapter:Write(name, json)` returning `success, message`. Use your application's server-side persistence when building an ordinary Roblox experience; the UI itself does not provide a DataStore or server authorization.

Favorites are included as an internal profile value. Auto-save is opt-in, scoped to one window, and cancelled on disabling or destruction.
# SweetUI 1.0 API

## Windows and pages

```lua
local Window = SweetUI:CreateWindow({
    Name = "TryHub", Subtitle = "By Darling", Width = 1140, Height = 768,
    ToggleKey = Enum.KeyCode.RightControl, Draggable = true,
    Blur = true, BlurSize = 3, Dim = true, ModuleTimeout = 15,
})
local Page = Window:Page({Name = "Dashboard", Description = "Welcome back."})
local Section = Page:Section({Name = "Settings", Wide = false})
```

`Window:CreateTab` aliases `Page`. `Page:CreateSection` and `CreateCard` alias `Section`. Sections use two columns when space permits and one on narrow screens. The sidebar becomes a drawer below 760 viewport pixels.

| Window method | Purpose |
| --- | --- |
| `Page(config)` | Create a page; returns the page object. |
| `SelectPage(page)` | Navigate to a page. |
| `Show`, `Hide`, `Toggle` | Change visibility. Hiding releases held input and closes modals silently. |
| `SetTitle`, `SetSubtitle` | Update branding. |
| `SetToggleKey(enum)` | Change the window shortcut. |
| `SetDraggable(boolean)` | Enable or disable desktop dragging. |
| `SetTheme(colors)` | Set this window's theme using the default palette plus overrides. |
| `SetAccent(color)` | Change its accent while preserving its other colors. |
| `Notify(config)` | Show a toast; returns a handle with `Close`. At most four are visible. |
| `Confirm(config)` | Show a modal; returns `Resolve(boolean)` and a `Resolved` signal. |
| `AddGameBrowser(catalog, options)` | Return a page and its browser. |
| `OpenGame(catalog, id)` | Mount a game module; returns success and an optional error. May yield during loading. |
| `SaveProfile`, `LoadProfile` | Read/write a named profile. |
| `ExportProfile`, `ImportProfile` | Work with profile JSON directly. |
| `SetAutoSave(enabled, delay, name)` | Debounce profile changes; delay is 0.5–60 seconds. |
| `GetDiagnostics()` | Read page, scope, and binding counts for development. |
| `Destroy()` | Release the window and its owned UI, tasks, connections, input, blur, and state. |

Pages have `Section`, `Stats`, `Select`/`Activate`, `SetTitle`, and `Destroy`. Sections have control constructors, `SetVisible`, and `Destroy`. A section's `Wide = true` spans the content width.

Use `Window.Changed:Connect(function(flag, value, previous) ... end)` for state changes, or `Window.State:Get(flag)` / `Set(flag, value, silent)` / `Reset(flag)`. Disconnect subscriptions you own, or register them through a scope.

Themes support `Shell`, `Sidebar`, `Card`, `Raised`, `Border`, `Selection`, `Text`, `Muted`, `Soft`, `Accent`, `Ink`, `Success`, and `Danger` Color3 tokens. Themes and state are independent between windows.

## Controls

All controls support `SetVisible`, `SetDisabled`, `SetTitle`, `SetDescription`, and idempotent `Destroy`. Value controls also support `Get` and `Set(value, silent)`. Programmatic updates still work while a control is disabled. `Visible = false` and `Disabled = true` are accepted initially.

| Constructor | Main fields / values |
| --- | --- |
| `Toggle` | `Default` boolean; callback receives a boolean. |
| `Slider` | `Range = {min, max}`, `Step`/`Increment`, `Default`, `Suffix`; finite numbers snap relative to the minimum. |
| `Dropdown` | `Options`, `Default`, `Multiple`, `MaxOptions`; one string or an array. Long option lists reuse rows. |
| `Input` | `Default`, `Placeholder`, `MaxLength`, `NumbersOnly`, `OnEnter`, `Validate`; callback receives text. |
| `Keybind` | `Key`, `Hold`, `Callback`, `OnChanged`; callback triggers with a key enum or held boolean. |
| `ColorPicker` | `Color` or `Default`; accepts Color3 or three/six digit hex. `GetHex` returns a hex string. |
| `Gauge` | `Value`/`Default`, `Max`, `Suffix`; segmented ring with a numeric value. |
| `Button` | `Text`, `Callback`; `Trigger` runs the action and prevents overlapping invocations. |
| `Label` | `Name`; informational text. |
| `Paragraph` | `Name`, `Content`; informational title and description. |

`Name`, `Description`, `Flag`, and `Callback` apply across value controls. `CurrentValue` overrides `Default` when both are supplied. Flags cannot begin with `@`; that prefix is reserved for library state. Duplicate flags fail before UI allocation.

Dropdowns accept only available options and reject excessive selections. Duplicate selections are removed. `Refresh(options, selection)` replaces options; omitted selection retains valid choices. Single selection uses `""` as its empty value; multiple selection uses `{}`.

Keybind callbacks use `Callback` or alias `OnTrigger`; rebinding invokes `OnChanged`. Click the badge to capture a key. Escape cancels; Backspace/Delete clears. Active holds release on rebind, focus loss, disabling, hiding, and destruction. Keybind controls on ordinary hidden pages remain hotkeys while the window is visible; hidden individual controls are disabled.

Buttons execute within their control scope. Background actions stop when the owner is destroyed. Errors are reported through `warn` and optional window `OnError`.

```lua
local metrics = Page:Stats({
    {Id = "games", Label = "Games", Value = 1200},
    {Id = "version", Label = "Version", Value = SweetUI.Version},
})
metrics.games:Set(1201)
```

## Catalog and module lifecycle

```lua
local Catalog = SweetUI:CreateCatalog()
Catalog:Register({
    Id = "my-game", Name = "My Game", Category = "Adventure",
    PlaceIds = {123456789}, UniverseIds = {}, Tags = {"example"}, Status = "Ready",
    Build = function(context)
        context.Page:Section("Settings"):Toggle({Name = "Preview", Flag = "Preview", Default = false})
        context.Scope:Connect(game:GetService("RunService").Heartbeat, function() end)
    end,
})
```

IDs use letters, digits, underscores, or hyphens. Place/universe identifiers must be positive safe integers. Duplicate game/place/universe identifiers are rejected. `RegisterBatch(entries)` validates the entire batch before changing the catalog.

| Catalog method | Purpose |
| --- | --- |
| `Register` / `RegisterBatch` | Add metadata and optional builders. Registration does not execute builders. |
| `Get(id)` | Read a record. Treat records as immutable. |
| `Detect(placeId, universeId)` | Indexed lookup; place match takes precedence. |
| `Search(query, options)` | Literal, case-insensitive token search across name, ID, category, and tags. |
| `SetFavorite(id, boolean)` / `GetFavorites()` | Manage favorite IDs. |
| `RestoreFavorites(ids)` | Restore known favorites. |
| `Destroy()` | Release catalog data and its Changed signal. |

Search options include `Favorites`, `Category`, `Status`, and `Current` (a record). Status values are `Ready`, `Maintenance`, and `ComingSoon`. Only Ready records with a builder can open.

`Window:AddGameBrowser` creates All games / Favorites / This game filters. Browser methods include `SetQuery` and `GetDiagnostics`. A window uses one catalog; the caller owns the catalog's lifetime. The demo gives it to `Window.Scope` for automatic destruction.

Builders receive `{Window, Page, Scope, Game, State}`. Their page remains hidden until loading succeeds. Every flag receives `game.<id>.` automatically. A failed/timed-out/cancelled build removes temporary UI and restores its prior namespace values. The previous successful module stays available until another module commits.

Builders may yield while requiring their module or loading data. The default deadline is 15 seconds; configure `ModuleTimeout` up to 120. Keep continuing background work in the supplied scope:

```lua
context.Scope:Spawn(function()
    while context.Scope.Alive do
        task.wait(1)
        -- Update your own state here.
    end
end)
```

Selecting another game or destroying the window cancels an in-progress builder. Scope cleanup covers tasks, connections, child scopes, instances, and cleanup functions; external operations outside that scope remain your module's responsibility.

## Profiles and storage

Profiles contain typed JSON values, including colors and keybind enums. Imports validate all values before committing state. Observers see the committed batch. `ImportProfile(json, true)` suppresses control callbacks while retaining the Changed event.

File-capable hosts save under `SweetUI/<name>.json`; names contain only letters, digits, underscores, and hyphens. Disk write failures return errors. Without file APIs, the default adapter stores profiles only for the current session.

A custom adapter can be supplied as `Storage = adapter` with `adapter:Read(name)` returning JSON or `nil, error`, and `adapter:Write(name, json)` returning `success, message`. Use your application's server-side persistence when building an ordinary Roblox experience; the UI itself does not provide a DataStore or server authorization.

Favorites are included as an internal profile value. Auto-save is opt-in, scoped to one window, and cancelled on disabling or destruction.
