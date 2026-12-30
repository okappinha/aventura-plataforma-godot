extends Control

# Slot da grade do inventário: fundo, ícone do item, quantidade, marca de equipado e cursor.

const ItemIcon = preload("res://scripts/item_icon.gd")

const SLOT_SIZE := 72.0
const BG_COLOR := Color(0.10, 0.10, 0.13, 0.96)
const EMPTY_BG_COLOR := Color(0.07, 0.07, 0.09, 0.90)
const BORDER_COLOR := Color(0.42, 0.37, 0.28, 0.95)
const EMPTY_BORDER_COLOR := Color(0.20, 0.20, 0.23, 0.95)
const SELECTED_COLOR := Color(1.0, 0.84, 0.40, 1.0)

var icon_type := ""
var quantity := 1
var equipped := false
var selected := false
var charges := -1       # >= 0: item com cargas (frasco/poção); mostra "atual/máximo"
var max_charges := 0


func _ready() -> void:
    custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(new_icon_type: String, new_quantity: int, new_equipped: bool, new_selected: bool, new_charges: int = -1, new_max_charges: int = 0) -> void:
    icon_type = new_icon_type
    quantity = new_quantity
    equipped = new_equipped
    selected = new_selected
    charges = new_charges
    max_charges = new_max_charges
    queue_redraw()


func _draw() -> void:
    var rect := Rect2(Vector2.ZERO, size)
    var has_item := icon_type != ""

    draw_rect(rect, BG_COLOR if has_item else EMPTY_BG_COLOR)
    if selected:
        draw_rect(rect, Color(1.0, 0.84, 0.40, 0.16))

    if has_item:
        ItemIcon.draw_icon(self, icon_type, Rect2(Vector2(9, 9), Vector2(size.x - 18, size.y - 18)))

        var font := get_theme_default_font()
        if equipped:
            draw_string(font, Vector2(6, 15), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, SELECTED_COLOR)
        if charges >= 0:
            # Frasco/poção: mostra as cargas atuais/máximas (ex.: 2/2); vermelho quando vazio
            var txt := "%d/%d" % [charges, max_charges]
            var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
            var color := Color(0.92, 0.95, 0.97) if charges > 0 else Color(0.94, 0.38, 0.32)
            draw_string(font, Vector2(size.x - w - 5, size.y - 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
        elif quantity > 1:
            var txt := "x%d" % quantity
            var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
            draw_string(font, Vector2(size.x - w - 6, size.y - 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.92, 0.95, 0.97))

    if selected:
        draw_rect(rect.grow(-1.5), SELECTED_COLOR, false, 3.0)
    else:
        draw_rect(rect.grow(-0.75), BORDER_COLOR if has_item else EMPTY_BORDER_COLOR, false, 1.5)
