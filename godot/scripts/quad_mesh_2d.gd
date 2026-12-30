class_name QuadMesh2D
extends RefCounted
## Много прямоугольников из одного атласа одной сеткой. В цвет вершины кладём высоту над землёй для шейдеров:
## красный — высота над землёй, синий — глубина под землёй (точки карты / 255), зелёный — случайное число для качания.

var _verts: PackedVector2Array = []
var _uvs: PackedVector2Array = []
var _cols: PackedColorArray = []
var _idx: PackedInt32Array = []


func is_empty() -> bool:
	return _idx.is_empty()


## top и bottom — высота верхнего и нижнего края над землёй, bottom может быть ниже нуля.
func add(at: Rect2, uv: Rect2, top: float, bottom: float) -> void:
	var n: int = _verts.size()
	var seed_v: float = fposmod(at.get_center().x * 0.0137, 1.0)
	var a: Color = Color(top / 255.0, seed_v, 0)
	var b: Color = Color(maxf(bottom, 0.0) / 255.0, seed_v, maxf(-bottom, 0.0) / 255.0)
	_verts.append_array([at.position, Vector2(at.end.x, at.position.y), at.end, Vector2(at.position.x, at.end.y)])
	_uvs.append_array([uv.position, Vector2(uv.end.x, uv.position.y), uv.end, Vector2(uv.position.x, uv.end.y)])
	_cols.append_array([a, a, b, b])
	_idx.append_array([n, n + 1, n + 2, n, n + 2, n + 3])


func node(texture: Texture2D, material: ShaderMaterial) -> MeshInstance2D:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _verts
	arr[Mesh.ARRAY_TEX_UV] = _uvs
	arr[Mesh.ARRAY_COLOR] = _cols
	arr[Mesh.ARRAY_INDEX] = _idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var n: MeshInstance2D = MeshInstance2D.new()
	n.mesh = mesh
	n.texture = texture
	n.material = material
	return n
