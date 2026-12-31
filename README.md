# Ponente

A driving game for one car and one road. A 4.6 km coastal circuit at golden hour, with timed laps or free driving. Built in Godot 4.7 for Apple silicon Macs, with a DualSense controller, a racing wheel or a keyboard.

## Play

1. Install [Godot 4.7](https://godotengine.org/download/macos/).
2. Clone this repository and open the folder in Godot. The first import takes a few minutes.
3. Press Play.

To build an app, install the macOS export template in Godot and run `tools/package.sh`. The result is `export/Ponente.app`.

## Controls

| Action | DualSense | Keyboard |
|---|---|---|
| Accelerate / brake | R2 / L2 | W / S or arrows |
| Steer | Left stick | A / D or arrows |
| Look around / behind | Right stick / R3 | B |
| Gear up / down | R1 / L1 | E / Q |
| Handbrake | Cross | Space |
| Camera | Circle | C |
| Return to road | Triangle | R |
| Restart lap | Create | Backspace |
| Pause | Options | Esc |

Every control can be changed under **Controls**. In the automatic gearbox, hold the brake at a standstill to reverse.

## Racing wheels

Steering, pedals, paddles and H-pattern shifters work with any wheel that macOS reports as a game device. Separate pedals and shifters can be used together. Run **Controls > your wheel > Calibrate** once, because pedal order differs between models. The game applies no steering help with a wheel.

Godot cannot send forces to a wheel on macOS, so the game includes a small native add-on (`native/wheelforce.m`):

| Wheel | Force feedback |
|---|---|
| Logitech G25, G27, G29, Driving Force GT, G923 for PlayStation | Written for the classic Logitech protocol, up to 900° |
| Logitech G920, G923 for Xbox | Written for HID++, up to 900° |
| Wheels with their own macOS force driver | Through Apple's ForceFeedback framework |
| Other wheels, including Thrustmaster, Fanatec and Moza | None. Steering and pedals only |

**Force feedback has not been tested on a physical wheel.** Start with a low strength. If the wheel pulls away from centre, turn on **Reverse force**. The wheel page in the game shows what the add-on found.

## The car

The repository includes a concept car with a free licence. The game also supports a Ferrari 458 Spider with its own handling, gauges and cockpit, but that model is not included because its redistribution licence could not be confirmed. If you have the right to use a copy:

1. Save the model as `local/f458/source.glb`.
2. Run `tools/blender/car_f458.py`, then `tools/blender/car_f458_smooth.py`, with Blender.
3. Open the project again. The game uses the 458 when `assets/car/f458/car.glb` exists.

Its performance figures are set by hand to feel right. They are not manufacturer data.

## Inside

| Path | Content |
|---|---|
| `src/` | Game code: car physics, input, cameras, effects, sound, menus |
| `shaders/` | Lighting, terrain, road, foliage, sea, car paint |
| `tools/` | Scripts that generate the circuit, meshes, textures and sounds |
| `art/` | Editable Blender files |
| `native/` | Wheel and trigger add-on, built with `native/build.sh` |

Tests run without a window. Use `input`, `crash` or `lap`:

```bash
PONENTE_TEST=1 godot --headless --fixed-fps 120 --path . res://tools/rules_test.tscn -- lap
```

Sources and licences for every asset are in [CREDITS.md](CREDITS.md).
