extends CharacterBody2D

var left_limit := 0.0
var right_limit := 100.0
var speed := 85.0
var direction := 1.0


func _ready() -> void:
	add_to_group("enemies")

	# Camada 3: Inimigos / Chefe | Máscara 1: Cenário
	collision_layer = 4
	collision_mask = 1

	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(30, 34)
	shape.shape = rectangle
	shape.position = Vector2(0, -17)
	add_child(shape)


func take_damage(_amount: int = 1) -> void:
	queue_free()


func _physics_process(delta: float) -> void:
	velocity.x = speed * direction

	if not is_on_floor():
		velocity.y += 1200.0 * delta
	else:
		velocity.y = 0

	move_and_slide()

	if global_position.x < left_limit:
		direction = 1
	elif global_position.x > right_limit:
		direction = -1

	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-15, -34, 30, 34), Color("#c0392b"))
	draw_circle(Vector2(-5, -23), 3, Color.WHITE)
	draw_circle(Vector2(6, -23), 3, Color.WHITE)
	draw_circle(Vector2(-5, -23), 1.5, Color.BLACK)
	draw_circle(Vector2(6, -23), 1.5, Color.BLACK)
