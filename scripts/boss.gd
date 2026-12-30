extends CharacterBody2D

signal health_changed(value: int)
signal defeated(souls_reward: int, drop_position: Vector2)

const ProjectileScript = preload("res://scripts/boss_projectile.gd")

const MAX_HEALTH := 3
const SOULS_REWARD := 50 # almas concedidas ao derrotar o chefe
const SPEED := 85.0
const GRAVITY := 1200.0
const HEALTH_BAR_SHOW_TIME := 4.0 # segundos que a barra fica visível depois de levar dano

# Ataque à distância (bola de fogo mirada no jogador)
const SHOT_FIRST_DELAY := 1.5
const SHOT_INTERVAL := 2.2
const SHOT_HEIGHT := -42.0

var health := MAX_HEALTH
var health_bar_timer := 0.0
var left_limit := 850.0
var right_limit := 1200.0
var direction := 1.0

# Flash visual e intervalo mínimo entre impactos
var hit_flash_timer := 0.0
var hit_lock_timer := 0.0
var shot_timer := SHOT_FIRST_DELAY


func _ready() -> void:
	add_to_group("bosses")

	# Camada 3: Inimigos / Chefe | Máscara 1: Cenário
	collision_layer = 4
	collision_mask = 1

	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(60, 68)
	shape.shape = rectangle
	shape.position = Vector2(0, -34)
	add_child(shape)


func _physics_process(delta: float) -> void:
	if health <= 0:
		return

	if hit_flash_timer > 0:
		hit_flash_timer = maxf(hit_flash_timer - delta, 0.0)

	if hit_lock_timer > 0:
		hit_lock_timer = maxf(hit_lock_timer - delta, 0.0)

	# Como em Dark Souls: a barra só aparece ao levar dano e some depois de um tempo sem dano
	if health_bar_timer > 0.0:
		health_bar_timer = maxf(health_bar_timer - delta, 0.0)

	# Atira uma bola em direção ao jogador de tempos em tempos
	shot_timer -= delta

	if shot_timer <= 0.0:
		shot_timer = SHOT_INTERVAL
		_shoot_at_player()

	velocity.x = SPEED * direction

	if not is_on_floor():
		velocity.y += GRAVITY * delta
	else:
		velocity.y = 0

	move_and_slide()

	if global_position.x < left_limit:
		direction = 1.0
	elif global_position.x > right_limit:
		direction = -1.0

	queue_redraw()


func _shoot_at_player() -> void:
	var player := get_tree().get_first_node_in_group("player")

	if not is_instance_valid(player):
		return

	var ball := Area2D.new()
	ball.set_script(ProjectileScript)
	get_parent().add_child(ball)
	ball.global_position = global_position + Vector2(0, SHOT_HEIGHT)
	# Mira no centro do corpo do jogador no momento do disparo
	ball.launch(player.global_position + Vector2(0, -22))


func take_damage(amount: int = 1) -> void:
	if health <= 0 or hit_lock_timer > 0:
		return

	health = max(health - amount, 0)
	if health > 0:
		health_bar_timer = HEALTH_BAR_SHOW_TIME
	hit_flash_timer = 0.18
	hit_lock_timer = 0.45
	# Dá um pequeno respiro antes do próximo disparo
	shot_timer = maxf(shot_timer, 0.8)

	health_changed.emit(health)

	if health <= 0:
		# Remove as bolas que ainda estão no ar
		for ball in get_tree().get_nodes_in_group("boss_projectiles"):
			ball.queue_free()

		defeated.emit(SOULS_REWARD, global_position)
		queue_free()
		return

	queue_redraw()


# Mantido como alias para compatibilidade com chamadas antigas
func take_dash_hit() -> void:
	take_damage(1)


func _draw() -> void:
	var body_color := Color.WHITE if hit_flash_timer > 0 else Color("#c0392b")

	# Corpo maior que o inimigo comum
	draw_rect(Rect2(-30, -68, 60, 68), body_color)

	# Olhos
	draw_circle(Vector2(-10, -47), 6, Color.WHITE)
	draw_circle(Vector2(12, -47), 6, Color.WHITE)

	# Pupilas
	draw_circle(Vector2(-10, -47), 3, Color.BLACK)
	draw_circle(Vector2(12, -47), 3, Color.BLACK)

	# Boca
	draw_line(Vector2(-12, -25), Vector2(12, -25), Color.BLACK, 3)
	_draw_health_bar()


func is_health_bar_visible() -> bool:
	return health > 0 and health_bar_timer > 0.0


# Barra de vida do chefe, desenhada acima dele
func _draw_health_bar() -> void:
	if not is_health_bar_visible():
		return
	var bar_width := 68.0
	var bar_height := 6.0
	var origin := Vector2(-bar_width * 0.5, -84.0) # logo acima do corpo (topo em y=-68)
	var ratio := clampf(float(health) / float(MAX_HEALTH), 0.0, 1.0)
	draw_rect(Rect2(origin - Vector2(2.0, 2.0), Vector2(bar_width + 4.0, bar_height + 4.0)), Color(0.03, 0.03, 0.05, 0.9))
	draw_rect(Rect2(origin, Vector2(bar_width, bar_height)), Color(0.20, 0.06, 0.06, 0.95))
	if ratio <= 0.0:
		return
	var fill_color := Color("#2ecc71")
	if ratio <= 0.34:
		fill_color = Color("#e74c3c")
	elif ratio <= 0.67:
		fill_color = Color("#f1c40f")
	draw_rect(Rect2(origin, Vector2(bar_width * ratio, bar_height)), fill_color)
