class_name Gossip
## What people say. It's all in story/words.txt, under [gossip].


static func hello(weather: Weather) -> String:
	if weather.storm > 0.25:
		return Tale.lines("gossip.storm").pick_random()
	if weather.hour > 18.0:
		return Tale.lines("gossip.late").pick_random()
	if weather.hour < 11.0 and randf() < 0.5:
		return Tale.lines("gossip.morning").pick_random()
	return Tale.lines("gossip.hello").pick_random()


static func about(village: Village, weather: Weather) -> String:
	var luck := randf()
	if weather.is_storm_near() and luck < 0.5:
		return Tale.lines("gossip.storm_coming").pick_random()
	if village.wants and luck > 0.75:
		return Tale.line("gossip.short_of", {"good": village.wants.pick_random().display_name.to_lower()})
	return Tale.lines("gossip").pick_random()
