extends CanvasLayer

# Inventário de itens no estilo Dark Souls:
# - tela cheia sobre o jogo (o jogo fica pausado enquanto o inventário está aberto)
# - abas de categorias (Q/E), grade de slots e painel de detalhes do item selecionado
# - itens equipados ficam marcados; itens consumíveis podem ser usados com Enter
# - navegação por WASD ou setas; fecha com I ou Esc

signal closed
signal souls_requested(amount: int)
signal flask_requested(item_id: String)

const ItemIcon = preload("res://scripts/item_icon.gd")
const ItemSlot = preload("res://scripts/item_slot.gd")

const CATEGORIES := ["Armas", "Escudos", "Armaduras", "Itens"]
const COLUMNS := 6
const ROWS := 3
const SLOT_COUNT := COLUMNS * ROWS
const SLOT_SIZE := 72.0
const SLOT_SEPARATION := 8

const STARTING_ITEMS := {
    "pocao_hp": 1
}

# Catálogo de itens. Para adicionar um item, inclua uma entrada com:
#   "name", "category" (índice em CATEGORIES), "icon", "stats", "description"
#   e, opcionalmente: "equipped": true; "use_souls": <almas> (consumível);
#   "flask": true + "max_charges": <n> (frasco com cargas, como as poções de Path of Exile).
# Ícones disponíveis em scripts/item_icon.gd: "sword", "shield", "armor", "soul", "soul_big", "potion".
const ITEMS := {
    "pocao_hp": {
        "name": "Poção de HP",
        "category": 3,
        "icon": "potion",
        "flask": true,
        "max_charges": 2,
        "stats": "Recupera 20 de HP ao longo de 2 s",
        "description": "Menor frasco de vida. Cada carga recupera 20 de HP aos poucos, durante 2 segundos. Use pela tecla 1 ou aqui com Enter."
    }
}

var items: Dictionary = {}
var flask_charges: Dictionary = {}
var souls := 0
var is_open := false
var category := 0
var cursor := 0

var overlay: Control
var tab_labels: Array = []
var slots: Array = []
var detail_icon: Control
var detail_name: Label
var detail_meta: Label
var detail_stats: Label
var detail_desc: Label
var detail_hint: Label
var souls_label: Label


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer = 60
    items = STARTING_ITEMS.duplicate()
    flask_charges = {}
    for item_id in ITEMS.keys():
        var data: Dictionary = ITEMS[item_id]
        if bool(data.get("flask", false)):
            flask_charges[item_id] = int(data.get("max_charges", 0))
    _build_ui()
    visible = false
    _refresh()


func _exit_tree() -> void:
    # Segurança: se a cena for recarregada com o inventário aberto, não deixa o jogo pausado
    if is_open:
        get_tree().paused = false


# ==========================================
# API PÚBLICA
# ==========================================

func open_inventory(souls_amount: int) -> void:
    if is_open:
        return
    is_open = true
    souls = souls_amount
    # Abre sempre na primeira aba e no primeiro slot
    category = 0
    cursor = 0
    visible = true
    _refresh()
    get_tree().paused = true


func close_inventory() -> void:
    if not is_open:
        return
    is_open = false
    visible = false
    get_tree().paused = false
    closed.emit()


func set_souls(value: int) -> void:
    souls = value
    if is_instance_valid(souls_label):
        souls_label.text = "Almas: %d" % souls


func add_item(item_id: String, quantity: int = 1) -> void:
    if not ITEMS.has(item_id) or quantity <= 0:
        return
    items[item_id] = int(items.get(item_id, 0)) + quantity
    if is_open:
        _refresh()


func get_item_count(item_id: String) -> int:
    return int(items.get(item_id, 0))


func set_flask_charges(item_id: String, charges: int) -> void:
    if not ITEMS.has(item_id):
        return
    var data: Dictionary = ITEMS[item_id]
    if not bool(data.get("flask", false)):
        return
    flask_charges[item_id] = clampi(charges, 0, int(data.get("max_charges", 0)))
    if is_open:
        _refresh()


# ==========================================
# ENTRADA (funciona com o jogo pausado)
# ==========================================

func _input(event: InputEvent) -> void:
    if not is_open or not (event is InputEventKey):
        return

    var key := event as InputEventKey
    if not key.pressed or key.echo:
        return

    var code := key.physical_keycode
    if code == 0:
        code = key.keycode

    if code == KEY_I or code == KEY_ESCAPE:
        close_inventory()
        get_viewport().set_input_as_handled()
    elif code == KEY_LEFT or code == KEY_A:
        _move_cursor(-1, 0)
        get_viewport().set_input_as_handled()
    elif code == KEY_RIGHT or code == KEY_D:
        _move_cursor(1, 0)
        get_viewport().set_input_as_handled()
    elif code == KEY_UP or code == KEY_W:
        _move_cursor(0, -1)
        get_viewport().set_input_as_handled()
    elif code == KEY_DOWN or code == KEY_S:
        _move_cursor(0, 1)
        get_viewport().set_input_as_handled()
    elif code == KEY_Q:
        _change_category(-1)
        get_viewport().set_input_as_handled()
    elif code == KEY_E:
        _change_category(1)
        get_viewport().set_input_as_handled()
    elif code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_F:
        _consume_selected()
        get_viewport().set_input_as_handled()


func _move_cursor(dx: int, dy: int) -> void:
    var col := cursor % COLUMNS
    var row := cursor / COLUMNS
    col = clampi(col + dx, 0, COLUMNS - 1)
    row = clampi(row + dy, 0, ROWS - 1)
    cursor = row * COLUMNS + col
    _refresh()


func _change_category(delta_index: int) -> void:
    category = (category + delta_index + CATEGORIES.size()) % CATEGORIES.size()
    cursor = 0
    _refresh()


func _consume_selected() -> void:
    var entries := _entries_for_category(category)
    if cursor < 0 or cursor >= entries.size():
        return

    var item_id: String = entries[cursor]
    var data: Dictionary = ITEMS[item_id]

    # Frasco com cargas (ex.: Poção de HP): o Main usa a carga e devolve o estado via set_flask_charges()
    if bool(data.get("flask", false)):
        if int(flask_charges.get(item_id, 0)) <= 0:
            return
        flask_requested.emit(item_id)
        _refresh()
        return

    if not data.has("use_souls"):
        return

    var qty := int(items.get(item_id, 0))
    if qty <= 0:
        return

    qty -= 1
    if qty <= 0:
        items.erase(item_id)
    else:
        items[item_id] = qty

    # O Main soma as almas e devolve o novo total via set_souls()
    souls_requested.emit(int(data["use_souls"]))
    _refresh()


# ==========================================
# CONSTRUÇÃO DA INTERFACE
# ==========================================

func _build_ui() -> void:
    overlay = Control.new()
    overlay.name = "InventoryOverlay"
    overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
    overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(overlay)

    var dim := ColorRect.new()
    dim.color = Color(0.02, 0.02, 0.03, 0.97)
    dim.set_anchors_preset(Control.PRESET_FULL_RECT)
    dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    overlay.add_child(dim)

    # Título
    var title := Label.new()
    title.text = "INVENTÁRIO"
    title.position = Vector2(0, 16)
    title.size = Vector2(960, 38)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 26)
    title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55))
    overlay.add_child(title)

    var title_line := ColorRect.new()
    title_line.color = Color(0.92, 0.72, 0.22, 0.45)
    title_line.position = Vector2(220, 57)
    title_line.size = Vector2(520, 1)
    title_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    overlay.add_child(title_line)

    # Almas (canto superior direito, como no Dark Souls)
    souls_label = Label.new()
    souls_label.position = Vector2(660, 22)
    souls_label.size = Vector2(260, 28)
    souls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    souls_label.add_theme_font_size_override("font_size", 18)
    souls_label.add_theme_color_override("font_color", Color("#4fb3ff"))
    overlay.add_child(souls_label)

    # Abas de categorias
    var tabs := HBoxContainer.new()
    tabs.position = Vector2(0, 68)
    tabs.size = Vector2(960, 30)
    tabs.alignment = BoxContainer.ALIGNMENT_CENTER
    tabs.add_theme_constant_override("separation", 30)
    overlay.add_child(tabs)

    for i in CATEGORIES.size():
        var tab := Label.new()
        tab.text = CATEGORIES[i]
        tab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        tab.custom_minimum_size = Vector2(96, 28)
        tab.add_theme_font_size_override("font_size", 17)
        tabs.add_child(tab)
        tab_labels.append(tab)

    # Conteúdo: grade de itens (esquerda) + detalhes (direita)
    var content := HBoxContainer.new()
    content.position = Vector2(52, 124)
    content.size = Vector2(856, 348)
    content.add_theme_constant_override("separation", 20)
    overlay.add_child(content)

    var grid := GridContainer.new()
    grid.columns = COLUMNS
    grid.add_theme_constant_override("h_separation", int(SLOT_SEPARATION))
    grid.add_theme_constant_override("v_separation", int(SLOT_SEPARATION))
    content.add_child(grid)

    for i in SLOT_COUNT:
        var slot := ItemSlot.new()
        slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
        grid.add_child(slot)
        slots.append(slot)

    content.add_child(_build_detail_panel())

    # Rodapé com os comandos
    var prompts := Label.new()
    prompts.text = "W A S D / setas: navegar     Q / E: categoria     Enter: consumir     I / Esc: fechar"
    prompts.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    prompts.offset_left = 20
    prompts.offset_top = -38
    prompts.offset_right = 940
    prompts.offset_bottom = -12
    prompts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    prompts.add_theme_font_size_override("font_size", 14)
    prompts.add_theme_color_override("font_color", Color(0.72, 0.75, 0.78))
    overlay.add_child(prompts)


func _build_detail_panel() -> PanelContainer:
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(364, 348)

    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.075, 0.075, 0.095, 0.97)
    style.border_color = Color(0.55, 0.45, 0.25, 0.85)
    style.set_border_width_all(2)
    style.set_corner_radius_all(4)
    style.set_content_margin_all(16)
    panel.add_theme_stylebox_override("panel", style)

    var vbox := VBoxContainer.new()
    vbox.add_theme_constant_override("separation", 8)
    panel.add_child(vbox)

    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 12)
    vbox.add_child(header)

    detail_icon = ItemIcon.new()
    detail_icon.custom_minimum_size = Vector2(72, 72)
    header.add_child(detail_icon)

    var header_text := VBoxContainer.new()
    header_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header_text.alignment = BoxContainer.ALIGNMENT_CENTER
    header_text.add_theme_constant_override("separation", 4)
    header.add_child(header_text)

    detail_name = Label.new()
    detail_name.add_theme_font_size_override("font_size", 19)
    detail_name.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55))
    detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    header_text.add_child(detail_name)

    detail_meta = Label.new()
    detail_meta.add_theme_font_size_override("font_size", 12)
    detail_meta.add_theme_color_override("font_color", Color(0.62, 0.72, 0.80))
    detail_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    header_text.add_child(detail_meta)

    var sep := ColorRect.new()
    sep.color = Color(1.0, 1.0, 1.0, 0.12)
    sep.custom_minimum_size = Vector2(0, 1)
    vbox.add_child(sep)

    detail_stats = Label.new()
    detail_stats.add_theme_font_size_override("font_size", 15)
    detail_stats.add_theme_color_override("font_color", Color("#4fb3ff"))
    vbox.add_child(detail_stats)

    detail_desc = Label.new()
    detail_desc.add_theme_font_size_override("font_size", 14)
    detail_desc.add_theme_color_override("font_color", Color(0.82, 0.85, 0.88))
    detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    detail_desc.custom_minimum_size = Vector2(0, 100)
    detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
    vbox.add_child(detail_desc)

    detail_hint = Label.new()
    detail_hint.add_theme_font_size_override("font_size", 13)
    detail_hint.add_theme_color_override("font_color", Color(0.16, 0.96, 0.42))
    vbox.add_child(detail_hint)

    return panel


# ==========================================
# ATUALIZAÇÃO
# ==========================================

func _entries_for_category(cat: int) -> Array:
    var entries: Array = []
    for item_id in ITEMS.keys():
        var data: Dictionary = ITEMS[item_id]
        if int(data.get("category", 0)) == cat and int(items.get(item_id, 0)) > 0:
            entries.append(item_id)
    return entries


func _refresh() -> void:
    if not is_instance_valid(overlay):
        return

    if is_instance_valid(souls_label):
        souls_label.text = "Almas: %d" % souls

    for i in tab_labels.size():
        var tab: Label = tab_labels[i]
        var selected_tab := i == category
        tab.add_theme_color_override(
            "font_color",
            Color(1.0, 0.86, 0.55) if selected_tab else Color(0.55, 0.58, 0.62)
        )
        tab.add_theme_font_size_override("font_size", 19 if selected_tab else 16)

    var entries := _entries_for_category(category)

    for i in slots.size():
        var slot = slots[i]
        if i < entries.size():
            var item_id: String = entries[i]
            var data: Dictionary = ITEMS[item_id]
            var slot_charges := -1
            var slot_max_charges := 0
            if bool(data.get("flask", false)):
                slot_max_charges = int(data.get("max_charges", 0))
                slot_charges = int(flask_charges.get(item_id, slot_max_charges))
            slot.setup(
                str(data.get("icon", "")),
                int(items.get(item_id, 0)),
                bool(data.get("equipped", false)),
                i == cursor,
                slot_charges,
                slot_max_charges
            )
        else:
            slot.setup("", 0, false, i == cursor)

    _refresh_details(entries)


func _refresh_details(entries: Array) -> void:
    var item_id := ""
    if cursor >= 0 and cursor < entries.size():
        item_id = entries[cursor]

    if item_id == "":
        detail_icon.set_icon("")
        detail_name.text = "Nenhum item"
        detail_meta.text = ""
        detail_stats.text = ""
        detail_desc.text = "Nenhum item nesta categoria." if entries.is_empty() else "Nenhum item selecionado."
        detail_hint.text = ""
        return

    var data: Dictionary = ITEMS[item_id]
    var qty := int(items.get(item_id, 0))
    var is_consumable := data.has("use_souls")
    var is_flask := bool(data.get("flask", false))

    detail_icon.set_icon(str(data.get("icon", "")))
    detail_name.text = str(data.get("name", item_id))

    if bool(data.get("equipped", false)):
        detail_meta.text = "EQUIPADO"
        detail_meta.add_theme_color_override("font_color", Color(1.0, 0.84, 0.40))
    elif is_flask:
        var cur := int(flask_charges.get(item_id, 0))
        var max_c := int(data.get("max_charges", 0))
        detail_meta.text = "FRASCO  ·  Cargas: %d/%d" % [cur, max_c]
        detail_meta.add_theme_color_override(
            "font_color",
            Color(0.62, 0.72, 0.80) if cur > 0 else Color(0.94, 0.42, 0.36)
        )
    elif is_consumable:
        detail_meta.text = "CONSUMÍVEL  ·  Quantidade: %d" % qty
        detail_meta.add_theme_color_override("font_color", Color(0.62, 0.72, 0.80))
    else:
        detail_meta.text = "Quantidade: %d" % qty
        detail_meta.add_theme_color_override("font_color", Color(0.62, 0.72, 0.80))

    detail_stats.text = str(data.get("stats", ""))
    detail_stats.visible = detail_stats.text != ""
    detail_desc.text = str(data.get("description", ""))

    if is_flask:
        if int(flask_charges.get(item_id, 0)) > 0:
            detail_hint.text = "Pressione Enter ou 1 para beber (1 carga)"
            detail_hint.add_theme_color_override("font_color", Color(0.16, 0.96, 0.42))
        else:
            detail_hint.text = "Sem cargas (reabastece ao entrar na Fase 2)"
            detail_hint.add_theme_color_override("font_color", Color(0.94, 0.42, 0.36))
    elif is_consumable:
        detail_hint.text = "Pressione Enter para consumir"
        detail_hint.add_theme_color_override("font_color", Color(0.16, 0.96, 0.42))
    else:
        detail_hint.text = ""
