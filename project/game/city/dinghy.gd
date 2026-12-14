extends Node3D

# Hull stations run from stern to bow. Each boat is one vertex-coloured mesh.
var surface := SurfaceTool.new()
var phase := 0.0
var baseline := 0.0
var heading := 0.0
var elapsed := 0.0
const LINEN := Color("faf0d9")
const WOOD := Color("b87341")
const STEEL := Color("485665")

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	surface.set_color(color.srgb_to_linear())
	for point in [a,b,c,a,c,d]:
		surface.add_vertex(point)

func _spar(a: Vector3,b: Vector3,radius: float,color: Color) -> void:
	var axis := (b-a).normalized()
	var v := axis.cross(Vector3.BACK).normalized()*radius
	for i in 6:
		var w := v.rotated(axis,TAU/6)
		_quad(a+v,b+v,b+w,a+w,color)
		v = w

func _station(t: float) -> PackedVector3Array:
	var x := 5.6*t-2.8
	var width := .96*(.67+.44*sin(t*PI)-.63*t*t)
	var sheer := .47+.17*t*t+.07*(1.0-t)
	return PackedVector3Array([
		Vector3(x,-.26,0),Vector3(x,-.035,width*.73),
		Vector3(x,sheer-.145,width*.99),Vector3(x,sheer-.065,width),
		Vector3(x,sheer,width),Vector3(x,sheer,width*.78),
		Vector3(x,.31,width*.72),Vector3(x,.31,0)
	])

func _cloth(u: float,v: float,main: bool) -> Vector3:
	var foot := 2.52 if main else -2.07
	var width := foot*(1.0-v*.986)
	var luff := -.39 if main else lerpf(-.53,-.41,v)
	return Vector3(luff+u*width,(1.21 if main else .95)+v*(4.78 if main else 4.5),
		sin(u*PI)*(.31 if main else .21)*(1.0-v))

func build(anchor: Vector3,index: int) -> void:
	position = anchor
	baseline = anchor.y
	phase = index*2.17
	heading = .28*sin(phase+.37)
	var color := Color(["ce4a32","147275","d99930","33578c"][index%4])
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .64
	surface.set_material(mat)
	for i in 20:
		var a := _station(i/20.0)
		var b := _station((i+1)/20.0)
		for side in [-1,1]:
			var mirror := Vector3(1,1,side)
			for k in 7:
				var shade: Color = [STEEL,color,LINEN,color,WOOD,LINEN,WOOD][k]
				_quad(a[k]*mirror,b[k]*mirror,b[k+1]*mirror,a[k+1]*mirror,shade)
			if i==0 or i==19:
				var ends := a if i==0 else b
				for k in 4:
					_quad(ends[k]*mirror,ends[k+1]*mirror,ends[k+1]*Vector3(1,1,0),ends[k]*Vector3(1,1,0),color)
	for x in [-1.45,.26,1.32]:
		_quad(Vector3(x,.467,-.7),Vector3(x,.467,.7),Vector3(x+.24,.467,.7),Vector3(x+.24,.467,-.7),LINEN)
	_spar(Vector3(-.4,.3,0),Vector3(-.4,6.22,0),.051,STEEL)
	_spar(Vector3(-.4,1.19,0),Vector3(2.15,1.19,0),.038,WOOD)
	for x in [-2.63,2.61]:
		_spar(Vector3(-.4,6.06,0),Vector3(x,.6,0),.012,STEEL)
	for main in [true,false]:
		for j in 16:
			var v := j/16.0
			for k in 8:
				var u := k/8.0
				var paint := color if j in [2,11,12,15] else LINEN
				_quad(_cloth(u,v,main),_cloth(u+.125,v,main),_cloth(u+.125,v+.0625,main),_cloth(u,v+.0625,main),paint)
	surface.generate_normals()
	var model := MeshInstance3D.new()
	model.mesh = surface.commit()
	add_child(model)
	var mirror := MeshInstance3D.new()
	mirror.mesh = model.mesh
	mirror.material_override = get_parent().sail_reflection
	mirror.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mirror.custom_aabb = AABB(Vector3(-4,-8,-3),Vector3(8,9,6))
	add_child(mirror)
	surface.clear()

func _process(delta: float) -> void:
	elapsed += delta
	var swell: float = 1.0+get_parent().rainfall*.65
	position.y = baseline + sin(elapsed*1.69+phase)*.061*swell
	rotation = Vector3(.048*sin(elapsed*1.1+phase)*swell,heading+.047*sin(.34*elapsed+phase),.025*sin(1.43*elapsed+phase))
