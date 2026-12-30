extends Control

# Ícone vetorial de item, desenhado em uma área 64x64 e escalado para o tamanho do controle.
var icon_type := ""

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_icon(value: String) -> void:
    if icon_type == value:
        return
    icon_type = value
    queue_redraw()

func _draw() -> void:
    if icon_type == "":
        return
    draw_icon(self, icon_type, Rect2(Vector2.ZERO, size))


static func draw_icon(canvas: CanvasItem, type: String, rect: Rect2) -> void:
    if type == "" or rect.size.x <= 0.0:
        return

    var k := rect.size.x / 64.0
    canvas.draw_set_transform(rect.position, 0.0, Vector2(k, k))

    match type:
        "sword":
            _draw_sword(canvas)
        "shield":
            _draw_shield(canvas)
        "armor":
            _draw_armor(canvas)
        "soul":
            _draw_soul(canvas)
        "soul_big":
            _draw_soul_big(canvas)
        "potion":
            _draw_potion(canvas)

    canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_sword(canvas: CanvasItem) -> void:
    var tip := Vector2(55, 7)
    var base := Vector2(22, 40)
    var n := Vector2(0.72, 0.69) * 4.2

    # Lâmina
    canvas.draw_colored_polygon(PackedVector2Array([base + n, tip, base - n]), Color("#cfd8dc"))
    canvas.draw_line(base + n, tip, Color("#eceff1"), 1.4, true)
    canvas.draw_line(base - n, tip, Color("#90a4ae"), 1.4, true)

    # Guarda
    canvas.draw_line(base + n * 2.6, base - n * 2.6, Color("#d4a017"), 4.6, true)

    # Cabo e pomo
    var grip_end := base - (tip - base).normalized() * 13.0
    canvas.draw_line(base, grip_end, Color("#6d4c41"), 4.2, true)
    canvas.draw_circle(grip_end, 3.4, Color("#d4a017"))


static func _draw_shield(canvas: CanvasItem) -> void:
    var outer := PackedVector2Array([
        Vector2(12, 10), Vector2(52, 10), Vector2(52, 28),
        Vector2(46, 42), Vector2(32, 56), Vector2(18, 42), Vector2(12, 28)
    ])
    var inner := PackedVector2Array([
        Vector2(16, 14), Vector2(48, 14), Vector2(48, 28),
        Vector2(43, 40), Vector2(32, 51), Vector2(21, 40), Vector2(16, 28)
    ])

    canvas.draw_colored_polygon(outer, Color("#607d8b"))
    canvas.draw_colored_polygon(inner, Color("#90a4ae"))

    # Emblema em cruz
    canvas.draw_line(Vector2(32, 15), Vector2(32, 49), Color("#d4a017"), 4.0, true)
    canvas.draw_line(Vector2(22, 26), Vector2(42, 26), Color("#d4a017"), 4.0, true)

    var outline := outer.duplicate()
    outline.append(outer[0])
    canvas.draw_polyline(outline, Color("#37474f"), 2.0, true)


static func _draw_armor(canvas: CanvasItem) -> void:
    var plate := PackedVector2Array([
        Vector2(21, 8), Vector2(27, 8), Vector2(28, 15), Vector2(36, 15), Vector2(37, 8),
        Vector2(43, 8), Vector2(55, 18), Vector2(51, 32), Vector2(44, 30), Vector2(44, 56),
        Vector2(20, 56), Vector2(20, 30), Vector2(13, 32), Vector2(9, 18)
    ])

    canvas.draw_colored_polygon(plate, Color("#90a4ae"))

    var outline := plate.duplicate()
    outline.append(plate[0])
    canvas.draw_polyline(outline, Color("#37474f"), 2.0, true)

    # Detalhes da couraça
    canvas.draw_line(Vector2(32, 16), Vector2(32, 55), Color("#cfd8dc"), 2.0, true)
    canvas.draw_line(Vector2(21, 48), Vector2(43, 48), Color("#5d4037"), 3.0, true)
    canvas.draw_circle(Vector2(32, 38), 2.4, Color("#d4a017"))


static func _draw_soul(canvas: CanvasItem) -> void:
    # Rastro da alma
    canvas.draw_colored_polygon(
        PackedVector2Array([Vector2(25, 40), Vector2(39, 40), Vector2(34, 57), Vector2(30, 50)]),
        Color(0.31, 0.70, 1.0, 0.55)
    )
    # Brilho e orbe
    canvas.draw_circle(Vector2(32, 31), 21, Color(0.31, 0.70, 1.0, 0.20))
    canvas.draw_circle(Vector2(32, 31), 15, Color("#2f8fe0"))
    canvas.draw_circle(Vector2(32, 31), 11, Color("#5cc0ff"))
    canvas.draw_circle(Vector2(28.5, 27.5), 4.2, Color("#e8f8ff"))


static func _draw_potion(canvas: CanvasItem) -> void:
    # Gargalo de vidro
    canvas.draw_rect(Rect2(26, 17, 12, 14), Color("#b0bec5"))
    canvas.draw_line(Vector2(26, 17), Vector2(26, 31), Color("#78909c"), 1.5)
    canvas.draw_line(Vector2(38, 17), Vector2(38, 31), Color("#78909c"), 1.5)
    # Rolha
    canvas.draw_rect(Rect2(25, 8, 14, 9), Color("#8d6e63"))
    canvas.draw_line(Vector2(25, 11), Vector2(39, 11), Color("#5d4037"), 1.5)
    # Corpo de vidro
    canvas.draw_circle(Vector2(32, 41), 19, Color("#90a4ae"))
    # Líquido vermelho
    canvas.draw_circle(Vector2(32, 41), 15.5, Color("#c0392b"))
    canvas.draw_circle(Vector2(27, 36), 4.5, Color("#e74c3c"))
    # Cruz de vida
    canvas.draw_rect(Rect2(29.5, 35, 5, 13), Color(1.0, 0.95, 0.95, 0.92))
    canvas.draw_rect(Rect2(25.5, 39, 13, 5), Color(1.0, 0.95, 0.95, 0.92))
    # Brilho e contorno
    canvas.draw_circle(Vector2(22.5, 30.5), 2.4, Color(1.0, 1.0, 1.0, 0.55))
    canvas.draw_arc(Vector2(32, 41), 19, 0.0, TAU, 36, Color("#546e7a"), 2.0, true)


static func _draw_soul_big(canvas: CanvasItem) -> void:
    # Halo
    canvas.draw_circle(Vector2(32, 32), 28, Color(1.0, 0.82, 0.35, 0.16))
    canvas.draw_circle(Vector2(32, 32), 20, Color("#2f8fe0"))
    canvas.draw_circle(Vector2(32, 32), 16, Color("#59b8ff"))
    canvas.draw_circle(Vector2(28, 28), 5.0, Color("#f2fbff"))
    # Anel dourado
    canvas.draw_arc(Vector2(32, 32), 24, 0.0, TAU, 40, Color("#f2c14e"), 2.2, true)
