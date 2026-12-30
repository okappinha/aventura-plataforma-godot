extends Node2D

const PlayerScript = preload("res://scripts/player.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const BossScript = preload("res://scripts/boss.gd")
const InventoryUIScript = preload("res://scripts/inventory_ui.gd")

var player: CharacterBody2D
var camera: Camera2D
var boss: CharacterBody2D
var level_root: Node2D

var hud_label: Label
var souls_gain_label: Label
var mount_panel: PanelContainer
var mount_panel_open := false
var inventory_ui: CanvasLayer
var inventory_open := false
var boss_label: Label
var message_label: Label

var stamina_value := 2
var stamina_max := 2
var souls := 0
var souls_gain_pending := 0
var souls_gain_tween: Tween
var game_over := false
var won := false
var current_stage := 1
var boss_stage_pending := false


func _ready() -> void:
    level_root = Node2D.new()
    level_root.name = "Level"
    add_child(level_root)

    _build_level()
    _build_player()
    _build_ui()
    _build_mount_panel()
    _build_inventory_panel()
    _update_hud()


# ==========================================
# FASE 1
# ==========================================

func _build_level() -> void:
    current_stage = 1
    if is_instance_valid(player):
        player.mount_enabled = true

    _add_platform(Vector2(480, 520), Vector2(1600, 80), Color("#34495e"))
    _add_platform(Vector2(260, 420), Vector2(190, 24), Color("#52796f"))
    _add_platform(Vector2(540, 345), Vector2(180, 24), Color("#52796f"))
    _add_platform(Vector2(820, 270), Vector2(190, 24), Color("#52796f"))
    _add_platform(Vector2(1120, 385), Vector2(220, 24), Color("#52796f"))
    _add_platform(Vector2(1400, 300), Vector2(220, 24), Color("#52796f"))
    _add_platform(Vector2(1640, 520), Vector2(420, 80), Color("#34495e"))


    _add_enemy(Vector2(650, 475), 570.0, 760.0)
    _add_enemy(Vector2(1250, 340), 1030.0, 1310.0)

    _add_goal(Vector2(1770, 440))


# ==========================================
# FASE 2 - CHEFE
# ==========================================

func _build_boss_level() -> void:
    current_stage = 2

    _add_platform(
        Vector2(700, 520),
        Vector2(1400, 80),
        Color("#34495e")
    )

    # Plataformas superiores removidas para o chefe não ficar preso

    boss = CharacterBody2D.new()
    boss.set_script(BossScript)
    boss.position = Vector2(1050, 480)
    boss.left_limit = 850.0
    boss.right_limit = 1200.0

    boss.health_changed.connect(_on_boss_health_changed)
    boss.defeated.connect(_on_boss_defeated)

    level_root.add_child(boss)


func _start_boss_stage() -> void:
    boss_stage_pending = false
    # Desativa a montaria na Fase 2 (Chefe) e desmonta se estiver montado
    if is_instance_valid(player):
        player.mount_enabled = false
        player.set_mounted(false)
        # Como nos frascos de Path of Exile, a poção é reabastecida ao chegar em um novo local
        player.refill_potion()

    # Remove os elementos e projéteis da fase anterior
    for ball in get_tree().get_nodes_in_group("boss_projectiles"):
        ball.queue_free()
    for child in level_root.get_children():
        child.queue_free()

    boss = null
    _build_boss_level()

    # Reposiciona o jogador e cancela qualquer dash em andamento
    player.global_position = Vector2(100, 450)
    player.velocity = Vector2.ZERO
    player.is_dashing = false
    player.dash_timer = 0.0

    # Atualiza os limites da câmera para não mostrar áreas vazias fora do chão na Fase 2
    camera.zoom = Vector2(1.25, 1.25)
    camera.position_smoothing_enabled = false
    camera.limit_left = 0
    camera.limit_right = 1400
    camera.limit_top = 0
    camera.limit_bottom = 560

    _update_hud()


# ==========================================
# CONSTRUÇÃO DO CENÁRIO
# ==========================================

func _add_platform(pos: Vector2, size: Vector2, color: Color) -> void:
    var body := StaticBody2D.new()
    body.position = pos
    body.collision_layer = 1
    body.collision_mask = 1

    var shape := CollisionShape2D.new()
    var rectangle := RectangleShape2D.new()
    rectangle.size = size
    shape.shape = rectangle
    body.add_child(shape)

    var visual := Polygon2D.new()
    visual.polygon = PackedVector2Array([
        Vector2(-size.x / 2, -size.y / 2),
        Vector2(size.x / 2, -size.y / 2),
        Vector2(size.x / 2, size.y / 2),
        Vector2(-size.x / 2, size.y / 2)
    ])
    visual.color = color
    body.add_child(visual)

    level_root.add_child(body)

func _add_enemy(pos: Vector2, left_limit: float, right_limit: float) -> void:
    var enemy := CharacterBody2D.new()
    enemy.set_script(EnemyScript)
    enemy.position = pos
    enemy.left_limit = left_limit
    enemy.right_limit = right_limit
    enemy.defeated.connect(_on_enemy_defeated)

    level_root.add_child(enemy)


func _add_goal(pos: Vector2) -> void:
    var goal := Area2D.new()
    goal.position = pos
    goal.name = "Goal"
    goal.collision_layer = 0
    goal.collision_mask = 2

    var shape := CollisionShape2D.new()
    var rectangle := RectangleShape2D.new()
    rectangle.size = Vector2(38, 100)
    shape.shape = rectangle
    goal.add_child(shape)

    var visual := Polygon2D.new()
    visual.polygon = PackedVector2Array([
        Vector2(-19, 50),
        Vector2(-19, -50),
        Vector2(19, -50),
        Vector2(19, 50)
    ])
    visual.color = Color("#8e44ad")
    goal.add_child(visual)

    goal.body_entered.connect(_on_goal_entered)
    level_root.add_child(goal)


# ==========================================
# JOGADOR
# ==========================================

func _build_player() -> void:
    player = CharacterBody2D.new()
    player.set_script(PlayerScript)
    player.position = Vector2(100, 450)

    player.health_changed.connect(_on_health_changed)
    player.stamina_changed.connect(_on_stamina_changed)
    player.potion_charges_changed.connect(_on_potion_charges_changed)
    player.died.connect(_on_player_died)
    stamina_value = player.stamina
    stamina_max = player.MAX_STAMINA

    add_child(player)

    camera = Camera2D.new()
    camera.zoom = Vector2(1.25, 1.25)
    camera.position_smoothing_enabled = false
    camera.limit_left = 0
    camera.limit_right = 1850
    camera.limit_top = 0
    camera.limit_bottom = 560

    player.add_child(camera)


# ==========================================
# INTERFACE
# ==========================================

func _build_ui() -> void:
    var canvas := CanvasLayer.new()
    add_child(canvas)

    hud_label = Label.new()
    hud_label.position = Vector2(22, 18)
    hud_label.add_theme_font_size_override("font_size", 22)
    hud_label.add_theme_color_override("font_color", Color.WHITE)
    canvas.add_child(hud_label)

    # Número azul pequeno que aparece ao lado de "Almas: N" ao ganhar almas
    souls_gain_label = Label.new()
    souls_gain_label.visible = false
    souls_gain_label.add_theme_font_size_override("font_size", 14)
    souls_gain_label.add_theme_color_override("font_color", Color("#4fb3ff"))
    canvas.add_child(souls_gain_label)

    boss_label = Label.new()
    boss_label.position = Vector2(22, 55)
    boss_label.add_theme_font_size_override("font_size", 20)
    boss_label.add_theme_color_override("font_color", Color("#e74c3c"))
    boss_label.visible = false
    canvas.add_child(boss_label)

    message_label = Label.new()
    message_label.set_anchors_preset(Control.PRESET_CENTER)
    message_label.offset_left = -250
    message_label.offset_top = -55
    message_label.offset_right = 250
    message_label.offset_bottom = 55
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    message_label.add_theme_font_size_override("font_size", 30)
    message_label.add_theme_color_override("font_color", Color("#f1c40f"))
    canvas.add_child(message_label)

    var controls := Label.new()
    controls.text = "A/D ou setas: mover  Espaço: pular  Shift: dash  J: atacar  K: defender  1: poção  M: montaria  P: montarias  I: inventário  R: reiniciar"
    controls.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    controls.offset_left = 14
    controls.offset_top = -35
    controls.offset_right = 946
    controls.offset_bottom = -10
    controls.add_theme_font_size_override("font_size", 14)
    controls.add_theme_color_override("font_color", Color("#dfe6e9"))
    canvas.add_child(controls)

    _build_scale_controls(canvas)


func _build_scale_controls(canvas: CanvasLayer) -> void:
    var panel := PanelContainer.new()
    panel.name = "ScalePanel"
    panel.position = Vector2(16, 92)
    panel.custom_minimum_size = Vector2(330, 0)

    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.08, 0.08, 0.10, 0.82)
    panel_style.border_color = Color(0.92, 0.72, 0.22, 0.85)
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(6)
    panel_style.set_content_margin_all(10)
    panel.add_theme_stylebox_override("panel", panel_style)
    canvas.add_child(panel)

    var vbox := VBoxContainer.new()
    vbox.add_theme_constant_override("separation", 4)
    panel.add_child(vbox)

    var title := Label.new()
    title.text = "ESCALA DOS SPRITES"
    title.add_theme_font_size_override("font_size", 13)
    title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45, 1.0))
    vbox.add_child(title)

    var knight_value: float = player.knight_scale if is_instance_valid(player) else 0.44
    var horse_value: float = player.mount_scale if is_instance_valid(player) else 0.37
    var lion_value: float = player.lion_mount_scale if is_instance_valid(player) else 0.32

    _add_scale_slider(vbox, "Cavaleiro", 0.20, 1.00, 0.005, knight_value, Callable(player, "set_knight_scale"))
    _add_scale_slider(vbox, "Cavalo", 0.20, 1.00, 0.005, horse_value, Callable(player, "set_mount_scale"))
    _add_scale_slider(vbox, "Leão Alado", 0.20, 1.00, 0.005, lion_value, Callable(player, "set_lion_mount_scale"))


func _add_scale_slider(parent: VBoxContainer, label_text: String, min_value: float, max_value: float, step: float, initial_value: float, setter: Callable) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    parent.add_child(row)

    var name_label := Label.new()
    name_label.text = label_text
    name_label.custom_minimum_size = Vector2(78, 0)
    name_label.add_theme_font_size_override("font_size", 14)
    name_label.add_theme_color_override("font_color", Color("#dfe6e9"))
    row.add_child(name_label)

    var slider := HSlider.new()
    slider.min_value = min_value
    slider.max_value = max_value
    slider.step = step
    slider.value = initial_value
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    slider.custom_minimum_size = Vector2(160, 0)
    slider.focus_mode = Control.FOCUS_NONE
    row.add_child(slider)

    var value_label := Label.new()
    value_label.custom_minimum_size = Vector2(46, 0)
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    value_label.add_theme_font_size_override("font_size", 14)
    value_label.add_theme_color_override("font_color", Color(0.16, 0.96, 0.42, 1.0))
    value_label.text = "%.3f" % initial_value
    row.add_child(value_label)

    slider.value_changed.connect(func(value: float):
        value_label.text = "%.3f" % value
        setter.call(value)
    )


# ==========================================
# ATUALIZAÇÃO DA INTERFACE
# ==========================================

func _update_hud() -> void:
    if not is_instance_valid(player):
        return

    if current_stage == 1:
        hud_label.text = "Fase 1   HP: %d/%d   Estamina: %d/%d   Poção: %d/%d   Almas: %d" % [
            player.health,
            player.MAX_HEALTH,
            stamina_value,
            stamina_max,
            player.potion_charges,
            player.POTION_MAX_CHARGES,
            souls
        ]
        boss_label.visible = false
    else:
        hud_label.text = "Fase 2   HP: %d/%d   Estamina: %d/%d   Poção: %d/%d   Almas: %d" % [
            player.health,
            player.MAX_HEALTH,
            stamina_value,
            stamina_max,
            player.potion_charges,
            player.POTION_MAX_CHARGES,
            souls
        ]

        if is_instance_valid(boss) and not won:
            boss_label.visible = true
            boss_label.text = "CHEFE: %d/3" % boss.health

    _update_souls_gain_position()

func _on_health_changed(_value: int) -> void:
    _update_hud()


func _on_stamina_changed(value: int, maximum: int) -> void:
    stamina_value = value
    stamina_max = maximum
    _update_hud()


func _on_potion_charges_changed(charges: int, _maximum: int) -> void:
    # Mantém o HUD e o inventário sincronizados com as cargas da poção
    _update_hud()
    if is_instance_valid(inventory_ui) and is_instance_valid(player):
        inventory_ui.set_flask_charges(player.POTION_ITEM_ID, charges)


func _on_boss_health_changed(value: int) -> void:
    boss_label.visible = true
    boss_label.text = "CHEFE: %d/3" % value


# ==========================================
# EVENTOS DO JOGO
# ==========================================

func _on_player_died() -> void:
    game_over = true
    message_label.text = "VOCÊ FOI DERROTADO\nPressione R para tentar novamente"


func _on_goal_entered(body: Node2D) -> void:
    if body == player and not game_over and not won and current_stage == 1 and not boss_stage_pending:
        # Adiar a troca de fase evita alterar corpos físicos durante o flush de consultas
        boss_stage_pending = true
        call_deferred("_start_boss_stage")


func _on_enemy_defeated(souls_reward: int, _drop_position: Vector2) -> void:
    # Derrotar inimigos concede apenas almas; não recarrega a Poção de HP
    _gain_souls(souls_reward)


func _gain_souls(amount: int) -> void:
    # Almas são a moeda do jogo: somam ao total e aparecem no HUD
    souls += amount
    _update_hud()
    if is_instance_valid(inventory_ui):
        inventory_ui.set_souls(souls)
    _show_souls_gain(amount)


func _on_inventory_souls_requested(amount: int) -> void:
    # Item consumível usado no inventário (ex.: Alma de Soldado)
    _gain_souls(amount)


func _on_inventory_flask_requested(item_id: String) -> void:
    # Frasco com cargas usado no inventário (Enter): a Poção de HP é a única por enquanto
    if not is_instance_valid(player):
        return
    if item_id == player.POTION_ITEM_ID:
        player.use_potion()
        # Sincroniza mesmo quando o uso é recusado (ex.: HP já cheio)
        if is_instance_valid(inventory_ui):
            inventory_ui.set_flask_charges(item_id, player.potion_charges)


func _on_inventory_closed() -> void:
    inventory_open = false


func _show_souls_gain(amount: int) -> void:
    if not is_instance_valid(souls_gain_label):
        return

    # Se outra alma ainda está sendo exibida, soma no mesmo número e reinicia o fade
    souls_gain_pending += amount
    souls_gain_label.text = "+%d" % souls_gain_pending
    souls_gain_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
    souls_gain_label.visible = true
    _update_souls_gain_position()

    if souls_gain_tween and souls_gain_tween.is_valid():
        souls_gain_tween.kill()
    souls_gain_tween = create_tween()
    # Fica visível por um instante e depois some aos poucos
    souls_gain_tween.tween_interval(0.6)
    souls_gain_tween.tween_property(souls_gain_label, "modulate:a", 0.0, 1.0)
    souls_gain_tween.tween_callback(_on_souls_gain_faded)


func _on_souls_gain_faded() -> void:
    souls_gain_pending = 0
    if is_instance_valid(souls_gain_label):
        souls_gain_label.visible = false


func _update_souls_gain_position() -> void:
    # Posiciona o número logo após "Almas: N" (e não depois do trecho seguinte do HUD)
    if not is_instance_valid(hud_label) or not is_instance_valid(souls_gain_label):
        return
    var hud_font := hud_label.get_theme_font("font")
    var hud_font_size := hud_label.get_theme_font_size("font_size")
    var texto := hud_label.text
    var inicio := texto.find("Almas: ")
    if inicio >= 0:
        var fim := inicio + "Almas: ".length()
        while fim < texto.length() and texto.unicode_at(fim) >= 48 and texto.unicode_at(fim) <= 57:
            fim += 1
        texto = texto.substr(0, fim)
    var text_width := hud_font.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, hud_font_size).x
    souls_gain_label.position = Vector2(
        hud_label.position.x + text_width + 6.0,
        hud_label.position.y + 7.0
    )


func _on_boss_defeated(souls_reward: int, _drop_position: Vector2) -> void:
    _gain_souls(souls_reward)
    won = true
    boss_label.visible = true
    boss_label.text = "CHEFE DERROTADO!"


func _process(_delta: float) -> void:
    if Input.is_action_just_pressed("restart") and (game_over or won):
        get_tree().paused = false
        get_tree().reload_current_scene()

    if is_instance_valid(player) and player.global_position.y > 700 and not game_over and not won:
        # Queda no abismo: perde todo o HP
        player.take_damage(player.MAX_HEALTH)


func _unhandled_input(event: InputEvent) -> void:
    if (InputMap.has_action("mount_menu") and event.is_action_pressed("mount_menu")) or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_P):
        _toggle_mount_panel()
    elif (InputMap.has_action("inventory") and event.is_action_pressed("inventory")) or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_I):
        _toggle_inventory_panel()


func _toggle_mount_panel() -> void:
    if not is_instance_valid(mount_panel) or inventory_open:
        return
    mount_panel_open = not mount_panel_open
    mount_panel.visible = mount_panel_open


func _toggle_inventory_panel() -> void:
    _set_inventory_open(not inventory_open)


func _set_inventory_open(open: bool) -> void:
    if not is_instance_valid(inventory_ui):
        return
    if open:
        if inventory_open:
            return
        # Fecha o painel de montaria se estiver aberto
        if mount_panel_open and is_instance_valid(mount_panel):
            mount_panel_open = false
            mount_panel.visible = false
        inventory_open = true
        inventory_ui.open_inventory(souls)
    elif inventory_open:
        inventory_ui.close_inventory()


func _select_mount_option(index: int) -> void:
    if is_instance_valid(player) and player.has_method("select_mount"):
        player.select_mount(index)
    if is_instance_valid(mount_panel):
        var lbl := mount_panel.find_child("MountStatusLabel", true, false) as Label
        if is_instance_valid(lbl):
            lbl.text = "Atual: %s" % ("Leão Alado" if index == 1 else "Cavalo Dourado")
    mount_panel_open = false
    if is_instance_valid(mount_panel):
        mount_panel.visible = false


func _build_mount_panel() -> void:
    if is_instance_valid(mount_panel):
        return

    var canvas := CanvasLayer.new()
    canvas.layer = 50
    add_child(canvas)

    var root_control := Control.new()
    root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
    root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
    canvas.add_child(root_control)

    mount_panel = PanelContainer.new()
    mount_panel.visible = false
    mount_panel.custom_minimum_size = Vector2(360, 220)
    mount_panel.set_anchors_preset(Control.PRESET_CENTER)
    mount_panel.offset_left = -180
    mount_panel.offset_top = -110
    mount_panel.offset_right = 180
    mount_panel.offset_bottom = 110

    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.08, 0.08, 0.10, 0.96)
    panel_style.border_color = Color(0.92, 0.72, 0.22, 1.0)
    panel_style.set_border_width_all(3)
    panel_style.set_corner_radius_all(8)
    panel_style.set_content_margin_all(18)
    mount_panel.add_theme_stylebox_override("panel", panel_style)

    var vbox := VBoxContainer.new()
    vbox.add_theme_constant_override("separation", 12)
    mount_panel.add_child(vbox)

    var title := Label.new()
    title.text = "SELECIONAR MONTARIA (P)"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45, 1.0))
    vbox.add_child(title)

    var status := Label.new()
    status.name = "MountStatusLabel"
    status.text = "Atual: Cavalo Dourado"
    status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    vbox.add_child(status)

    var btn_horse := Button.new()
    btn_horse.text = "1. Cavalo Dourado"
    btn_horse.custom_minimum_size = Vector2(0, 40)
    btn_horse.pressed.connect(func(): _select_mount_option(0))
    vbox.add_child(btn_horse)

    var btn_lion := Button.new()
    btn_lion.text = "2. Leão Alado"
    btn_lion.custom_minimum_size = Vector2(0, 40)
    btn_lion.pressed.connect(func(): _select_mount_option(1))
    vbox.add_child(btn_lion)

    var btn_close := Button.new()
    btn_close.text = "Fechar (P)"
    btn_close.custom_minimum_size = Vector2(0, 36)
    btn_close.pressed.connect(func(): _toggle_mount_panel())
    vbox.add_child(btn_close)

    root_control.add_child(mount_panel)


# ==========================================
# INVENTÁRIO (tecla I) - inventário de itens estilo Dark Souls
# ==========================================

func _build_inventory_panel() -> void:
    if is_instance_valid(inventory_ui):
        return
    inventory_ui = InventoryUIScript.new()
    inventory_ui.name = "InventoryUI"
    add_child(inventory_ui)
    inventory_ui.closed.connect(_on_inventory_closed)
    inventory_ui.souls_requested.connect(_on_inventory_souls_requested)
    inventory_ui.flask_requested.connect(_on_inventory_flask_requested)
    if is_instance_valid(player):
        inventory_ui.set_flask_charges(player.POTION_ITEM_ID, player.potion_charges)
