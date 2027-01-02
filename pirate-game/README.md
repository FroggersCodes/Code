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
| Left click | Swing or shoot what you're holding. At a cannon, fire it. At the wheel, your crew fires the cannons on that side. In a scene, go to the next line |
| Right click | Block. Do it just before a skeleton hits you to knock it off balance |
| Q | Hold it and move the mouse to choose an item. Tap it to swap back to the last one |
| 1 to 9, scroll wheel | Choose an item without opening the wheel |
| E | Use things, talk to people, pick treasure up and put it down, climb ladders, take or leave the wheel or a cannon. Hold it to dig, to nail up a hole, or to skip a scene |
| R | Have somebody in your crew mend the ship |
| Shift, Space | Run, jump. Space also lets go of a ladder |
| M | Map and scrolls |
| J | The captain's log: your quests, and the pages you've found |
| Esc or P | Pause, volume and graphics |

The first time you play, somebody called Mags shows you how everything works, and helps you dig up
your first chest.

If it runs slowly, turn the graphics down in the pause menu.

To get on your ship, walk up the gangplank at a pier, or swim to the ladder on her side and climb it.
To get off, walk down the plank, climb down the ladder, or just jump over the railing.

## The story

Your captain, Josephine Bell, disappeared ten months ago with her whole ship. All you've got is her
log, and most of the pages are torn out. Press J to read it, and to choose which quest your compass
points to. There's somebody to talk to in every village, and a page to find behind each of them.

The log leads you to the totems. There are five, and your ship has five empty places on the railing,
right above the shelves. Nobody knows what they're for. The first two are in the game:

- Each dungeon has a totem in its hoard, with three faces on it, one for each boss. When you beat a
  boss its face wakes up, and when all three are awake you can carry the totem out and put it on your
  railing.
- The scroll or the key that opens a dungeon keeps working for as long as there's somebody in there
  you haven't beaten. There's always somebody new at the bottom.
- You can't sell a totem, and you don't lose it if your ship sinks.

Every word of the story is in `story/words.txt`. Open it in any text editor and write over whatever
you like: what people say, the pages of the log, the quests. You can also choose what they do with
their hands while they say it. The top of the file explains how.

## Voices

Anybody in the story can be played by a real actor. Lines that nobody's recorded just have words on the
screen, so you can add them a few at a time.

1. Open `voices/voice_desk.tscn` and press F6. It writes a script for every actor in `voices/scripts/`.
   Every line in there has a number.
2. Give everybody their script. It tells them who they are, what's going on, and how to record it.
3. Put what they send you in their character's folder, like `voices/mags/mags_014.wav`. The name can be
   anything with the right number in it. WAV, MP3 and OGG all work.
4. Press F6 on the voice desk again. It counts what you've got, and it tells you if a file's too quiet,
   too loud, empty, or if it belongs to a line that's changed.

The game cuts off the silence, makes everybody equally loud, moves their mouths and brings up the words
as they say them. You don't have to do any of that yourself.

Finish the writing before you record it. If you change a line, its recording stops playing, because it
gets a new number. Commas and capitals don't count. Some lines have a name in them that depends on the
village you start in, and the script asks for all of those.

What the villagers say when you walk past isn't in the scripts. Neither are the log and the quests.

## Your crew

You start with a sloop and nobody on her. Until you've got a crew:

- Walk up to a cannon and press E to take it. The ring on the water is where the ball lands. Left click
  fires, and then it takes a while to load.
- Water comes in through holes in the deck. Stand over one and hold E to nail a plank on it.

People join you in the villages. Each one can fire one cannon while you steer, or mend the ship when
you press R, and each one is good at something:

| Who | Where | What changes |
| --- | --- | --- |
| Mags Tarrow | The village where you wake up | You haul more out of anything that's floating |
| Dunstan Cobb | Saltwick | Cannons load faster |
| Sal Whitlock | Gannet Cove | The ship's faster |
| Tobias Rusk | Port Ember | Mends the ship faster than anybody |
| Edda | Heron's Rest | You heal faster on board |
| A very polite visitor | Out at sea at night, once you've forged something | Ask him about it. He needs something first |

There's room for 2 on the sloop, 4 on the brig and 5 on the galleon. The visitor doesn't need a bunk.
Go up to any of them on deck and press E for a chat.

## What to do

- Buy a scroll from the map seller for 15 gold. You can carry three, and sell them back for 5.
- Follow the red X on the compass to the island, then read the scroll (M) to find the spot.
- Dig, and skeletons climb out to stop you. The skulls on the scroll say how bad it'll be.
- Chests, idols and everything else that isn't loose gold has to be carried. Pick it up with E, take
  it to your ship and put it on the shelves, then sell it to the trader in any village. You can't
  fight with your arms full: click or press Q to drop it. The small ship has room for 6 things on her
  shelves, the brig for 12 and the galleon for 18.
- Chests have iron, brass and hardwood in them too. That's what you forge guns from.
- The smith sells an axe. Every other weapon you have to forge, win or find.
- Stock up on cannonballs, wood for the hull and cloth for the sails. Traders sell them, and
  they're lying about on the islands. The axe cuts wood from trees.
- Sell cargo to the traders. Each village pays 50% more for the few goods it's short of.
- Spend your gold at the shipwright: bigger ships, hull, sails, cannons, hold space and paint.
- Sink the black skeleton ships. What they were carrying floats, and your crew pulls it out if you
  sail right up to it. Villages are safe water.
- If skeletons attack a merchant, sink them and the merchant pays you.
- Look around the islands. There's a temple, a volcano, a shipwreck, a stone circle and more.
- If your ship sinks you lose the cargo in it, and what was on your shelves floats where she went
  down. It's marked on the compass, so you can go back for it. If skeletons knock you out you lose a tenth of
  your gold, and never more than 50.

## The forge hammer

Guns only come from forging, and you can only forge with the forge hammer. The game leads you to it:

1. Talk to Granny Brine in Port Ember. She tells you a riddle about a burning ship.
2. Work out where that ship comes up, and when. Sink her, and take the Ember Scroll from the chest
   she leaves behind.
3. The scroll opens the iron door in Mount Cinder. The Forgemaster is in there, and he has the hammer.
4. Take it to the smith in any village and choose something to make. Then hit the metal while it's hot.

| What you need | Where it comes from |
| --- | --- |
| Iron, brass, hardwood | Every treasure chest. The more gold in it, the more you find |
| Cinder steel, heartfire | The dungeon in Mount Cinder. Heartfire comes from the boss |
| Black coral, moonpearls | The Drowned Court. Moonpearls come from the boss |

With iron, brass and hardwood you can make a pistol, a pike, a blunderbuss and a musket. The better
weapons need something from a dungeon as well. Nothing is used up until you've finished.

## Sunken treasure and the Key of the Drowned

Every few minutes that you're sailing, an old wreck comes up from the bottom near you. The water
boils first, and then she's on your compass. Swim to her low side and climb on. She goes back down
after four minutes.

You don't have to wait for one. Once you've used the forge hammer, sail at night and listen. Somebody
will knock on your hull, and he knows where the pieces are: steer wherever he's pointing. His teeth
chatter faster as you get closer.

There's a drowned chest on deck, and her captain is holding a piece of an old key. Find three pieces
and take them to any smith. With the forge hammer you can make them into the Key of the Drowned,
which opens the king's well on Crown Reef, far out west.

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
- Your gold, gear, cargo, scrolls and save are your own.
- There's one of every treasure chest, and any of you can carry it, onto any of your ships. When one
  of you sells it, everybody who's playing gets the full price, so there's nothing to fight over.
- Materials and pieces of the key are for everyone who's there.
- You can walk onto a friend's ship, steer her, fire her cannons and mend her.
- Skeletons come in bigger groups and are harder to beat when there are more of you.
- If you're knocked out, a friend can help you up. They stand next to you and hold E.
- In a dungeon, whoever opens the door leads the way, and the others can follow them in.
  If you're late you can squeeze through the bars into a fight. When the leader comes out, so does
  everyone else, with everything you've found.

To try it by yourself, open the game twice. In Godot, click Debug, then Customize Run Instances, turn
on Enable Multiple Instances and set the number to 2. The second window keeps its own save.

## The dungeons

There are two, and they're different every time you go in: the map, the fights, the traps, the
puzzles, the powers on offer and the boss are all drawn again.

Mount Cinder is the big volcano. At midnight a burning ship, The Everburning, comes up out of the sea
next to it. Sink her for the Ember Scroll, follow the trail up from the beach and knock on the iron
door.

The Drowned Court is under Crown Reef: a city of coral at the bottom of the sea. Turn the Key of the
Drowned in the big shell and jump into the whirlpool. You can breathe down there. You walk slower,
but you jump much higher and come down slowly.

- The scroll or the key is used up when you bring something back out, unless you've just beaten a boss
  for the first time and the dungeon isn't finished with you: see The story.
- What you find isn't yours until you're out. Leave whenever you like by the way you came in, or by
  the lift behind the boss. If you're knocked out in there you lose what you'd found, but you keep
  the scroll or the key.
- Every trip has an omen that changes the rules, like the lamps being out or a ghost following you.
- There are two shrines on the way down. Each one offers three powers, and you can only take one.
  They wear off when you leave.
- Side rooms are optional. The vault needs a key, and the skulls on the map (M) say how bad a room is.
- The hoard at the end is yours to carry out. Gold goes straight into your purse, but chests and idols
  have to go to your ship.
- Each dungeon has three bosses, and a totem that belongs to all three. They leave weapons, or something to forge one with, that you can't
  get anywhere else.

## Threat levels

| Skulls | Waves | What's in the chest | How often |
| --- | --- | --- | --- |
| 1 | 1 | 100 to 150 gold | 52% |
| 2 | 2 | 180 to 250 gold and a pearl | 26% |
| 3 | 3 | 320 to 450 gold and 2 rubies | 13% |
| 4 | 4 | 600 to 850 gold, 2 rubies and an idol | 6.5% |
| 5 | 5, with a captain | 1500 to 2200 gold, 2 rubies, 2 idols and a sword you can't get anywhere else | 2.5% |

The gold is what the chest sells for. There's iron, brass and hardwood in every one of them as well.

Your very first scroll is always a 1. To try a 5 after that, open `combat/threats/level_5.tres`,
set Chance to 100000 and buy another scroll. Remember to put it back to 2.5.

## Change things without code

Click these in Godot and look at the Inspector:

| What | Where |
| --- | --- |
| The story: what people say, the log, the quests | `story/words.txt` |
| Threat levels: the waves, the rewards and how rare each one is | the files in `combat/threats/` |
| Your crew: what they look like and what they're good at | `people/shipmate.gd` |
| Skeletons that guard treasure: health, speed, weapons | the files in `combat/foes/` |
| Weapons: damage, speed, price | the files in `combat/gear/` |
| What you can forge, and what it takes | the files in `forge/recipes/` |
| The dungeons' powers and omens | the files in `dungeon/brands/` and `dungeon/omens/` |
| Where the dungeons are, what opens them, and their totems | the files in `dungeon/delves/` |
| Cannonballs, wood and cloth: price, how many you get and can carry | the files in `loot/supplies/` |
| What things sell for | the files in `loot/goods/` |
| Each ship's speed, turning, hull and shape | `ship/sloop.tres`, `brig.tres`, `galleon.tres` |
| How long days last, how often it storms, sky colours | `main.tscn`, Weather node |
| Where skeletons patrol and what they sail | `main.tscn`, the patrols under SkeletonFleet |
| How often sunken treasure comes up | the top of `sea/sunken_fleet.gd` |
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
- `forge/` has the materials, the recipes and the anvil
- `story/words.txt` is the writing, and `quests/` has what has to happen before you get to read it.
  `opening.gd` is the first half hour, and `doorman.gd` is the visitor
- `voices/` has the recordings, and the number of every line. `voice_desk.gd` writes the scripts
- `ui/cutscene.gd` films people talking, and `story/` has the old tales that they act out
- `dungeon/` has both dungeons. `plan/` draws a new map from a random number, `cave.gd` carves it out
  of the rock, `rooms/` has a file for each kind of room, and `traps/` has the traps
- `loot/` has everything you can pick up, carry, buy or sell. `totem_maker.gd` carves the totems, and
  `totems.gd` lists them in the order they stand on the railing. Add the next three there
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

Add `delve=drowned_court` to send it to the bottom of the sea.
