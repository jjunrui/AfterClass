extends Node3D

const COUNT := 12
const CHAIN := 4.25
const RADIUS := 4.15
var rotor := Node3D.new()
var rows: Array[MultiMesh] = []
var offsets: Array[Vector3] = []
var elapsed := 0.0
var speed := 0.0
var lean := 0.0
var velocity := 0.0

func _drum(site: Node3D,parent: Node3D,y: float,bottom: float,top: float,h: float,paint: String) -> void:
	var part := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 48
	mesh.rings = 0
	mesh.height = h
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	part.mesh = mesh
	part.position.y = y
	part.material_override = site._finish(paint)
	parent.add_child(part)

func build(site: Node3D) -> void:
	name = "SkySwings"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = Vector3(102,0,-206)
	site.add_child(self)
	add_child(rotor)
	_drum(site,self,.21,7.35,7.35,.39,site.TEAL)
	_drum(site,self,.42,7.34,7.34,.06,site.TIMBER)
	_drum(site,self,1.03,2.25,1.48,1.2,site.IVORY)
	_drum(site,self,3.22,.93,.77,3.28,site.VERMILION)
	_drum(site,rotor,-1.63,.69,.62,3.32,site.TEAL)
	for y in [1.76,2.04,4.55,4.81]:
		_drum(site,self,y,1.03,1.03,.15,site.BRASS)
	var barrier := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 7.48
	shape.height = 2.4
	barrier.shape = shape
	barrier.position = position + Vector3.UP*1.2
	site.shore.add_child(barrier)
	for i in 36:
		var p := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/36)*7.39
		var q := p.rotated(Vector3.UP,TAU/36)
		site._box(p+Vector3.UP*.85,Vector3(.086,1.65,.086),site.TEAL)
		for y in [.68,1.05,1.55]:
			site._beam(p+Vector3.UP*y,q+Vector3.UP*y,.061,site.BRASS if y>1.5 else site.TEAL)
		if i%3 == 0:
			site._box(p+Vector3.UP*1.71,Vector3(.17,.17,.17),"light")
	site._flush(self)
	_drum(site,rotor,.08,4.91,4.91,.42,site.TEAL)
	_drum(site,rotor,.34,5.03,5.03,.12,site.BRASS)
	_drum(site,rotor,1.12,5.02,.53,1.45,site.VERMILION)
	_drum(site,rotor,2.15,.61,.03,.74,site.BRASS)
	for i in 48:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/48)
		site._box(axis*4.92+Vector3.UP*.08,Vector3(.13,.13,.13),"light")
		if i%2 == 0:
			site._beam(axis*.48+Vector3.UP*1.88,axis*5+Vector3.UP*.42,.123,site.IVORY)
	site._flush(rotor)
	# All seats share a pivot transform. Batch each part across the ring.
	_seat_part(site,Vector3(0,-CHAIN,0),Vector3(.9,.14,.73),site.VERMILION)
	_seat_part(site,Vector3(0,-CHAIN+.34,.32),Vector3(.9,.67,.11),site.TEAL)
	_seat_part(site,Vector3(0,-CHAIN+.39,-.33),Vector3(.9,.065,.075),site.BRASS)
	for side in [-1,1]:
		_seat_part(site,Vector3(.41*side,-CHAIN*.5,0),Vector3(.039,CHAIN,.039),site.IRON)
		_seat_part(site,Vector3(.41*side,-CHAIN+.37,0),Vector3(.068,.09,.71),site.BRASS)
	_pose()

func _seat_part(site: Node3D,p: Vector3,size: Vector3,paint: String) -> void:
	var part := BoxMesh.new()
	part.size = size
	offsets.append(p)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = part
	batch.instance_count = COUNT
	rows.append(batch)
	var draw := MultiMeshInstance3D.new()
	draw.multimesh = batch
	draw.material_override = site._finish(paint)
	rotor.add_child(draw)

func hanger_transform(i: int) -> Transform3D:
	var yaw := Basis(Vector3.UP,i*TAU/COUNT)
	return Transform3D(yaw*Basis(Vector3.BACK,lean),yaw.x*RADIUS)

func _pose() -> void:
	rotor.position.y = 5.1 + speed*2.5
	for i in COUNT:
		var pose := hanger_transform(i)
		for k in rows.size():
			rows[k].set_instance_transform(i,pose.translated_local(offsets[k]))

func _process(delta: float) -> void:
	elapsed = fposmod(elapsed+delta,38.0)
	speed = .97*smoothstep(3.0,11.0,elapsed)*(1.0-smoothstep(24.0,33.0,elapsed))
	rotor.rotation.y = wrapf(rotor.rotation.y+speed*delta,-PI,PI)
	var dt := minf(delta,.05)
	var target := atan2(speed*speed*(RADIUS+CHAIN*sin(lean)),9.81)
	velocity += ((target-lean)*9.0-velocity*3.5)*dt
	lean += velocity*dt
	_pose()
