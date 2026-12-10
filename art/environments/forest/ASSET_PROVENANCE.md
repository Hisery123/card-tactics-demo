# Forest Vertical Slice Asset Provenance

These assets were supplied locally by the project owner and normalized for the
Forest Battlefield Vertical Slice. Their external license terms were not present
in the supplied archives and must be recorded before commercial distribution.

| Runtime asset | Supplied source | Processing | License status |
| --- | --- | --- | --- |
| `env_forest_tree_a_lod0.glb` | `D:/art/asset/blender.glb`, mesh `Object_22` | Extracted one mesh, centered, ground pivot | Unverified |
| `env_forest_tree_b_lod0.glb` | `D:/art/asset/blender.glb`, mesh `Object_23` | Extracted one mesh, centered, ground pivot | Unverified |
| `env_forest_bush_a_lod0.glb` | `D:/art/asset/stylized_bush.glb` | Centered, ground pivot | Unverified |
| `env_forest_bush_b_lod0.glb` | `D:/art/asset/devongreen_stylized_plant.glb` | Centered, ground pivot | Unverified |
| `env_forest_rock_a_lod0.glb` | `D:/art/asset/stylized_rock_agustin_honnun.glb` | Corrected 100× scale error, centered, ground pivot | Unverified |
| `env_forest_rock_b_lod0.glb` | `D:/art/asset/stylized_rock.glb` | Centered, ground pivot | Unverified |

The generated GLBs are integration derivatives, not proof of ownership or a
replacement for the original license. Update this file with store URLs, authors,
license texts, attribution requirements, and purchase records before Production.

## 2026-12 update

- `env_forest_tree_a_lod0.glb` and `env_forest_tree_b_lod0.glb` do not contain trees: the extracted meshes
  (`Object_22`, `Object_23`) are clusters of small spheres. The wrapper scenes
  `scenes/environment/forest/trees/env_forest_tree_a/b.tscn` now instance the generated kit pines
  (`art/environments/kit/models/forest/pine_a/b.glb`) instead. The two GLBs are kept untouched but unused.
- `env_forest_rock_b_lod0.glb` is not centred on its origin; its wrapper scene recentres the visual.
- `tools/blender/environment/prepare_forest_vertical_slice_assets.py` needs the original source models under a
  local `D:\art\asset\` folder that is not in the repository, so it cannot be rerun in the cloud. The shipped
  GLBs are unaffected. New assets come from `tools/blender/environment/build_environment_kit.py`, which has no
  external inputs.
