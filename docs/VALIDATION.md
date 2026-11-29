# Validation

SweetUI 1.0.0 was checked locally with Lune 0.10.5.

- 34 behavioral regression cases pass against modular source and the standalone bundle.
- PASS Luau compilation: 24 files
- The catalog stress fixture contains 1,200 synthetic records; it allocates at most 16 GUI rows at the tested desktop viewport. Builders are not executed by registration or search.
- 160 repeated module switches preserve the number of live scopes, pages, and bound flags.
- Covered: profile validation and batch commit, state isolation, keybind release and rebinding, single-pointer dragging, virtual dropdowns, favorites, modal/toast cleanup, debounced saving, asynchronous module completion, cancellation, and timeout.
- The shipped Quickstart and HubDemo execute in the test runtime.

The browser preview renders the actual Lua GUI tree and forwards interactions into the headless runtime. Browser DOM checks were available; screenshot capture timed out, so no screenshot-based visual verification is claimed. This is not Roblox's native rendering/input/tween engine.

Before release, run the demo in Roblox and check fonts, assets, clipping, scrolling, touch, gamepad focus, camera replacement, modal sizing, and real module dependencies. File API and storage permissions depend on the host. The demo is a UI/catalog demonstration, not 1,200 implemented game scripts.

Run `python3 scripts/check.py` to reproduce the build, compilation, and behavioral checks.
