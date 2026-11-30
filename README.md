# Rogue Energy Sweep

World of Warcraft: Forever energy readiness, ability planning and standalone energy HUD.

[Releases](https://github.com/JoBonacc/RogueEnergySweep/releases) · [Current user guide](addon/RogueEnergySweep/README.md) · [Changelog](CHANGELOG.md) · [Compatibility](docs/compatibility.md)

Type `/resweep` for the overview. Enable any of the three features independently, select visual styles in dropdowns, and expand advanced controls only when needed. Existing settings are preserved. All supported styles remain available.

## Install and update

**WowUp (recommended):** Select your Forever client, choose Get Addons → Install from URL, and enter `https://github.com/JoBonacc/RogueEnergySweep`. Enable auto-update if desired.

**Manual:** Download the latest `RogueEnergySweep-<version>-forever.zip` from [Releases](https://github.com/JoBonacc/RogueEnergySweep/releases) (not the source archive). Extract the `RogueEnergySweep` folder into your client's `Interface/AddOns/` directory. Replace the addon folder on updates, then reload. SavedVariables remain in your WTF folder.

Adapted from Rogue Energy Need by Vryllak and contributors (MIT; see LICENSE).

## Development

The addon is in `addon/RogueEnergySweep/`. Run `lua5.3 tests/compatibility.lua` and `lua5.3 tests/api_contracts.lua` for the mock compatibility/regression suite. GitHub Actions validates and packages releases. Mock tests do not establish live WoW rendering or taint safety.

