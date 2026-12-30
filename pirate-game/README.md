# Pirate Game

A first-person pirate game made entirely in Godot 4.7. Pick a village to spawn at, sail out
for treasure, trade what you find, and build up your ship. Skeletons sail the same sea.

Every model, sound and picture is made by code in this folder, so there's nothing else to
download.

## Play it

1. Open Godot, click Import, and choose `project.godot` in this folder.
2. Press F5.

| Key | What it does |
| --- | --- |
| W A S D | Walk. At the wheel, W and S work the sails, A and D steer |
| Mouse | Look around |
| Left click | Fire the cannons on the side you're looking at |
| E | Use things, talk to people, take or leave the wheel. Hold it to dig |
| Shift, Space | Run, jump |
| M | Map and scrolls |
| Esc or P | Pause and volume |

## What to do

- Buy a scroll from the map seller for 15 gold. It leads to a chest worth 100 to 150. You can
  carry three, and sell them back for 5.
- Follow the red X on the compass to the island, then read the scroll (M) to find the spot.
- Sell cargo to the traders. Each village pays 50% more for the few goods it's short of.
- Spend your gold at the shipwright: bigger ships, hull, sails, cannons, hold space and paint.
- Sink skeleton ships for chests and cursed skulls. Villages are safe water.
- If skeletons attack a merchant, sink them and the merchant pays you.
- Look around the islands. There's a temple, a volcano, a shipwreck, a stone circle and more.
- If your ship sinks you lose the cargo in it, and nothing else.

## Change things without code

Click these in Godot and look at the Inspector:

| What | Where |
| --- | --- |
| Each ship's speed, turning, hull and shape | `ship/sloop.tres`, `brig.tres`, `galleon.tres` |
| How long days last, how often it storms, sky colours | `main.tscn`, Weather node |
| Where skeletons patrol and what they sail | `main.tscn`, the patrols under SkeletonFleet |
| How much loot floats about | `main.tscn`, Flotsam node |
| How many merchants, villagers and animals there are | `main.tscn`: Merchants, Folk and Wildlife |
| Islands: size, height, trees, what's on them | `world/world.tscn` |
| What things sell for | the files in `loot/goods/` |

To use your own recording for a sound, save it over the WAV file with the same name in
`sounds/`. How loud each one is, and how far it carries, is in a table at the top of
`sounds/sounds.gd`.

## Where the code is

- `main.gd` runs the game: spawning, sailing, pressing E, sinking
- `world/` builds the islands, villages, sights and buried treasure
- `ship/` builds, steers and floats every ship, and thinks for the skeletons
- `sea/` has the waves, floating loot, skeleton patrols and merchants
- `combat/` has the cannons
- `people/` and `wildlife/` have everyone and everything that moves about
- `sky/` has the time of day, wind and storms
- `sounds/` makes the sounds and plays them
- `player/` is you: walking, swimming, and what you own
- `ui/` has the menus and the on-screen display
- `models/low_poly.gd` is what everything is drawn with

## Check that nothing broke

A bot plays the game and reports problems. It takes about two minutes:

```
godot --headless --path . --fixed-fps 30 --script tests/playtest.gd
```

Add `-- voyage`, or the name of any other test in that file, to run just one. It has its own
save file, so yours is safe.
