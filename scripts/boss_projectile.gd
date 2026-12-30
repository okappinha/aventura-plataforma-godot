extends Area2D

# Bola de fogo atirada pelo chefe em direção ao jogador (ataque à distância).

const SPEED := 300.0
const RADIUS := 11.0
const LIFETIME := 5.0
const DAMAGE := 20 # dano da bola de fogo no HP do jogador

var velocity := Vector2.ZERO
var life := LIFETIME
var time := 0.0


func _ready() -> void:
	add_to_group("boss_projectiles")

	collision_layer = 0
	# Detecta o cenário (Camada 1) e o jogador (Camada 2)
	collision_mask = 1 | 2

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)

	body_entered.connect(_on_body_entered)


func launch(target_position: Vector2) -> void:
	var to_target := target_position - global_position

	if to_target.length() < 0.01:
		to_target = Vector2.DOWN

	velocity = to_target.normalized() * SPEED


func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	time += delta
	life -= delta

	# Some ao sair da área da fase ou depois de um tempo
	if life <= 0.0 or global_position.x < -80.0 or global_position.x > 1500.0 or global_position.y > 760.0 or global_position.y < -240.0:
		queue_free()
		return

	queue_redraw()


func _draw() -> void:
	# Bola simples com núcleo brilhante e leve pulsação
	var pulse := 1.0 + sin(time * 14.0) * 0.06
	var r := RADIUS * pulse

	draw_circle(Vector2.ZERO, r * 1.35, Color(0.90, 0.36, 0.12, 0.30))   # halo
	draw_circle(Vector2.ZERO, r, Color("#e67e22"))                        # laranja
	draw_circle(Vector2.ZERO, r * 0.66, Color("#f1c40f"))                 # amarelo
	draw_circle(Vector2.ZERO, r * 0.30, Color("#fff6d5"))                 # núcleo


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		# Se o jogador estiver defendendo, take_damage() bloqueia (faísca no escudo);
		# durante o dash a bola também é destruída sem causar dano.
		body.take_damage(DAMAGE, global_position.x)
		queue_free()
	elif body is StaticBody2D:
		# Some se bater em uma parede ou plataforma do cenário
		queue_free()
