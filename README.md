# Rogue Energy Sweep

World of Warcraft: Forever energy readiness, ability planning and standalone energy HUD.

[Releases](https://github.com/JoBonacc/RogueEnergySweep/releases) · [Current user guide](addon/RogueEnergySweep/README.md) · [Changelog](CHANGELOG.md) · [Compatibility](docs/compatibility.md)

Type `/resweep` for the overview. Enable any of the three features independently, select visual styles in dropdowns, and expand advanced controls only when needed. Existing settings are preserved. All supported styles remain available.

## Development

The addon is in `addon/RogueEnergySweep/`. Run `lua5.3 tests/compatibility.lua` and `lua5.3 tests/api_contracts.lua` for the mock compatibility/regression suite. GitHub Actions validates and packages releases. Mock tests do not establish live WoW rendering or taint safety.

