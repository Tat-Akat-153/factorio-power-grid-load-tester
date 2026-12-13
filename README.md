# Power Grid Load Tester / 电网测压负载柜

A Factorio **2.1** mod that adds a programmable resistive load for testing electric networks.  
适用于 Factorio **2.1** 的可编程电网负载模组。

[Download the latest release](../../releases/latest) · [Report an issue](../../issues)

## Features / 功能

- **One purpose only:** consumes electricity; no generation, pollution, recipe, fluid, item or other output.
- **Wide range:** **0 W–1 TW per machine**, with no hidden idle drain at 0 W.
- **Precise input:** `500 W`, `121 MW`, `1.21 GW`, `0.5 TW`, and other decimal/unit combinations; press Enter to apply.
- **Logarithmic slider:** fine control from 1 W through 1 TW, plus Stop and Full Load.
- **Eight presets:** 0, 1 MW, 10 MW, 100 MW, 1 GW, 10 GW, 100 GW and 1 TW.
- **Live information:** current demand, connection state, brownout state, network capacity and satisfaction.
- **Per-machine persistence:** save/load, native entity copy/paste, blueprints, ghosts, robots and cloning.
- **Multiplayer-aware:** modifications use the player's electric-energy permission.
- **Original procedural art:** item/technology icons, metallic cabinet, copper busbars, dual fans, animated displays, current pulses, additive glow, shadow and wreckage.
- **English and Simplified Chinese localization.**

每台 **0 W–1 TW**；0 W 时没有额外待机耗电。支持带单位精确输入、对数滑条、快捷档位、电网状态、原生复制粘贴、蓝图独立功率、机器人建造、克隆与存档恢复。不发电、不污染、无配方、无流体、无任何物品产出，并包含原创代码绘制的动画贴图。

## Use / 使用方法

1. Research **Grid load testing** after electricity distribution 1, advanced circuits and electric engines.
2. Craft the **Power Grid Load Tester** (2×2) and connect it to the electric network.
3. Open its GUI and enter a target power, use the slider, or choose a preset.
4. Use the normal Factorio copy/paste entity controls to copy settings between machines.

研究“电网负载测试”后制造并接入电网。打开机器界面输入功率、拖动滑条或选择预设即可。

### Input examples / 输入示例

| Input | Result |
|---|---:|
| `0` | 0 W |
| `1 W` | 1 W |
| `500W` | 500 W |
| `2.5 kW` | 2,500 W |
| `121 MW` | 121,000,000 W |
| `1.21GW` | 1,210,000,000 W |
| `0.5 TW` | 500,000,000,000 W |

Bare nonzero numbers are rejected to avoid ambiguous units. Values below 0 or above 1 TW are clamped.  
非零裸数字会被拒绝，以免误解单位；超出范围的值会限制到最近边界。

## Crafting / 配方

- 12 × steel plate
- 8 × advanced circuit
- 16 × copper cable
- 2 × electric engine unit
- 5 seconds crafting time

Mining returns the machine. No productivity modules or recipes are involved.

## Installation / 安装

### From a release / 从发布包安装

Download `power-grid-load-tester_1.0.0.zip` from [Releases](../../releases) and place it in the Factorio `mods` directory. Do not unzip it.  
将发布页的 zip 放入 Factorio 的 `mods` 目录，不要解压。

### From source / 从源码安装

The repository root is the mod directory. It must be installed as a folder named `power-grid-load-tester` or packed as `power-grid-load-tester_<version>.zip` containing a top-level `power-grid-load-tester_<version>/` directory.

## Compatibility / 兼容性

- Factorio **2.1** (`factorio_version = "2.1"`), tested with **2.1.25** headless.
- Base game only; Space Age and quality are optional, not required.
- No startup settings and no changes to other entities or technologies except its own unlock.
- Remote interface: `power_grid_load_tester` with `get_power(unit_number)`, `set_power(unit_number, watts)`, `parse_power(text)`, `format_power(watts)` and `max_power()`.

## Development / 开发

Regenerate all PNG artwork deterministically:

```sh
python3 tools/render_graphics.py
```

The renderer requires Pillow only. Generated artwork is included, so players do not need Python.

The `tests/` directory contains the integration test source used with a Factorio test scenario. Test files and artwork tools are excluded from release packages.

## License / 许可

Code and original generated artwork are released under the MIT License. See [LICENSE](LICENSE).  
Audio cues reference base-game sounds and are not bundled with this mod.

## Author / 作者

Tat-Akat-153
