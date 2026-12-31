extends RefCounted
## Match indicators without panels: strong colours and a dark outline, like the result lettering.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const INK := Sports.FESTIVAL_INK
const CREAM := Sports.FESTIVAL_CREAM
const TEAL := Color("35c6bb")
const YELLOW := Color("ffd35a")
## Lost hearts, spent supplies and the unfilled part of a bar.
const EMPTY := Color("4a5c74")

## Outline of an icon, prepared once. Offsetting keeps sharp tips from growing spikes.
static func rim(shape: PackedVector2Array, border: float) -> PackedVector2Array:
	return Geometry2D.offset_polygon(shape,border,Geometry2D.JOIN_ROUND)[0]

static func fill(canvas: CanvasItem, shape: PackedVector2Array, color: Color) -> void:
	canvas.draw_colored_polygon(shape,color)
	var edge := shape.duplicate()
	edge.append(shape[0])
	canvas.draw_polyline(edge,color,1.2,true)

static func fill_at(canvas: CanvasItem, shape: PackedVector2Array, at: Vector2, color: Color) -> void:
	canvas.draw_set_transform(at)
	fill(canvas,shape,color)
	canvas.draw_set_transform(Vector2.ZERO)

static func icon(canvas: CanvasItem, shape: PackedVector2Array, outline: PackedVector2Array, at: Vector2, color: Color) -> void:
	fill_at(canvas,outline,at,INK)
	fill_at(canvas,shape,at,color)

static func width(text: String, px: int) -> float:
	return Sports.DISPLAY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

## Text on a baseline. Align goes from 0 at the left to 1 at the right.
static func letters(canvas: CanvasItem, at: Vector2, text: String, px: int, color: Color, align := 0.0, outline := 12) -> void:
	at.x -= width(text,px)*align
	canvas.draw_string_outline(Sports.DISPLAY,at+Vector2(0,2),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,outline,INK)
	canvas.draw_string(Sports.DISPLAY,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
