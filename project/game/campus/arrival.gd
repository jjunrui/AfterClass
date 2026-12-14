extends RefCounted

# The four entrances share local coordinates, +Z faces the street.
static func build(site: Node3D) -> void:
	for entry in [Vector3(-75,0,136),Vector3(105,PI/2,-141),Vector3(-99,-PI/2,48),Vector3(105,PI/2,48)]:
		var frame := Transform3D(Basis(Vector3.UP,entry.y),Vector3(entry.x,0,entry.z))
		_gate(site,frame)
		site._flush(site)
	for side in [-1,1]:
		for z in [71,89,106,121]:
			if z == 121 and side > 0:
				continue
			var p := Vector3(-75+side*5.9,0,z)
			_border(site,p,5.8)
		site._flush(site)
	for x in [-18,0]:
		_border(site,Vector3(x,0,-49.5),4.1)
		site._bench(x,-46.4)
	site._flush(site)

static func _gate(site: Node3D,frame: Transform3D) -> void:
	for y in [2.91,3.49]:
		site._box(frame*Vector3(0,y,.515),Vector3(5.02,.034,.034),site.BRASS,false,frame.basis)
	for side in [-1,1]:
		var x: float = side*3.22
		var lamp := frame*Vector3(x,2.19,.69)
		site._box(frame*Vector3(x,2.2,.505),Vector3(.18,.56,.11),site.IRON,false,frame.basis)
		site._box(lamp,Vector3(.21,.39,.31),"light",false,frame.basis)
		for dy in [-.22,.22]:
			site._box(lamp+Vector3.UP*dy,Vector3(.33,.055,.4),site.TEAL,false,frame.basis)
		for dx in [-.11,.11]:
			site._box(lamp+frame.basis*Vector3(dx,0,.15),Vector3(.024,.42,.024),site.BRASS,false,frame.basis)
		var glow := OmniLight3D.new()
		glow.name = "NightLamp"
		glow.position = frame*Vector3(x,2.22,1.02)
		glow.light_color = Color("ffd292")
		glow.light_energy = 2.65
		glow.omni_range = 4.8
		glow.distance_fade_enabled = true
		glow.distance_fade_begin = 32
		site.add_child(glow,true)
		site._box(frame*Vector3(side*2.49,3.2,.515),Vector3(.04,.61,.035),site.BRASS,false,frame.basis)
		for y in [.99,2.53]:
			site._box(frame*Vector3(x,y,.48),Vector3(.85,.064,.07),site.IVORY,false,frame.basis)
		for i in 6:
			site._box(frame*Vector3(side*(i*.6+.3),3.62,.52),Vector3(.16,.16,.16),site.IVORY,false,frame.basis)

static func _border(site: Node3D,p: Vector3,length: float) -> void:
	site._box(p+Vector3.UP*.14,Vector3(1.35,.34,length),"b79976",true)
	site._box(p+Vector3.UP*.325,Vector3(1.44,.09,length+.09),site.IVORY)
	site._box(p+Vector3.UP*.385,Vector3(1.24,.045,length-.15),"493e34")
	for i in int(length*4)-1:
		var base := p+Vector3(0,.42,.27+i*.25-length*.5)
		for side in [-1,1]:
			var stem := base + Vector3(side*.32,0,0)
			var h := .18+.09*sin(i*1.37+side)
			site._box(stem+Vector3.UP*h*.5,Vector3(.6,h,.29),"447147" if i%3 else "699046")
			for k in 3:
				var tip := stem+Vector3(.18*(k-1),h,.075*cos(i*2.4+k))
				site._box(tip,Vector3(.09,.095,.12),[site.BRASS,"e68064",site.IVORY][(i/5+k)%3])
