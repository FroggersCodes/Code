class_name Battle
extends Node3D
## Fires cannons, and looks after every cannonball until it hits something.

signal fired(where: Vector3)
## A cannon on a ship this computer looks after has gone off. `muzzle` is measured in the ship's own space.
signal launched(ship: Ship, muzzle: Vector3, velocity: Vector3, damage: float)
signal splashed(where: Vector3)
signal hit(ship: Ship, where: Vector3, shooter: Ship)
signal ripped(ship: Ship, where: Vector3) # a ball went through a sail

const SPEED := 62.0 # metres per second
const GRAVITY := 9.8
const RANGE := 150.0
const RIPPLE := 0.12 # seconds between one cannon and the next


class Shot: # a cannon that's about to fire
	var ship: Ship
	var muzzle := Vector3.ZERO
	var target := Vector3.ZERO
	var target_velocity := Vector3.ZERO
	var damage := 0.0
	var spread := 0.0
	var wait := 0.0


class Ball:
	var node: Node3D
	var velocity := Vector3.ZERO
	var shooter: Ship
	var damage := 0.0
	var through: Array[Ship] = [] # whose sails it's been through


## Asks whether this computer gets to say what a ball from one ship does to another.
var decides := func(_shooter: Ship, _target: Ship) -> bool: return true

## Where a ball would come down if you fired it now.
class Forecast:
	var path := PackedVector3Array()
	var on_target := false # it'd hit an enemy, if they carry on the way they're going


var targets: Array[PracticeBarrel] = [] # things to practise on
var _shots: Array[Shot] = []
var _world: World
var _ocean: Ocean
var _balls: Array[Ball] = []
var _ball_mesh: ArrayMesh


func _ready() -> void:
	var shape := MeshMaker.new()
	shape.use(Surface.IRON, Color("33363b")).ball(Vector3.ZERO, Vector3.ONE * 0.42, 14)
	_ball_mesh = shape.build()


## Fires the cannons on one side of a ship: 1 is the right side, -1 the left. The crew aims
## ahead of a moving target. `spread` is how badly they aim, in radians. `which` is the numbers of
## the cannons to fire, and leaving it out means all of them.
func broadside(ship: Ship, side: float, target: Vector3, target_velocity: Vector3, damage: float, spread: float, which: Array[int] = []) -> void:
	var order := which.duplicate()
	if order.is_empty():
		order.assign(range(ship.model.muzzles.size()))
	order.shuffle()
	for i in order.size():
		var shot := Shot.new()
		shot.ship = ship
		shot.muzzle = ship.model.muzzles[order[i]] * Vector3(side, 1.0, 1.0)
		shot.target = target
		shot.target_velocity = target_velocity
		shot.damage = damage
		shot.spread = spread
		shot.wait = i * RIPPLE * randf_range(0.8, 1.2)
		_shots.append(shot)


## Fires a cannon that somebody has aimed for themselves. It goes exactly the way it's pointing.
func shoot(ship: Ship, muzzle: Vector3, velocity: Vector3, damage: float) -> void:
	launch(ship, muzzle, velocity, damage)
	launched.emit(ship, muzzle, velocity, damage)


## Follows a ball that hasn't been fired yet. It doesn't know which way anybody's about to turn.
func foresee(from: Vector3, velocity: Vector3, enemies: Array[Ship]) -> Forecast:
	const STEP := 0.04
	var ahead := Forecast.new()
	var where := from
	var time := 0.0
	while _ocean and time < 8.0:
		ahead.path.append(where)
		velocity.y -= GRAVITY * STEP
		where += velocity * STEP
		time += STEP
		for enemy in enemies:
			if enemy.is_hit_by(where - enemy.velocity() * time):
				ahead.on_target = true
		ahead.on_target = ahead.on_target or targets.any(func(target: PracticeBarrel) -> bool: return target.is_hit_by(where))
		if ahead.on_target or where.y < maxf(_ocean.height_at(where), _world.height_at(where)):
			ahead.path.append(where)
			break
	return ahead


func update(ships: Array[Ship], world: World, ocean: Ocean, delta: float) -> void:
	_world = world
	_ocean = ocean
	for shot: Shot in _shots.duplicate():
		shot.wait -= delta
		if shot.wait <= 0.0:
			_shots.erase(shot)
			_fire(shot)
	var steps := ceili(SPEED * delta / 1.2) # small steps, so fast balls can't skip through a hull
	for ball: Ball in _balls.duplicate():
		for i in steps:
			ball.velocity.y -= GRAVITY * delta / steps
			ball.node.position += ball.velocity * delta / steps
			if _has_landed(ball, ships, world, ocean):
				_balls.erase(ball)
				ball.node.queue_free()
				break


func clear() -> void:
	for ball in _balls:
		ball.node.queue_free()
	_balls.clear()
	_shots.clear()


## Takes away everything a ship has fired, because it's leaving.
func forget(ship: Ship) -> void:
	_shots = _shots.filter(func(shot: Shot) -> bool: return shot.ship != ship)
	for ball: Ball in _balls.duplicate():
		ball.through.erase(ship)
		if ball.shooter == ship:
			_balls.erase(ball)
			ball.node.queue_free()


func _fire(shot: Shot) -> void:
	if not is_instance_valid(shot.ship) or shot.ship.hull <= 0.0:
		return
	var from := shot.ship.to_global(shot.muzzle)
	var velocity := _aim(from, shot.target + shot.target_velocity * -shot.wait, shot.target_velocity, shot.spread)
	launch(shot.ship, shot.muzzle, velocity, shot.damage)
	launched.emit(shot.ship, shot.muzzle, velocity, shot.damage)


## Sends one ball on its way. `muzzle` is measured in the ship's own space.
func launch(ship: Ship, muzzle: Vector3, velocity: Vector3, damage: float) -> void:
	var from := ship.to_global(muzzle)
	var ball := Ball.new()
	ball.velocity = velocity
	ball.shooter = ship
	ball.damage = damage
	ball.node = MeshInstance3D.new()
	ball.node.mesh = _ball_mesh
	ball.node.position = from
	add_child(ball.node)
	_balls.append(ball)
	ship.model.cannons.go_off(muzzle, ship.global_basis.inverse() * velocity)
	Burst.smoke(self, from, ball.velocity.normalized())
	fired.emit(from)


## The speed and direction that makes a ball come down on a target.
func _aim(from: Vector3, target: Vector3, target_velocity: Vector3, spread: float) -> Vector3:
	var aim := target
	for i in 3: # where will they be by the time it gets there?
		aim = target + target_velocity * World.flat_distance(from, aim) / (SPEED * 0.97)
	var away := Vector3(aim.x - from.x, 0.0, aim.z - from.z)
	var distance := maxf(away.length(), 1.0)
	var square := SPEED * SPEED
	var inside := square * square - GRAVITY * (GRAVITY * distance * distance + 2.0 * (aim.y - from.y) * square)
	var angle := atan2(square - sqrt(maxf(inside, 0.0)), GRAVITY * distance)
	angle += randf_range(-spread, spread) * 0.3
	var direction := away.normalized().rotated(Vector3.UP, randf_range(-spread, spread))
	return (direction * cos(angle) + Vector3.UP * sin(angle)) * SPEED


func _has_landed(ball: Ball, ships: Array[Ship], world: World, ocean: Ocean) -> bool:
	var where := ball.node.position
	for ship in ships:
		if ship != ball.shooter and ship.is_hit_by(where):
			Burst.splinters(self, where, -ball.velocity.normalized())
			if decides.call(ball.shooter, ship):
				ship.hurt(ball.damage, ball.shooter)
			elif ball.shooter not in ship.hit_by:
				ship.hit_by.append(ball.shooter)
			hit.emit(ship, where, ball.shooter)
			return true
		if ship != ball.shooter and ship not in ball.through and ship.is_sail_at(where):
			ball.through.append(ship) # and it carries on out of the other side
			if decides.call(ball.shooter, ship):
				ship.tear(ball.shooter)
			Burst.scraps(self, where, ball.velocity.normalized(), ship.sail_color)
			ripped.emit(ship, where)
	for target: PracticeBarrel in targets.duplicate():
		if target.is_hit_by(where):
			target.smash()
			return true
	if where.y > 40.0:
		return false
	for rock in world.rocks:
		if where.distance_squared_to(rock.position) < rock.radius * rock.radius:
			Burst.dust(self, where, Color("8d877a"))
			return true
	var ground := world.height_at(where)
	if where.y < ground:
		Burst.dust(self, where, Color("b79c6b"))
		return true
	if where.y < ocean.height_at(where):
		Burst.splash(self, where)
		splashed.emit(where)
		return true
	return false
