extends CharacterBody2D

signal health_changed(value: int)
signal stamina_changed(value: int, maximum: int)
signal potion_charges_changed(charges: int, max_charges: int)
signal died

const SPEED := 260.0
const JUMP_VELOCITY := -480.0
const MOUNT_JUMP_VELOCITY := -540.0 # montaria pula mais alto que o jogador a pé
const GRAVITY := 1200.0
# Vida (HP): vai de 100 a 0
const MAX_HEALTH := 100
const ENEMY_CONTACT_DAMAGE := 20   # encostar em um inimigo comum
const BOSS_CONTACT_DAMAGE := 25    # encostar no chefe

# Poção de HP (estilo Path of Exile): menor frasco, com 2 cargas.
# Cada carga recupera 20 de HP aos poucos, ao longo de 2 segundos (1 de HP a cada 0,1 s).
# A poção não recarrega ao derrotar inimigos; as cargas são reabastecidas ao entrar na Fase 2.
const POTION_ITEM_ID := "pocao_hp"
const POTION_MAX_CHARGES := 2
const POTION_HEAL_TOTAL := 20
const POTION_HEAL_DURATION := 2.0
const POTION_HEAL_TICK_AMOUNT := 1
const POTION_HEAL_TICKS := 20 # 20 x 1 = 20 de HP em 2 s (1 tick a cada 0,1 s)
const POTION_HEAL_TICK_INTERVAL := 0.1
var potion_charges := POTION_MAX_CHARGES
var potion_heal_ticks_left := 0
var potion_heal_timer := 0.0

# Salto: a pé e nas demais montarias é único; o Leão Alado tem salto duplo
const MAX_JUMPS := 1
const LION_MAX_JUMPS := 2
const LION_DOUBLE_JUMP_VELOCITY := -500.0
# Planar com o Leão Alado: segurando o pulo na queda, a velocidade de queda é limitada
const LION_GLIDE_FALL_SPEED := 200.0
var jumps_remaining := MAX_JUMPS

# Dash
const DASH_SPEED := 850.0
const DASH_DURATION := 0.16

# Estamina (cargas de dash): 2 cargas, 1 por dash, recarga com o tempo
const MAX_STAMINA := 2
const STAMINA_RECHARGE_TIME := 1.5       # segundos para recuperar 1 carga
const STAMINA_RECHARGE_DELAY := 1.5      # espera após usar o dash até começar a regenerar
const DEFEND_STAMINA_RECHARGE_DELAY := 1.0 # espera após parar de defender até voltar a regenerar

var is_dashing := false
var dash_timer := 0.0
var dash_direction := 1.0
var stamina := MAX_STAMINA
var stamina_recharge_timer := 0.0
var stamina_recharge_delay_timer := 0.0

# Ataque (Tecla J)
const ATTACK_DURATION := 0.28
const ATTACK_COOLDOWN := 0.35
const ATTACK_RANGE := 52.5
const COMBO_RESET_TIME := 0.65

var is_attacking := false
var attack_timer := 0.0
var attack_cooldown_timer := 0.0
var attack_combo_step := 0 # 0: golpe 1 (frame 0), 1: golpe 2 (frame 1), 2: golpe 3 (frames 2->3)
var combo_reset_timer := 0.0
var combo_queued := false
var attack_hit_enemies := []

# Defesa (Tecla K)
var is_defending := false
var was_defending := false
var block_flash_timer := 0.0
const KNOCKBACK_SPEED := 220.0
const KNOCKBACK_DURATION := 0.18
var knockback_timer := 0.0
var knockback_velocity := 0.0
const HURT_DURATION := 0.40
var is_hurt := false
var hurt_timer := 0.0

# Montaria (Tecla M) - spritesheet 4x3: Idle, Run, Jump
const MOUNT_SPEED := 380.0
const LION_MOUNT_SPEED := 320.0 # Leão Alado: mais lento que o Cavalo (380) e mais rápido que a pé (260)
# Montado no ar, a linha Jump (2) segue o arco do pulo em vez de ciclar:
#   quadro 0 (frame 8) = impulsão/subida forte; 1 (frame 9) = subindo; 2 (frame 10) = caindo
const MOUNT_JUMP_FAST_RISE := -300.0
var is_mounted := false
var mount_enabled := true

# Personagem
var health := MAX_HEALTH
var invulnerable := false
var invulnerability_time := 0.0
var blink_on_damage := false # piscar só quando leva dano de verdade (bloqueio não pisca)
var facing := 1.0

# Sprite e animação
#  - a pé: spritesheet 4x6 (Idle, Run, Jump, Dash, Attack, Defend)
#  - montado: mount_spritesheet 4x3 (Idle, Run, Jump)
const KNIGHT_TEXTURE := preload("res://knight_spritesheet.png")
const MOUNT_TEXTURE := preload("res://mount_spritesheet.png")
const MOUNT_LION_TEXTURE := preload("res://mount_lion_spritesheet.png")
var selected_mount := 0 # 0: Cavalo, 1: Leão Alado
# Escalas dos sprites (ajustáveis em tempo real pelos sliders da interface).
# As posições verticais são calculadas a partir da escala para os pés ficarem no chão.
const KNIGHT_SCALE_DEFAULT := 0.44
const MOUNT_SCALE_DEFAULT := 0.37
const LION_MOUNT_SCALE_DEFAULT := 0.32
# Distância (em px do quadro original) entre o centro do quadro e a base dos pés
const KNIGHT_FEET_OFFSET := 68.857143
const MOUNT_FEET_OFFSET := 105.0
const LION_MOUNT_FEET_OFFSET := 126.0
var knight_scale := KNIGHT_SCALE_DEFAULT
var mount_scale := MOUNT_SCALE_DEFAULT
var lion_mount_scale := LION_MOUNT_SCALE_DEFAULT

# Indicador visual de estamina: dois retângulos finos, sem borda, separados um
# do outro e alinhados verticalmente (um por carga). Fundo preto opaco,
# preenchimento verde vibrante de baixo para cima. Fica sempre atrás do
# personagem (lado oposto ao que ele está virado) e só aparece quando o dash é
# usado, sumindo pouco depois de encher por completo.
# Tamanho 20% menor que o anterior (4 x 12 px, vão 3 px): largura, altura e vão x 0,8
const STAMINA_BAR_W := 3.2
const STAMINA_BAR_H := 9.6
const STAMINA_BAR_GAP := 2.4
# Posição base (lado direito, em pé no chão); o X é espelhado para o lado oposto ao facing.
const STAMINA_UI_POS_FOOT := Vector2(36, -42)   # base em y=-42; ajustado para a nova escala do cavaleiro a pé
const STAMINA_UI_POS_MOUNT := Vector2(47, -40)  # base em y=-40; topo em y=-61,6
const STAMINA_FILL_COLOR := Color(0.16, 0.96, 0.42, 1.0)      # verde vibrante (carga disponível)
const STAMINA_RECHARGE_COLOR := Color(0.12, 0.82, 0.36, 1.0)  # verde vibrante um pouco mais escuro (recarregando)
const STAMINA_BG_COLOR := Color(0.0, 0.0, 0.0, 1.0)           # fundo preto opaco
const STAMINA_FULL_HIDE_DELAY := 0.5 # segundos que o indicador fica cheio na tela antes de sumir

var sprite: Sprite2D
var anim_timer := 0.0
var anim_frame := 0
var last_anim_row := -1
var stamina_ui: Node2D
var stamina_bar_fills: Array[Polygon2D] = []
var stamina_full_hide_timer := 0.0


func _ready() -> void:
    add_to_group("player")

    # Camada 2: Jogador | Máscara: Cenário (1) + Inimigos/Chefe (4)
    collision_layer = 2
    collision_mask = 1 | 4

    var shape := CollisionShape2D.new()
    var capsule := CapsuleShape2D.new()
    capsule.radius = 14
    capsule.height = 42
    shape.shape = capsule
    shape.position = Vector2(0, -21)
    add_child(shape)

    sprite = Sprite2D.new()
    sprite.hframes = 4
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    add_child(sprite)
    _apply_sprite_state()
    _build_stamina_indicator()


func _build_stamina_indicator() -> void:
    # Dois retângulos finos, sem borda, separados um do outro e alinhados na
    # vertical (um por carga): o de baixo é a 1ª carga e o de cima a 2ª.
    # O verde preenche de baixo para cima.
    stamina_ui = Node2D.new()
    stamina_ui.name = "StaminaIndicator"
    stamina_ui.z_index = 10
    add_child(stamina_ui)

    for i in MAX_STAMINA:
        var y_base := -float(i) * (STAMINA_BAR_H + STAMINA_BAR_GAP)  # i=0: retângulo de baixo; i=1: de cima

        # Fundo preto opaco (sem borda/contorno)
        var bg := Polygon2D.new()
        bg.polygon = PackedVector2Array([
            Vector2(0.0, y_base - STAMINA_BAR_H), Vector2(STAMINA_BAR_W, y_base - STAMINA_BAR_H),
            Vector2(STAMINA_BAR_W, y_base), Vector2(0.0, y_base)
        ])
        bg.color = STAMINA_BG_COLOR
        stamina_ui.add_child(bg)

        # Preenchimento com origem na base do retângulo: scale.y cresce para cima
        var fill := Polygon2D.new()
        fill.position = Vector2(0.0, y_base)
        fill.polygon = PackedVector2Array([
            Vector2(0.0, 0.0), Vector2(STAMINA_BAR_W, 0.0),
            Vector2(STAMINA_BAR_W, -STAMINA_BAR_H), Vector2(0.0, -STAMINA_BAR_H)
        ])
        fill.color = STAMINA_FILL_COLOR
        stamina_ui.add_child(fill)
        stamina_bar_fills.append(fill)

    _update_stamina_indicator()
    # Começa escondido: só aparece quando o jogador usa o dash
    stamina_ui.visible = false


func _update_stamina_indicator() -> void:
    if not is_instance_valid(stamina_ui):
        return

    # Sempre atrás do personagem: do lado oposto ao que ele está virado.
    # (facing = 1 olha para a direita -> indicador vai para a esquerda; e vice-versa)
    var base_pos := STAMINA_UI_POS_MOUNT if is_mounted else STAMINA_UI_POS_FOOT
    stamina_ui.position = Vector2(-base_pos.x * facing, base_pos.y)

    var recarga := 0.0
    if stamina < MAX_STAMINA:
        recarga = clampf(stamina_recharge_timer / STAMINA_RECHARGE_TIME, 0.0, 1.0)

    # O slide enche de baixo para cima: cada retângulo é metade do slide.
    # Retângulo cheio = carga disponível (verde vibrante); enchendo = verde um pouco mais escuro.
    var total := clampf((float(stamina) + recarga) / float(MAX_STAMINA), 0.0, 1.0)
    var por_rect := 1.0 / float(MAX_STAMINA)
    for i in stamina_bar_fills.size():
        var fill: Polygon2D = stamina_bar_fills[i]
        var parte := clampf((total - float(i) * por_rect) / por_rect, 0.0, 1.0)
        if parte > 0.0:
            fill.visible = true
            fill.scale = Vector2(1.0, parte)
            fill.color = STAMINA_FILL_COLOR if parte >= 1.0 else STAMINA_RECHARGE_COLOR
        else:
            fill.visible = false


func _show_stamina_indicator() -> void:
    # O indicador só aparece quando o dash é usado
    if not is_instance_valid(stamina_ui):
        return
    stamina_ui.visible = true
    stamina_full_hide_timer = 0.0


func _apply_sprite_state() -> void:
    # Ajusta textura, grade, escala e posição conforme esteja a pé ou montado
    if is_mounted:
        sprite.vframes = 3
        if selected_mount == 1:
            sprite.texture = MOUNT_LION_TEXTURE
            sprite.scale = Vector2(lion_mount_scale, lion_mount_scale)
            sprite.position = Vector2(0.0, -LION_MOUNT_FEET_OFFSET * lion_mount_scale)
        else:
            sprite.texture = MOUNT_TEXTURE
            sprite.scale = Vector2(mount_scale, mount_scale)
            sprite.position = Vector2(0.0, -MOUNT_FEET_OFFSET * mount_scale)
    else:
        sprite.texture = KNIGHT_TEXTURE
        sprite.vframes = 7
        sprite.scale = Vector2(knight_scale, knight_scale)
        sprite.position = Vector2(0.0, -KNIGHT_FEET_OFFSET * knight_scale)
    sprite.frame = 0
    _update_stamina_indicator()


func set_knight_scale(value: float) -> void:
    knight_scale = maxf(value, 0.05)
    if not is_mounted:
        _apply_sprite_state()


func set_mount_scale(value: float) -> void:
    mount_scale = maxf(value, 0.05)
    if is_mounted and selected_mount == 0:
        _apply_sprite_state()


func set_lion_mount_scale(value: float) -> void:
    lion_mount_scale = maxf(value, 0.05)
    if is_mounted and selected_mount == 1:
        _apply_sprite_state()


func _max_jumps() -> int:
    # Leão Alado tem salto duplo; a pé e nas demais montarias, salto único
    return LION_MAX_JUMPS if is_mounted and selected_mount == 1 else MAX_JUMPS


func _is_gliding() -> bool:
    # Planar: montado no Leão Alado, em queda e com a tecla de pulo pressionada
    return is_mounted and selected_mount == 1 and not is_on_floor() and velocity.y > 0.0 and Input.is_action_pressed("jump")


func set_mounted(value: bool) -> void:
    if value and not mount_enabled:
        value = false
    if is_mounted == value:
        return
    is_mounted = value
    anim_frame = 0
    anim_timer = 0.0
    last_anim_row = -1
    if is_on_floor():
        jumps_remaining = _max_jumps()
    _apply_sprite_state()


func _physics_process(delta: float) -> void:
    if health <= 0:
        return

    # Poção de HP: recuperação ao longo do tempo (não interrompe ataque, defesa, dash etc.)
    _update_potion_heal(delta)

    # Beber a poção pela tecla 1 (também pode ser usada no inventário com Enter)
    if Input.is_action_just_pressed("use_potion"):
        use_potion()

    # Estamina: enquanto defende (K), a regeneração fica pausada.
    # Ao parar de defender, espera DEFEND_STAMINA_RECHARGE_DELAY (1 s)
    # antes de voltar a regenerar; se defender novamente nesse meio-tempo, reinicia.
    if is_defending:
        stamina_recharge_delay_timer = DEFEND_STAMINA_RECHARGE_DELAY
    elif stamina < MAX_STAMINA:
        if stamina_recharge_delay_timer > 0.0:
            stamina_recharge_delay_timer = maxf(stamina_recharge_delay_timer - delta, 0.0)
        else:
            stamina_recharge_timer += delta
            if stamina_recharge_timer >= STAMINA_RECHARGE_TIME:
                stamina_recharge_timer -= STAMINA_RECHARGE_TIME
                set_stamina(stamina + 1)
    else:
        stamina_recharge_timer = 0.0
        stamina_recharge_delay_timer = 0.0

    # Depois que a estamina enche por completo, o indicador some instantes depois
    if stamina >= MAX_STAMINA and is_instance_valid(stamina_ui) and stamina_ui.visible:
        stamina_full_hide_timer -= delta
        if stamina_full_hide_timer <= 0.0:
            stamina_full_hide_timer = 0.0
            stamina_ui.visible = false

    if attack_cooldown_timer > 0:
        attack_cooldown_timer -= delta

    if not is_attacking and combo_reset_timer > 0.0:
        combo_reset_timer = maxf(combo_reset_timer - delta, 0.0)
        if combo_reset_timer <= 0.0:
            attack_combo_step = 0

    if block_flash_timer > 0:
        block_flash_timer -= delta

    if knockback_timer > 0.0:
        knockback_timer = maxf(knockback_timer - delta, 0.0)

    if hurt_timer > 0.0:
        hurt_timer = maxf(hurt_timer - delta, 0.0)
        if hurt_timer <= 0.0:
            is_hurt = false

    # Atualiza invulnerabilidade
    if invulnerable:
        invulnerability_time -= delta

        if invulnerability_time <= 0:
            invulnerable = false
            blink_on_damage = false

    # Restaura os saltos ao tocar o chão (2 no Leão Alado, 1 nas demais situações)
    if is_on_floor():
        jumps_remaining = _max_jumps()

    # Montaria (tecla M): alterna entre a pé e montado (não durante dash ou ataque)
    if mount_enabled and Input.is_action_just_pressed("mount") and not is_dashing and not is_attacking:
        set_mounted(not is_mounted)

    # Ataque, defesa e dash são feitos a pé: desmonta automaticamente ao usá-los
    if is_mounted and (not mount_enabled or Input.is_action_pressed("defend") or Input.is_action_just_pressed("attack") or (Input.is_action_just_pressed("dash") and stamina > 0)):
        set_mounted(false)

    # Defesa com a tecla K (segurar)
    var next_defending := Input.is_action_pressed("defend") and not is_dashing and not is_attacking
    if next_defending and not was_defending:
        stamina_recharge_delay_timer = DEFEND_STAMINA_RECHARGE_DELAY
    is_defending = next_defending
    was_defending = is_defending

    # Direção horizontal (não vira enquanto está defendendo ou atacando)
    var direction := Input.get_axis("move_left", "move_right")

    if direction != 0 and not is_dashing and not is_defending and not is_attacking:
        facing = sign(direction)

    # Inicia ataque com a tecla J
    if Input.is_action_just_pressed("attack") and not is_dashing and not is_defending:
        if is_attacking:
            if attack_combo_step < 2:
                combo_queued = true
        else:
            start_attack()

    # Inicia dash (consome 1 carga de estamina)
    if Input.is_action_just_pressed("dash") and stamina > 0 and not is_dashing:
        if is_attacking:
            is_attacking = false
        is_defending = false
        start_dash(direction)

    # Executa dash
    if is_dashing:
        dash_timer -= delta

        velocity.x = dash_direction * DASH_SPEED
        velocity.y = 0

        if dash_timer <= 0:
            is_dashing = false
            for b in get_tree().get_nodes_in_group("bosses"):
                remove_collision_exception_with(b)
            for e in get_tree().get_nodes_in_group("enemies"):
                remove_collision_exception_with(e)
    else:
        # Atualiza temporizador de ataque
        if is_attacking:
            attack_timer -= delta
            _check_attack_hits()
            if attack_timer <= 0:
                if combo_queued and attack_combo_step < 2:
                    combo_queued = false
                    attack_combo_step += 1
                    start_attack()
                else:
                    is_attacking = false
                    combo_queued = false
                    if attack_combo_step < 2:
                        attack_combo_step += 1
                        combo_reset_timer = COMBO_RESET_TIME
                        attack_cooldown_timer = 0.0
                    else:
                        attack_combo_step = 0
                        combo_reset_timer = 0.0
                        attack_cooldown_timer = 0.0

        # Gravidade (planar: montado no Leão Alado, segurando o pulo na queda)
        if not is_on_floor():
            velocity.y += GRAVITY * delta
            if _is_gliding():
                velocity.y = minf(velocity.y, LION_GLIDE_FALL_SPEED)
        elif velocity.y > 0:
            velocity.y = 0

        # Salto (Leão Alado tem salto duplo; a pé e nas demais montarias, salto único)
        if Input.is_action_just_pressed("jump") and jumps_remaining > 0 and not is_defending and not is_attacking:
            if is_mounted and selected_mount == 1:
                if jumps_remaining == LION_MAX_JUMPS:
                    velocity.y = MOUNT_JUMP_VELOCITY
                else:
                    velocity.y = LION_DOUBLE_JUMP_VELOCITY
            else:
                velocity.y = MOUNT_JUMP_VELOCITY if is_mounted else JUMP_VELOCITY
            jumps_remaining -= 1

        # Movimentação (parado na defesa e no ataque; mais rápido montado)
        if knockback_timer > 0.0:
            velocity.x = knockback_velocity
        elif is_defending or is_attacking:
            velocity.x = 0.0
        elif is_mounted:
            velocity.x = direction * (LION_MOUNT_SPEED if selected_mount == 1 else MOUNT_SPEED)
        else:
            velocity.x = direction * SPEED

    move_and_slide()

    # Verifica colisões com inimigos e chefe
    for i in get_slide_collision_count():
        var collider := get_slide_collision(i).get_collider()

        if not collider is Node:
            continue

        if collider.is_in_group("bosses"):
            if not is_dashing:
                take_damage(BOSS_CONTACT_DAMAGE, collider.global_position.x)

        elif collider.is_in_group("enemies"):
            if not is_dashing:
                take_damage(ENEMY_CONTACT_DAMAGE, collider.global_position.x)

    _update_animation(delta)
    _update_stamina_indicator()


func start_attack() -> void:
    is_attacking = true
    combo_queued = false
    combo_reset_timer = COMBO_RESET_TIME
    # Golpe 1 (frame 0) e Golpe 2 (frame 1): rápidos; Golpe 3 (frames 2->3): mais pesado
    attack_timer = 0.34 if attack_combo_step == 2 else 0.22
    attack_cooldown_timer = 0.0
    attack_hit_enemies.clear()
    anim_frame = 2 if attack_combo_step == 2 else attack_combo_step
    anim_timer = 0.0
    anim_frame = 0
    anim_timer = 0.0


func _check_attack_hits() -> void:
    var attack_center := global_position + Vector2(facing * 35.0, -24.0)

    # Checa acerto em inimigos comuns
    for e in get_tree().get_nodes_in_group("enemies"):
        if is_instance_valid(e) and not (e in attack_hit_enemies):
            if attack_center.distance_to(e.global_position) < ATTACK_RANGE:
                attack_hit_enemies.append(e)
                if e.has_method("take_damage"):
                    e.take_damage(1)
                else:
                    e.queue_free()

    # Checa acerto no chefe
    for b in get_tree().get_nodes_in_group("bosses"):
        if is_instance_valid(b) and not (b in attack_hit_enemies):
            if attack_center.distance_to(b.global_position) < ATTACK_RANGE + 10.5:
                attack_hit_enemies.append(b)
                if b.has_method("take_damage"):
                    b.take_damage(1)
                elif b.has_method("take_dash_hit"):
                    b.take_dash_hit()


func _update_animation(delta: float) -> void:
    if not is_instance_valid(sprite):
        return

    # Inverte horizontalmente conforme a direção
    sprite.flip_h = (facing < 0)

    # Efeito visual de piscar apenas após levar dano (o bloqueio com o escudo não pisca)
    if invulnerable and blink_on_damage:
        sprite.visible = (int(Time.get_ticks_msec() / 100) % 2 == 0)
    else:
        sprite.visible = true

    # Determina a linha da spritesheet
    #  a pé (4x7):   0: Idle, 1: Run, 2: Jump, 3: Dash, 4: Attack, 5: Defend, 6: Hurt
    #  montado (4x3): 0: Idle, 1: Run, 2: Jump
    var row := 0
    var fps := 6.0

    if is_hurt and not is_mounted:
        row = 6
        fps = 10.0
    elif is_dashing:
        row = 3
        fps = 18.0
    elif is_attacking:
        row = 4
        last_anim_row = row
        if attack_combo_step == 0:
            anim_frame = 0 # Golpe 1
        elif attack_combo_step == 1:
            anim_frame = 1 # Golpe 2
        else:
            # Golpe 3: preparação (frame 2) -> impacto final (frame 3)
            anim_frame = 2 if attack_timer > 0.20 else 3
        sprite.frame = row * 4 + anim_frame
        return
    elif is_defending:
        row = 5
        fps = 6.0
    elif not is_on_floor():
        row = 2
        fps = 8.0
    elif abs(velocity.x) > 10.0:
        row = 1
        fps = 12.0 if is_mounted else 10.0
    else:
        row = 0
        fps = 4.0

    # Montado no ar: executa SOMENTE a linha 2 (Jump), seguindo o arco do pulo
    # (impulsão -> subindo -> caindo) sem ciclar os 4 quadros como a corrida.
    # Isso vale mesmo segurando A/D ou as setas: no ar nunca aparece a linha 1 (Run)
    # nem o ciclo de galope que parece corrida.
    if is_mounted and row == 2:
        last_anim_row = row
        anim_timer = 0.0
        if velocity.y < MOUNT_JUMP_FAST_RISE:
            anim_frame = 0 # frame 8: impulsão (patas da frente levantadas)
        elif velocity.y < 0.0:
            anim_frame = 1 # frame 9: subindo (patas recolhidas)
        else:
            anim_frame = 2 # frame 10: caindo (corpo esticado)
        sprite.frame = row * 4 + anim_frame
        return

    # A pé no ar: usa os 4 novos quadros da linha 2 (Jump) seguindo o arco do pulo
    if not is_mounted and row == 2:
        last_anim_row = row
        anim_timer = 0.0
        if velocity.y < -360.0:
            anim_frame = 0 # impulsão
        elif velocity.y < -100.0:
            anim_frame = 1 # subindo
        elif velocity.y < 120.0:
            anim_frame = 2 # ápice no ar
        else:
            anim_frame = 3 # caindo
        sprite.frame = row * 4 + anim_frame
        return

    if row != last_anim_row:
        last_anim_row = row
        anim_frame = 0
        anim_timer = 0.0

    anim_timer += delta
    var frame_duration := 1.0 / fps
    if anim_timer >= frame_duration:
        anim_timer -= frame_duration
        if is_attacking or (is_hurt and not is_mounted):
            anim_frame = min(anim_frame + 1, 3)
        elif is_defending:
            if block_flash_timer > 0:
                anim_frame = 2 # Quadro de impacto com faísca no escudo
            else:
                anim_frame = 1 # Postura firme de defesa
        else:
            anim_frame = (anim_frame + 1) % 4

    if is_defending:
        anim_frame = 2 if block_flash_timer > 0 else 1

    sprite.frame = row * 4 + anim_frame


func set_stamina(value: int) -> void:
    # Ajusta as cargas de estamina (0..MAX_STAMINA) e avisa o HUD
    var novo := clampi(value, 0, MAX_STAMINA)
    if novo == stamina:
        return
    stamina = novo
    if stamina == MAX_STAMINA:
        stamina_recharge_timer = 0.0
        stamina_recharge_delay_timer = 0.0
        # Cheio: o indicador fica na tela só mais um instante e depois some
        stamina_full_hide_timer = STAMINA_FULL_HIDE_DELAY
    _update_stamina_indicator()
    stamina_changed.emit(stamina, MAX_STAMINA)


func start_dash(direction: float) -> void:
    # Sem carga de estamina não é possível dar dash
    if stamina <= 0:
        return

    is_dashing = true
    dash_timer = DASH_DURATION
    # Cada dash consome 1 carga; as cargas voltam com o tempo
    set_stamina(stamina - 1)
    # Após usar o dash, a estamina fica um intervalo sem regenerar
    stamina_recharge_delay_timer = STAMINA_RECHARGE_DELAY
    stamina_recharge_timer = 0.0
    # O indicador aparece no momento exato em que o dash é usado
    _show_stamina_indicator()
    _update_stamina_indicator()

    if direction != 0:
        dash_direction = sign(direction)
    else:
        dash_direction = facing

    # Fica invulnerável e ignora a colisão física com todos os inimigos e o chefe durante o dash
    for b in get_tree().get_nodes_in_group("bosses"):
        add_collision_exception_with(b)
    for e in get_tree().get_nodes_in_group("enemies"):
        add_collision_exception_with(e)

    velocity.y = 0
    velocity.x = dash_direction * DASH_SPEED


func take_damage(amount: int, source_x: float = NAN) -> void:
    if invulnerable or is_dashing or health <= 0:
        return

    if is_defending:
        # Só bloqueia se o ataque vier pela frente (lado para o qual o jogador está virado).
        # Se vier pelas costas, o jogador fica vulnerável e sofre dano normalmente.
        var from_front := true
        if not is_nan(source_x):
            var attack_dir := source_x - global_position.x
            if attack_dir != 0.0:
                from_front = (attack_dir * facing) > 0.0

        if from_front:
            # Bloqueio: não sofre dano, permanece no mesmo lugar (sem recuo) e NÃO pisca
            block_flash_timer = 0.2
            invulnerable = true
            invulnerability_time = 0.35
            blink_on_damage = false
            velocity.x = 0.0
            return

    health = max(health - amount, 0)
    health_changed.emit(health)

    if health <= 0:
        potion_heal_ticks_left = 0
        potion_heal_timer = 0.0
        died.emit()
    else:
        invulnerable = true
        invulnerability_time = 1.0
        blink_on_damage = true
        var push_dir := -facing
        if not is_nan(source_x):
            var diff := global_position.x - source_x
            if diff != 0.0:
                push_dir = sign(diff)
        knockback_velocity = push_dir * KNOCKBACK_SPEED
        knockback_timer = KNOCKBACK_DURATION
        velocity.x = knockback_velocity
        is_hurt = true
        hurt_timer = HURT_DURATION
        anim_frame = 0
        anim_timer = 0.0


# ==========================================
# POÇÃO DE HP (2 cargas, recuperação ao longo do tempo)
# ==========================================

func use_potion() -> bool:
    # Não gasta carga se estiver morto, sem cargas ou com o HP já cheio
    if health <= 0 or potion_charges <= 0 or health >= MAX_HEALTH:
        return false
    potion_charges -= 1
    # Cada carga acrescenta 20 ticks (20 de HP). Se já houver recuperação em andamento,
    # os ticks se somam (não desperdiça a carga anterior).
    potion_heal_ticks_left = mini(
        potion_heal_ticks_left + POTION_HEAL_TICKS,
        POTION_HEAL_TICKS * POTION_MAX_CHARGES
    )
    potion_charges_changed.emit(potion_charges, POTION_MAX_CHARGES)
    return true


func add_potion_charge(amount: int = 1) -> void:
    if amount <= 0:
        return
    var novo := mini(potion_charges + amount, POTION_MAX_CHARGES)
    if novo == potion_charges:
        return
    potion_charges = novo
    potion_charges_changed.emit(potion_charges, POTION_MAX_CHARGES)


func refill_potion() -> void:
    if potion_charges == POTION_MAX_CHARGES:
        return
    potion_charges = POTION_MAX_CHARGES
    potion_charges_changed.emit(potion_charges, POTION_MAX_CHARGES)


func _update_potion_heal(delta: float) -> void:
    if potion_heal_ticks_left <= 0:
        potion_heal_timer = 0.0
        return
    if health >= MAX_HEALTH:
        # Já curou tudo: descarta o restante
        potion_heal_ticks_left = 0
        potion_heal_timer = 0.0
        return

    potion_heal_timer += delta
    while potion_heal_timer >= POTION_HEAL_TICK_INTERVAL - 0.000001 and potion_heal_ticks_left > 0 and health < MAX_HEALTH:
        potion_heal_timer -= POTION_HEAL_TICK_INTERVAL
        potion_heal_ticks_left -= 1
        health = mini(health + POTION_HEAL_TICK_AMOUNT, MAX_HEALTH)
        health_changed.emit(health)

    if health >= MAX_HEALTH or potion_heal_ticks_left <= 0:
        potion_heal_ticks_left = 0
        potion_heal_timer = 0.0


func select_mount(index: int) -> void:
    var novo := clampi(index, 0, 1)
    if novo == selected_mount:
        return
    selected_mount = novo
    # Trocou de montaria: desmonta da anterior e só monta na nova ao apertar M de novo
    if is_mounted:
        set_mounted(false)
