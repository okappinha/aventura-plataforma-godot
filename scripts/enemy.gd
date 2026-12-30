extends CharacterBody2D

signal defeated(souls_reward: int, drop_position: Vector2)

const SOULS_REWARD := 10 # almas concedidas ao derrotar este inimigo
const MAX_HEALTH := 3    # vida do inimigo comum (3 golpes de espada)
const HEALTH_BAR_WIDTH := 36.0
const HEALTH_BAR_HEIGHT := 5.0
const HEALTH_BAR_Y := -46.0 # logo acima do corpo (que vai de y=-34 até 0)
const HEALTH_BAR_SHOW_TIME := 4.0 # segundos que a barra fica visível depois de levar dano

var left_limit := 0.0
var right_limit := 100.0
var speed := 85.0
var direction := 1.0
var health := MAX_HEALTH
var health_bar_timer := 0.0
var is_defeated := false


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


func take_damage(amount: int = 1) -> void:
	if is_defeated:
		return
	health = max(health - amount, 0)
	# Como em Dark Souls: a barra só aparece ao levar dano e some depois de um tempo sem dano
	if health > 0:
		health_bar_timer = HEALTH_BAR_SHOW_TIME
	else:
		health_bar_timer = 0.0
	queue_redraw()
	if health <= 0:
		is_defeated = true
		defeated.emit(SOULS_REWARD, global_position)
		queue_free()


func _physics_process(delta: float) -> void:
	# A barra de vida some depois de HEALTH_BAR_SHOW_TIME sem levar dano
	if health_bar_timer > 0.0:
		health_bar_timer = maxf(health_bar_timer - delta, 0.0)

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
	_draw_health_bar()


func is_health_bar_visible() -> bool:
	return not is_defeated and health_bar_timer > 0.0


# Barra de vida desenhada em cima do inimigo (verde -> amarelo -> vermelho)
func _draw_health_bar() -> void:
	if not is_health_bar_visible():
		return
	var ratio := clampf(float(health) / float(MAX_HEALTH), 0.0, 1.0)
	var origin := Vector2(-HEALTH_BAR_WIDTH * 0.5, HEALTH_BAR_Y)
	# Fundo escuro com borda
	draw_rect(Rect2(origin - Vector2(1.5, 1.5), Vector2(HEALTH_BAR_WIDTH + 3.0, HEALTH_BAR_HEIGHT + 3.0)), Color(0.03, 0.03, 0.05, 0.9))
	draw_rect(Rect2(origin, Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT)), Color(0.20, 0.06, 0.06, 0.95))
	if ratio <= 0.0:
		return
	var fill_color := Color("#2ecc71")
	if ratio <= 0.34:
		fill_color = Color("#e74c3c")
	elif ratio <= 0.67:
		fill_color = Color("#f1c40f")
	draw_rect(Rect2(origin, Vector2(HEALTH_BAR_WIDTH * ratio, HEALTH_BAR_HEIGHT)), fill_color)
