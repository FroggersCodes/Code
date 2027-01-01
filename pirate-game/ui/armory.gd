class_name Armory
extends Shop
## The smith. They sell you an axe, and let you use their anvil if you've got the right hammer.

signal chosen(recipe: Recipe) # you want to forge this

const ICON := 20.0
const MOST_ROWS := 330.0 # how tall the list can get before it scrolls
const ENOUGH := Color("a8e08a")
const SHORT := Color("f0a58a")

var _wares: Array[Gear] = []


func open(for_captain: Captain, wares: Array[Gear]) -> void:
	captain = for_captain
	_wares = wares
	show()
	refresh()
	%Recipes.get_parent().scroll_vertical = 0
	%Leave.grab_focus()


func refresh() -> void:
	super()
	_empty(%Wares)
	for gear in _wares:
		if gear.price > 0:
			var is_mine := gear in captain.gear
			_add_row(%Wares, gear.title, gear.note, [
				_button("Yours" if is_mine else "%d gold" % gear.price, not is_mine and captain.gold >= gear.price, _buy.bind(gear)),
			], Color.TRANSPARENT, gear.icon, 48.0)
	var has_hammer := Smithing.HAMMER in captain.gear
	%AtTheAnvil.text = "You've got the Forge Hammer, so the anvil's yours to use." if has_hammer else "Nobody can forge these without the Forge Hammer, and there's only the one.\nGranny Brine in Port Ember knows the story."
	var mine := Smithing.describe(captain.stuff)
	%Stuff.text = "In your bag: %s" % mine if mine != "" else "Your bag's empty. There's iron, brass and hardwood at the bottom of every chest."
	_empty(%Recipes)
	var possible := func(recipe: Recipe) -> bool: return recipe.can_make(captain.stuff) and not captain.has_made(recipe)
	for now: bool in [true, false]: # what you can make straight away comes first
		for recipe in Smithing.RECIPES:
			if possible.call(recipe) == now:
				%Recipes.add_child(_show_recipe(recipe, has_hammer))
	%RecipesFrame.custom_minimum_size.y = minf(%Recipes.get_combined_minimum_size().y, MOST_ROWS)


## A picture, the name, what it takes and a button.
func _show_recipe(recipe: Recipe, has_hammer: bool) -> HBoxContainer:
	var is_mine := captain.has_made(recipe)
	var row := HBoxContainer.new()
	row.tooltip_text = recipe.note()
	var picture := _picture(recipe.icon(), 48.0)
	if not is_mine:
		picture.modulate = Color(1.0, 1.0, 1.0, 0.75)
	row.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	var title := Label.new()
	title.text = recipe.title()
	words.add_child(title)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	if is_mine:
		line.add_child(_small(recipe.note(), FADED))
	else:
		for stuff in recipe.needs:
			var got: int = captain.stuff.get(stuff, 0)
			var part := _small("%s %d/%d  " % [stuff.title, mini(got, recipe.needs[stuff]), recipe.needs[stuff]], ENOUGH if got >= recipe.needs[stuff] else SHORT)
			part.tooltip_text = "You find it %s." % stuff.found
			part.mouse_filter = Control.MOUSE_FILTER_PASS
			line.add_child(_picture(stuff.icon, ICON))
			line.add_child(part)
	words.add_child(line)
	row.add_child(words)
	var button := _button("Yours" if is_mine else "Forge", has_hammer and not is_mine and recipe.can_make(captain.stuff), func() -> void:
		leave()
		chosen.emit(recipe))
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(button)
	return row


func _picture(texture: Texture2D, size_of_it: float) -> TextureRect:
	var frame := TextureRect.new()
	frame.texture = texture
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.custom_minimum_size = Vector2.ONE * size_of_it
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return frame


func _small(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", color)
	return label


func _buy(gear: Gear) -> void:
	captain.buy_gear(gear)
	_trade_done()
