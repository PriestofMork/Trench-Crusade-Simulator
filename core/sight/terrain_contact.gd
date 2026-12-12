class_name TerrainContact
extends RefCounted
## Brief 024: a model "in contact with a terrain piece at least ½" high"
## (Hide, Silent, Duck), and whether such a piece "lies between" two points:
## seen from above, the line between them crosses the piece's footprint
## (docs/rules/heretic-legion.md, rulings for Duck and Silent). Terrain
## pieces only: the shaped ground (trench walls) is no piece.

## The least height of a piece, inches, above the floor the model stands on.
const MIN_HEIGHT: float = 0.5
## How far from the piece the base edge may be and still be in contact, inches.
const CONTACT: float = 0.1


## The pieces `model` is in contact with that rise at least MIN_HEIGHT above
## its floor (not one it stands on).
static func pieces_touching(state: GameState, model: ModelState) -> Array[TerrainPiece]:
	var result: Array[TerrainPiece] = []
	for piece: TerrainPiece in state.terrain:
		if piece.top_max() - model.position.y < MIN_HEIGHT - 0.0001:
			continue
		if Cover.stands_on(piece, model):
			continue
		if Cover.piece_gap(piece, model) <= CONTACT:
			result.append(piece)
	return result


## Whether `model` is in contact with such a piece at all.
static func touches_any(state: GameState, model: ModelState) -> bool:
	return not pieces_touching(state, model).is_empty()


## Whether `model` is in contact with such a piece that lies between `from`
## (a point, or a model's base centre) and its own base centre.
static func touches_between(state: GameState, model: ModelState, from: Vector3) -> bool:
	var a: Vector2 = Vector2(from.x, from.z)
	var b: Vector2 = Vector2(model.position.x, model.position.z)
	for piece: TerrainPiece in pieces_touching(state, model):
		if crosses(piece, a, b):
			return true
	return false


## Whether the segment a-b crosses the footprint of `piece`, seen from above.
static func crosses(piece: TerrainPiece, a: Vector2, b: Vector2) -> bool:
	var polygon: PackedVector2Array = PlanarGeometry.rect_polygon(piece.footprint_center, piece.footprint_half_extents(), piece.rotation)
	return PlanarGeometry.segment_polygon_distance(a, b, polygon) <= 0.0001
