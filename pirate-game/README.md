# Pirate Game

A first-person pirate game made entirely in Godot 4.7. You wake up in one of four villages,
sail out for treasure, fight the skeletons that guard it, and build up your ship.

Every model, sound and picture is made by code in this folder, so there's nothing else to
download.

## Play it

1. Open Godot, click Import, and choose `project.godot` in this folder.
2. Press F5.

| Key | What it does |
| --- | --- |
| W A S D | Walk. At the wheel, W and S work the sails, A and D steer |
| Mouse | Look around |
| Left click | Swing or shoot what you're holding. At the wheel, fire the cannons on that side |
| Right click | Block. Do it just before a skeleton hits you to knock it off balance |
| Q | Hold it and move the mouse to choose an item. Tap it to swap back to the last one |
| 1 to 7, scroll wheel | Choose an item without opening the wheel |
| E | Use things, talk to people, take or leave the wheel. Hold it to dig |
| R | Mend your ship |
| Shift, Space | Run, jump |
| M | Map and scrolls |
| Esc or P | Pause, volume and graphics |

If it runs slowly, turn the graphics down in the pause menu.

## What to do

- Buy a scroll from the map seller for 15 gold. You can carry three, and sell them back for 5.
- Follow the red X on the compass to the island, then read the scroll (M) to find the spot.
- Dig, and skeletons climb out to stop you. The skulls on the scroll say how bad it'll be.
- Buy weapons from the smith: an axe, a pistol and a blunderbuss.
- Stock up on cannonballs, wood for the hull and cloth for the sails. Traders sell them, and
  they're lying about on the islands. The axe cuts wood from trees.
- Sell cargo to the traders. Each village pays 50% more for the few goods it's short of.
- Spend your gold at the shipwright: bigger ships, hull, sails, cannons, hold space and paint.
- Sink the black skeleton ships for chests and cursed skulls. Villages are safe water.
- If skeletons attack a merchant, sink them and the merchant pays you.
- Look around the islands. There's a temple, a volcano, a shipwreck, a stone circle and more.
- If your ship sinks you lose the cargo in it. If skeletons knock you out you lose a tenth of
  your gold, and never more than 50.

## Play with friends

Up to four captains can sail the same sea, and each of you has a ship of your own. You all need the
same version of the game.

1. One of you clicks Play with friends on the first screen or in the pause menu, then Start a game
   for friends. That's the host.
2. On the same Wi-Fi, the others open that page too, and your game shows up on it. Click Join. If it
   isn't there, type in the four words that the host can see, like "anchor pearl otter raven".
3. If you live in different homes, the host clicks Ask my router, and sends the others the second
   set of words it gives them.

Your friends don't need Godot. To make them a Windows version of the game:

1. In Godot, click Project, then Export.
2. The first time, click Manage Export Templates at the bottom, then Download and Install. It's big,
   but you only have to do it once.
3. Pick Windows, click Export Project, give it a name and save it.
4. Send them that one file. Windows will warn them about it, because it doesn't know who made it. They
   click More info, then Run anyway.

Make a new one whenever you change the game, so that you all have the same version.

If nobody can join:

- Windows asks if Godot, or the game, may use your network the first time you host. Say yes. If you
  said no, search for "Allow an app through Windows Firewall" and tick it there.
- Some routers don't let games in from outside. A free app like Tailscale gets around that: you all
  install it and join the same network, and then Ask my router gives the host a code that works for
  everyone on it.
- Only send the words to people you know. They're your address on the internet, written in a way
  that's easier to read out.

How it works:

- The sea is shared: skeleton ships, merchants, storms and the time of day are the same for everyone.
  It all runs on the host's computer. If the host leaves, you sail on alone.
- Your gold, gear, cargo, scrolls and save are your own. Treasure and floating loot pay each of you,
  so there's nothing to fight over.
- You can walk onto a friend's ship, steer her, fire her cannons and mend her.
- Skeletons come in bigger groups and are harder to beat when there are more of you.
- If you're knocked out, a friend can help you up. They stand next to you and hold E.
- In the dungeon, whoever knocks on the iron door leads the way, and the others can follow them in.
  If you're late you can squeeze through the bars into a fight. When the leader comes out, so does
  everyone else, with everything you've found.

To try it by yourself, open the game twice. In Godot, click Debug, then Customize Run Instances, turn
on Enable Multiple Instances and set the number to 2. The second window keeps its own save.

## The dungeon in Mount Cinder

The big volcano has a dungeon in it, and it's a different one every time you go in: the map, the
fights, the traps, the puzzles, the powers on offer and the boss are all drawn again.

- After dark a burning ship, The Everburning, sails round Mount Cinder. Sink her and take the
  Ember Scroll from the chest she leaves behind.
- Follow the trail up from the beach and knock on the iron door. The scroll is used up when you
  bring something back out.
- What you find isn't yours until you're out. Leave whenever you like by the way you came in, or by
  the lift behind the boss. If you're knocked out in there you lose what you'd found, but you keep
  the scroll.
- Every trip has an omen that changes the rules, like the lamps being out or a ghost following you.
- There are two shrines on the way down. Each one offers three powers, and you can only take one.
  They wear off when you leave.
- Side rooms are optional. The vault needs a key, and the skulls on the map (M) say how bad a room is.
- There are three bosses, and each one leaves a weapon you can't get anywhere else.

## Threat levels

| Skulls | Waves | What's in the chest | How often |
| --- | --- | --- | --- |
| 1 | 1 | 100 to 150 gold | 52% |
| 2 | 2 | 180 to 250 gold and a pearl | 26% |
| 3 | 3 | 320 to 450 gold and 2 rubies | 13% |
| 4 | 4 | 600 to 850 gold, 2 rubies and an idol | 6.5% |
| 5 | 5, with a captain | 1500 to 2200 gold, 3 idols and a sword you can't buy | 2.5% |

Your very first scroll is always a 1. To try a 5 after that, open `combat/threats/level_5.tres`,
set Chance to 100000 and buy another scroll. Remember to put it back to 2.5.

## Change things without code

Click these in Godot and look at the Inspector:

| What | Where |
| --- | --- |
| Threat levels: the waves, the rewards and how rare each one is | the files in `combat/threats/` |
| Skeletons that guard treasure: health, speed, weapons | the files in `combat/foes/` |
| Weapons: damage, speed, price | the files in `combat/gear/` |
| The dungeon's powers and omens | the files in `dungeon/brands/` and `dungeon/omens/` |
| Where the dungeon is, and what opens it | `dungeon/delves/mount_cinder.tres` |
| Cannonballs, wood and cloth: price, how many you get and can carry | the files in `loot/supplies/` |
| What things sell for | the files in `loot/goods/` |
| Each ship's speed, turning, hull and shape | `ship/sloop.tres`, `brig.tres`, `galleon.tres` |
| How long days last, how often it storms, sky colours | `main.tscn`, Weather node |
| Where skeletons patrol and what they sail | `main.tscn`, the patrols under SkeletonFleet |
| How much loot floats about | `main.tscn`, Flotsam node |
| How many merchants, villagers and animals there are | `main.tscn`: Merchants, Folk and Wildlife |
| Islands: size, height, trees, what's on them | `world/world.tscn` |

To use your own recording for a sound, save it over the WAV file with the same name in
`sounds/`. How loud each one is, and how far it carries, is in a table at the top of
`sounds/sounds.gd`.

## Where the code is

- `main.gd` runs the game: spawning, sailing, pressing E, sinking
- `world/` builds the islands, sights and buried treasure
- `world/villages/` has a file for each village, so they can all be different
- `ship/` builds, steers, floats and mends every ship, and thinks for the skeletons
- `sea/` has the waves, floating loot, skeleton patrols and merchants
- `combat/` has the cannons, your weapons, and the skeletons that climb out when you dig
- `friends/` has everything to do with playing together. `party.gd` looks after who's here, and the
  `shared_` files keep the sea, the fights, the digging and the dungeon the same for everyone
- `dungeon/` has the dungeon. `plan/` draws a new map from a random number, `cave.gd` carves it out
  of the rock, `rooms/` has a file for each kind of room, and `traps/` has the traps
- `loot/` has everything you can pick up, buy or sell
- `people/` and `wildlife/` have everyone and everything that moves about
- `sky/` has the time of day, wind and storms
- `sounds/` makes the sounds and plays them
- `player/` is you: walking, swimming, and what you own
- `ui/` has the menus, the item wheel and the on-screen display
- `models/mesh_maker.gd` is what every model is built with: boxes, tubes, curved sheets and so on
- `models/surface.gd` lists what things can be made of, like wood, stone or cloth
- `textures/` makes those materials, and the pictures of items

## Check that nothing broke

A bot plays the game and reports problems. It takes a few minutes:

```
godot --headless --path . --fixed-fps 30 --script tests/playtest.gd
```

Add `-- voyage`, or the name of any other test in that file, to run just one. It has its own
save file, so yours is safe.

This one opens the game two or three times and has the copies play together:

```
godot --headless --path . --script tests/friends.gd
```

Another bot plays whole dungeons, to see how hard they are. `seeds` picks the maps, and `skill`
goes from 0 to 1:

```
godot --headless --path . --fixed-fps 30 --script tests/delver.gd -- seeds=1,2,3 gear=axe,pistol skill=0.7
```
