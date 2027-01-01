class_name LastWatch
extends Node3D
## The end of the story, on board the Kittiwake.

const WHERE := Vector3(80.0, 0.0, 820.0) # where she went down


func step() -> String:
	return "wait"


func place() -> Vector3:
	return WHERE
