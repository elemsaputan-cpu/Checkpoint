# Asset and software licences — v1.1.0

| Asset | Where | Source | Licence |
|---|---|---|---|
| Human base mesh, morph targets, rig weights | `assets/human/human.bin` | MakeHuman / MPFB2 data, converted by `tools/build_human.py` | CC0 1.0 |
| Surface textures | `assets/textures/` (brick, concrete, metal, etc.) | Generated procedurally by `tools/build_assets.py` for this project | Original |
| Skin and eye textures | `assets/textures/skin_*.jpg`, `eye_*.jpg` | Painted by `tools/build_human.py`, using lip and nail masks and face geometry from MPFB2 data | CC0 1.0 source data, generated for this project |
| Mini-game card pictures | `assets/textures/card_*.jpg` | Rendered from this game by `tools/render_cards.gd` | Original (contains the CC0 human data above) |
| Music, ambience, alarms, siren, voices, effects | `assets/audio/*.ogg` | Synthesised by `tools/build_assets.py` for this project | Original |
| Icon, 3D props, vehicles, animals, buildings | code / `assets/` | Created for this project | Original |
| Interface font | built into the engine | Godot default font (Open Sans) | SIL Open Font License 1.1 |
| Game engine | export template | Godot 4.7.2 | MIT (includes third-party components listed in Godot's COPYRIGHT.txt: https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt) |

No paid or restricted asset packs, stock photos, recorded audio or third-party game content are used.
All names, agencies, places and diseases in the game are fictional.

MakeHuman data: https://github.com/makehumancommunity/mpfb2 (CC0 for the bundled assets).
