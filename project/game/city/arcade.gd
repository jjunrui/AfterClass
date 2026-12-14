extends RefCounted

const LABELS := {
	"榕庭社区":["榕庭一舍","榕庭二舍","榕庭三舍","榕庭四舍"],
	"蓝港仓街":["冷链仓","集货仓","中转仓","港务仓"],
	"东湾会展中心":["设计展厅","艺术展厅","城市展厅","创新展厅"],
	"云港科创园":["研发一座","研发二座","孵化中心","交流中心"]
}

static func build(site: Node3D,p: Vector3,district: String,unit: int,accent: String,end: int) -> void:
	var title: String = LABELS[district][unit-1]
	var cargo := district=="蓝港仓街"
	var trim: String = site.BRASS if cargo else site.TEAL
	site._zone(title+" · 连廊",p.x,p.z,7,22)
	site.map_features.append({"title":title,"center":Vector2(p.x,p.z),"size":Vector2(23,22),"offset":Vector2.ZERO})
	site._box(p+Vector3.UP*3.15,Vector3(24,.30,23),site.IVORY,true)
	site._box(p+Vector3.UP*.033,Vector3(7,.031,22),"89766c" if cargo else "b5ac98")
	for side in [-1,1]:
		var wing := p+Vector3(7.5*side,0,0)
		_suite(site,wing,side,district,accent)
		for z in [-10,-6,-2,2,6,10]:
			site._box(p+Vector3(side*3.37,1.55,z),Vector3(.31,3,.31),site.IVORY,true)
		for z in [-11.21,11.21]:
			for dx in [-3,3]:
				site._box(wing+Vector3(dx,1.54,z),Vector3(.39,3.02,.39),site.IVORY)
			if cargo:
				site._box(wing+Vector3(0,1.39,z),Vector3(5.5,2.72,.18),trim,true)
				for j in 10:
					site._box(wing+Vector3(0,.25+j*.25,z),Vector3(5.45,.033,.22),site.IRON)
		site._box(p+Vector3(2.92*side,.058,0),Vector3(.082,.01,22),trim)
		for z in [-7,0,7]:
			site._box(p+Vector3(side*1.77,2.95,z),Vector3(.15,.085,4.9),"light")
		var entrance := p+Vector3(0,0,side*11.85)
		site._box(entrance+Vector3.UP*2.98,Vector3(7.7,.21,1.89),trim)
		site._box(entrance+Vector3(0,3.34,side*.84),Vector3(4.35,.78,.25),site.IRON)
		site._sign(title,entrance+Vector3(0,3.34,side*.98),0 if side>0 else PI,.45)
		site._box(entrance+Vector3.UP*2.86,Vector3(5.7,.04,.14),"light")
		if cargo:
			_crates(site,p+Vector3(2.41*side,0,4.3*side))
		else:
			site._bench(p.x+side*2,p.z+side*5)
			site._flowers(p+Vector3(side*1.97,0,side*6.24),side==end)
	for dz in [-5.5,5.5]:
		var lamp := OmniLight3D.new()
		lamp.name = "ArcadeLight"
		lamp.position = p+Vector3(0,2.54,dz)
		lamp.omni_range = 6.4
		lamp.light_energy = 1.65
		lamp.light_color = Color("ffe3bb")
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 18
		lamp.distance_fade_length = 12
		site.add_child(lamp,true)
	if unit%2==1:
		site._person(p+Vector3(0,.05,-10),p+Vector3(0,.05,10),false,true)

static func _suite(site:Node3D,p:Vector3,side:int,district:String,accent:String) -> void:
	site._box(p+Vector3.UP*.039,Vector3(8,.041,22),"terrazzo")
	site._box(p+Vector3(3.93*side,1.52,0),Vector3(.16,3.04,22),accent,true)
	site._box(p+Vector3(-3.94*side,2.79,0),Vector3(.17,.44,22),accent,true)
	for end in [-1,1]:
		site._box(p+Vector3(0,1.51,10.93*end),Vector3(8,3,.12),"retail_glass",true)
		site._box(p+Vector3(-3.94*side,1.3,6.36*end),Vector3(.09,2.6,9.28),"retail_glass",true)
		site._box(p+Vector3(-3.94*side,1.31,1.72*end),Vector3(.19,2.62,.13),site.IRON)
		site._box(p+Vector3(1.46*side,1.52,3.35*end),Vector3(4.93,3.03,.16),site.IVORY,true)
		site._box(p+Vector3(0,2.96,6.7*end),Vector3(4.2,.074,.27),"retail_led")
		var lamp := OmniLight3D.new()
		lamp.position = p+Vector3(0,2.43,5.4*end)
		lamp.omni_range = 8
		lamp.light_energy = 2.2
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 12
		lamp.distance_fade_length = 12
		site.add_child(lamp)
		var c := p+Vector3(.86*side,0,6.85*end)
		if district=="蓝港仓街":
			_crates(site,c)
			_crates(site,c+Vector3(1.8*side,0,-.9))
		elif district=="东湾会展中心":
			site._box(c+Vector3.UP*.49,Vector3(2,.95,2),site.IVORY,true)
			for i in 7:
				site._box(c+Vector3.UP*(1+i*.18),Vector3(1.42,.16,.75),site.BRASS,false,Basis(Vector3.UP,i*.32))
		elif district=="云港科创园":
			site._box(c+Vector3.UP*.81,Vector3(2.1,.1,4.25),site.TIMBER,true)
			for dz in [-1,1]:
				site._box(c+Vector3(0,.39,dz*1.6),Vector3(1.86,.78,.13),site.IRON,true)
				site._box(c+Vector3(0,1.22,dz),Vector3(.09,.73,1.12),site.IRON)
		else:
			site._bench(c.x,c.z)
			site._box(c+Vector3(0,.26,1.5),Vector3(2,.52,.88),site.TIMBER,true)
	site._box(p+Vector3(side*2.35,.55,0),Vector3(1.2,1.1,3.7),site.TIMBER,true)
	site._box(p+Vector3(side*2.35,1.13,0),Vector3(1.3,.09,3.78),site.IVORY)

static func _crates(site: Node3D,p: Vector3) -> void:
	for i in 3:
		var q := p+Vector3(0,.5+floori(i/2.0)*.91,[0.0,1.17,.32][i])
		site._box(q,Vector3(1.21,.90,1.09),site.TIMBER,true)
		for offset in [-.4,.4]:
			site._box(q+Vector3(0,0,offset),Vector3(1.23,.925,.06),site.IRON)
