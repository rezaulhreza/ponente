# Sources and licences

Anything not listed here was made for this project: the circuit, terrain, road, tunnels, bridges, village, walls, signs, tree and shrub geometry, shaders, physics, interface, and every sound (synthesised by `tools/audio.py`).

## Car

| Item | Source | Licence |
|---|---|---|
| Car in this repository, `assets/car/car.glb` | [CarConcept](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CarConcept), Khronos glTF Sample Assets. By Eric Chadwick, Darmstadt Graphics Group, from a CC0 model by Unity Fan. Changed here: trademarks removed, parts regrouped, light baked again | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Ferrari 458 Spider, **not included** | `ferrari.glb` from the [three.js examples](https://github.com/mrdoob/three.js/tree/dev/examples/models/gltf), credited there to vicent091036 | No redistribution licence could be confirmed, so the file is ignored by git. See the README to use a copy you have the right to use |

Ferrari and 458 are trademarks of Ferrari S.p.A. This project is not connected to or approved by Ferrari.

## Scanned materials, models and sky

All from [Poly Haven](https://polyhaven.com), licence [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Each item is at `https://polyhaven.com/a/<name>`.

- **Ground and rock textures:** `withered_grass`, `sparse_grass`, `forest_ground_04`, `rock_face_03`, `marble_cliff_03`, `coast_sand_01`, `sandy_gravel_02`
- **Road and building textures:** `asphalt_track`, `asphalt_02`, `yellow_stone_wall`, `concrete_layers_02`, `white_stucco`, `clay_roof_tiles_02`, `pine_bark`
- **Plants, rendered into the leaf sheet:** `island_tree_01`, `pine_sapling_small`, `fir_sapling`, `searsia_burchellii`, `searsia_lucida`, `othonna_cerarioides`, `wild_rooibos_bush`, `grass_medium_01`, `grass_medium_02`
- **Rocks, reduced in Blender:** `coast_rocks_05`, `boulder_01`, `namaqualand_boulder_03`, `namaqualand_cliff_02`, `rock_face_01`, `rock_face_02`
- **Sky:** `kloppenheim_06_puresky`

## Type and tools

| Item | Source | Licence |
|---|---|---|
| Barlow Condensed | [The Barlow Project Authors](https://github.com/jpt/barlow) | SIL Open Font License 1.1, `assets/fonts/OFL.txt` |
| Godot 4.7 | [godotengine.org](https://godotengine.org/license/) | MIT |
| `native/gdextension_interface.h` | Godot Engine contributors | MIT |

The Logitech wheel messages in `native/wheelforce.m` follow the public protocol behaviour documented by the Linux `hid-lg4ff` and `hid-logitech-hidpp` drivers. No driver code is copied.
