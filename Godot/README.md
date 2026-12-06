# 万道长生 · Godot 客户端

- Engine: Godot 4.7.2 stable, .NET edition
- Runtime: C# / .NET 9
- Target: Android ARM64, portrait, Android 8.0+ policy to be verified in export settings
- Rendering: GL Compatibility for broad mobile GPU coverage

## Architecture

- `src/Wandao.Domain` remains the authoritative, engine-independent world simulation.
- Godot owns scenes, rendering, touch input, navigation and presentation.
- Do not move population, household, economy, land, cultivation, faction or world-tick rules into scene scripts.
- Save data remains versioned and independent of Godot scene/node lifetimes.
- Unity code is retained as historical migration work and is not the active client.

## Android build

GitHub Actions workflow: **Godot Android APK**.

The workflow installs Godot 4.7.2 .NET export templates, .NET 9, Java 17 and Android SDK tooling, runs the canonical C# domain tests, compiles the Godot C# project and exports a debug APK artifact.

## Important validation boundary

Godot documents C# Android export as experimental. The first cloud build is a compatibility spike, not a claim that Android export is already proven. If the C# Android export path fails, keep the domain assembly and tests unchanged; evaluate a GDScript presentation shell with a platform-neutral domain bridge before changing the world model.

The current scene is a touch UI smoke test only. Its day button changes display text and does not advance the authoritative world simulation. The next milestone is a real adapter to `IntegratedWorldKernel`, followed by save/restore and device verification.
