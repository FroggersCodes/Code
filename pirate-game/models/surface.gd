@tool
class_name Surface
## What things are made of. Each one is a picture in textures/surfaces.webp. To change how one
## looks, edit its pattern in textures/surfaces.gdshader and run textures/make_textures.gd.

enum {
	PLAIN, WOOD, PLANKS, MASONRY, ROCK, PLASTER,
	THATCH, TILES, SAIL, CLOTH, IRON, POLISHED,
	BARK, PALM_BARK, SKIN, BONE, ROPE, LEATHER,
	SAND, TURF, DIRT, COBBLES, HAIR, REEDS,
	WINDOW, GEM, # these two have no picture: the shader makes them
	PAINTED, # planks under a coat of paint
	FEATHERS, # rows of them, made by the shader from the picture of hair
	HORN, # smooth and a bit shiny, like fingernails
	CHARRED, # burnt planks that still glow in the gaps
	MAGMA, # rock with molten veins in it
	COINS, # a heap of them, made by the shader
}

## How many metres each picture covers, along the grain and across it.
const SIZES: Array[Vector2] = [
	Vector2(2.0, 2.0), Vector2(1.6, 0.8), Vector2(3.2, 1.7), Vector2(2.4, 2.4), Vector2(4.0, 4.0), Vector2(3.4, 3.4),
	Vector2(2.0, 2.4), Vector2(2.0, 2.0), Vector2(2.4, 2.4), Vector2(0.8, 0.8), Vector2(0.7, 0.7), Vector2(0.5, 0.5),
	Vector2(2.0, 1.6), Vector2(1.3, 1.0), Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(1.0, 1.0), Vector2(0.5, 0.5),
	Vector2(3.0, 3.0), Vector2(2.2, 2.2), Vector2(2.6, 2.6), Vector2(2.2, 2.2), Vector2(0.4, 0.3), Vector2(1.6, 1.2),
	Vector2(2.0, 2.0), Vector2(2.0, 2.0), Vector2(3.2, 1.7), Vector2(0.4, 0.4), Vector2(0.5, 0.5),
	Vector2(3.2, 1.7), Vector2(4.0, 4.0), Vector2(1.0, 1.0),
]

## These have a right way up, so their pictures stay level on walls. The rest follow the grain.
const UPRIGHT: Array[int] = [MASONRY, PLASTER, THATCH, TILES, COBBLES]
