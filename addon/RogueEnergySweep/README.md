# Rogue Energy Sweep

World of Warcraft: Forever · Interface 16001

## Getting started

Install the RogueEnergySweep folder under Interface/AddOns, then reload and type `/resweep`. Settings save immediately. Updating preserves your saved variables.

The Overview gives you three independent features:

- **Energy indicators:** progress on action buttons. Select a style and ready effect from dropdowns, choose color/opacity, and see the animated preview. Expand Choose abilities (all features) or Advanced customization for filters and detailed appearance.
- **Ability planning:** repeat cast pips, follow-up combinations such as Gouge > Backstab, and global reservations such as Kick. Add, edit or remove individual relationships. Automatic timing uses one Rogue GCD or a supported control window; override timing per relationship. Global reservations use a one-second window. Respect follow-up cooldowns is enabled by default. Available casts are energy estimates, not guarantees of combo points, range or other cast requirements. Expand Indicator appearance for shared pip settings and Advanced planning for timing and templates. Applying a template replaces local rules only.
- **Energy HUD:** choose Energy bar / gauge, Ability indicators or Available casts; select the layout and use Move HUD to drag it, then Lock HUD. All previous layouts remain selectable. Expand Choose HUD abilities and Advanced customization as needed.

Enable or disable the whole addon or combat-only behavior on Overview. All ready effects, layouts and saved settings are retained. Settings for a disabled feature are collapsed. The cast-count HUD can still access shared appearance when action-button planning is off.

## Native controller action bars

Forever's native gamepad bars are detected automatically when enabled. Direct spell slots on all four pageable modifier groups use the same energy and planning settings as keyboard bars. Rising and radial fills follow native square/circle masks; rectangular bars, perimeter and border effects retain their geometry. No input bindings are modified. ConsolePort, macros, flyouts and special targeting/pet/stance buttons are not part of this integration. Enable controller mode outside combat initially to preallocate its overlays. Check `/resweep diagnostics` for native controller discovery and errors.

## Troubleshooting

Open Help & troubleshooting from Overview for diagnostics, API recording, profiling, rescan, demo and legacy settings. Use `/resweep status` for status and `/resweep api cooldown` for the native Kick window diagnostic. Reports are session-local; review before copying. The legacy fallback remains available with `/resweep legacy`.

## Limits

Selected visuals are never silently replaced. One-shot effects and numerical cast counts require readable energy; protected energy normally prevents them from functioning live, even if simulated previews work. Use persistent native ready effects and pip-based counts instead. Missing native artwork, geometry or countdown support suppresses the affected visual and is reported in settings/diagnostics. Cooldown filtering fails closed.


The addon uses native curves and display widgets to handle protected values. Numeric energy, cooldown timing and in-combat regeneration may be restricted. Follow-up cooldowns use native gates, not reconstructed timers. Repeat and cast-count predictions use an assumed regeneration budget; temporary discounts and energy-generating transactions are not fully modeled. Third-party action bars are best effort. Unknown spell-rank families and inactive abilities may not be automatically discovered. Live-client testing is distinct from mocked regression tests.

Install updates from [GitHub Releases](https://github.com/JoBonacc/RogueEnergySweep/releases) or WowUp. WoW addons cannot query GitHub themselves.

Adapted from [Rogue Energy Need](https://www.curseforge.com/wow/addons/rogue-energy-need) by Vryllak / contributors (MIT; see LICENSE).
