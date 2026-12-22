# `VK_LAYER_KHRONOS_shader_object` AlphaToCoverageEnable Bug (AMD Radeon RX 580)

Tested on **Windows** only!

When binding two different shader pairs inside the **same command buffer** (`no_gfx_api` uses `VK_LAYER_KHRONOS_shader_object` on GPUs without native `VK_EXT_shader_object`), the second draw renders with a dithered/checkerboard pattern even though `alpha_to_coverage = false` is set.

https://github.com/KhronosGroup/Vulkan-ExtensionLayer/issues/527

| `ALPHA_TO_COVERAGE_BUG :: true` | `ALPHA_TO_COVERAGE_BUG :: false` |
|---|---|
| ![Bug](screenshots/bug.png) | ![Expected](screenshots/expected.png) |

## Environment

- **GPU:** AMD Radeon RX 580
- **Driver:** AMD proprietary `2.0.279` (`26.12.1`), Vulkan `1.3.260`
- **Vulkan SDK:** `1.4.370.0`