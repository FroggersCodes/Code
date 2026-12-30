# Pirate Game

A first-person pirate survival game, made entirely in Godot 4.7. Pick and paint a ship, take
the wheel, and stay afloat as long as you can while the hull leaks faster and the storm builds.

## Play it

1. Open Godot, click Import, and choose `project.godot` in this folder.
2. Press F5.

| Key | What it does |
| --- | --- |
| W / S | Let the sails out / roll them up |
| A / D | Steer |
| Mouse | Look around |
| Esc | Pause |

Green light marks planks, which patch your hull. Gold light marks treasure.

## Change things without code

Everything here is in the Inspector:

- Ship speed, turning, hull and shape: click `ship/sloop.tres`, `ship/brig.tres` or `ship/galleon.tres`
- Leak speed, storm length and rock damage: open `main.tscn` and click the Main node
- How much loot and how many rocks: `main.tscn`, Spawner node
- Sky, sea and light colours for calm and storm: `main.tscn`, Weather node
- Paint and sail colours: open `ui/shipyard.tscn` and click the Shipyard node
- What a chest or a bundle of planks gives you: open `loot/chest.tscn` or `loot/planks.tscn`

## Where the code is

- `main.gd` runs the rounds: shipyard, sailing, sinking
- `ship/` steers, floats and builds the ship
- `sea/` has the waves, rocks, weather, and what spawns around you
- `ui/` has the menus and the on-screen display

## Check that nothing broke

A bot plays full rounds with all three ships and reports problems:

```
godot --headless --path . --fixed-fps 30 --script tests/playtest.gd
```
