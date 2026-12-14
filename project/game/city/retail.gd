extends RefCounted

const H := 4.8
const METAL := "293c43"
const STONE := "ded7c6"
const OAK := "af7043"
const GOLD := "bf9353"
const GLASS := "retail_glass"
const SHOPS := [
	["潮流服饰","城市运动","旅行装备","生活家居","数码体验","花艺工坊"],
	["海湾书店","唱片空间","美术用品","儿童读物","艺术书屋","文创集合"],
	["港式茶餐厅","云顶咖啡","手作面馆","海岸烘焙","果汁工坊","星湾餐厅"]]
const GOODS := ["b94c32","567786","d5a454","6a8863","774751","f3dfb7"]
var site: Node3D
var base: Vector3
var half: float
var depth: float

func build(bay: Node3D,x: float,z: float,w: float,d: float,title: String) -> void:
	site = bay
	base = Vector3(x,0,z)
	var mall := title=="星湾商城"
	half = 30 if mall else 21
	depth = 20 if mall else 18
	site._flush(site)
	site._district_paving(base,Vector3(w,.07,d),false,true)
	box(0,-.047,0,half*2,.20,depth*2,"terrazzo",true)
	for level in (3 if mall else 1):
		var y := level*H
		_shell(y,title)
		if mall:
			_gallery(level)
		else:
			_market()
		site._flush(site)
	_roof(3*H if mall else H,mall)
	site._flush(site)

func box(x:float,y:float,z:float,w:float,h:float,d:float,color:String,solid:=false) -> void:
	site._box(base+Vector3(x,y,z),Vector3(w,h,d),color,solid)

func _lamp(x:float,y:float,z:float,power:float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = base+Vector3(x,y,z)
	lamp.light_color = Color("ffe9cd")
	lamp.light_energy = power
	lamp.omni_range = 10.8
	lamp.omni_attenuation = .72
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 23
	lamp.distance_fade_length = 16
	site.add_child(lamp)

func _shell(y:float,title:String) -> void:
	for side: int in [-1,1]:
		box(side*half,y+2.4,0,.27,H,depth*2,STONE,true)
		for z in range(-15,16,5):
			box(side*(half+.17),y+2.32,z,.39,4.64,.38,OAK)
		for end: int in [-1,1]:
			var front := depth*end
			var gap := 4.0 if y==0 else 0.0
			var cx := (half+gap)*.5*side
			box(cx,y+2,front,half-gap,4,.095,GLASS,true)
			box(cx,y+.21,front,half-gap,.42,.31,METAL)
			box(cx,y+3.1,front,half-gap,.073,.23,METAL)
			for i in range(int(gap) if gap>0 or side>0 else 2,int(half),2):
				box(side*i,y+2,front,.095,4,.215,METAL)
				if i>9:
					box(side*i,y+2.12,front+end*.31,.12,3.75,.51,OAK)
					box(side*i,y+2.12,front+end*.56,.13,3.75,.036,GOLD)
			box(side*(half-.21),y+2,front,.42,4,.55,STONE)
		var edge := side*depth
		box(0,y+4.29,edge,half*2+.6,.95,.74,STONE,true)
		box(0,y+3.88,edge+side*.39,half*2,.092,.11,GOLD)
		if y==0:
			box(0,3.46,edge+side*1.44,17,.23,3.55,METAL)
			for i in 5:
				box(0,3.33,edge+side*(.53+i*.56),15,.04,.075,"retail_led")
			box(0,4.34,edge+side*2.95,14,1.62,.37,"185955")
			site._sign(title,base+Vector3(0,4.33,edge+side*3.15),0 if side>0 else PI,.92)
			for dx in [-6,6]:
				box(dx,1.72,edge+side*2.64,.24,3.42,.24,METAL,true)
		for dz in [-13,0,13]:
			box(side*11,y+2.37,dz,.64,4.74,.64,STONE,true)
			box(side*11,y+.33,dz,.71,.66,.71,METAL)
			box(side*11,y+4.29,dz,.97,.25,.97,GOLD)
			_lamp(side*10,y+3.69,dz,2.5)
			box(side*10,y+4.43,dz,1.3,.07,1.3,"retail_led")
			box(side*10,y+4.56,dz,1.41,.22,1.41,METAL)
		_lamp(0,y+3.86,side*13,2.4)
		box(0,y+4.42,side*13,8,.08,.22,"retail_led")
		box(0,y+4.55,side*13,8.2,.23,.34,METAL)
		for i in 12:
			box(side*(5+i*.42),y+4.51,side*13,.14,.28,11.9,OAK)

func _roof(y:float,mall:bool) -> void:
	if not mall:
		box(0,y,0,half*2+.6,.38,depth*2+.6,STONE,true)
		return
	for side: int in [-1,1]:
		box(side*20,y,0,20,.38,40,STONE,true)
		box(0,y,side*15,20,.38,10,STONE,true)
		box(side*10,y+.37,0,.36,.64,20,METAL)
		box(0,y+.37,side*10,20,.64,.36,METAL)
	box(0,y+.58,0,20,.09,20,GLASS,true)
	for i in range(-10,11,2):
		box(i,y+.53,0,.12,.26,20,METAL)
		box(0,y+.51,i,20,.22,.12,METAL)
		if i%4==0:
			site._beam(base+Vector3(-10,y-.08,i),base+Vector3(0,y-1.3,i),.12,STONE)
			site._beam(base+Vector3(10,y-.08,i),base+Vector3(0,y-1.3,i),.12,STONE)
			box(0,y-.44,i,.09,1.75,.09,GOLD)
	for i in 12:
		var angle := i*TAU/12
		var x := 3.4*cos(angle)
		var z := 3.4*sin(angle)
		var drop := 3.4+1.6*sin(2*angle)
		box(x,y+.48-drop*.5,z,.03,drop,.03,METAL)
		box(x,y+.05-drop,z,.12,1.06,.12,"retail_led")

func _gallery(level:int) -> void:
	var y := level*H
	var zone := preload("res://game/world/place_zone.gd").new()
	zone.title = ["星湾商城 · 1F 生活馆","星湾商城 · 2F 书艺廊","星湾商城 · 3F 美食街"][level]
	zone.size = Vector3(60,H,40)
	zone.position = base+Vector3.UP*(y+1.8)
	site.add_child(zone)
	if level>0:
		# A plain soffit hides the tiled underside of the floor slab.
		for edge: int in [-1,1]:
			box(edge*19.5,y-.347,0,20.97,.055,39.9,STONE)
			box(0,y-.347,edge*13.5,18,.055,12.98,STONE)
	for side: int in [-1,1]:
		if level>0:
			box(side*19.5,y-.16,0,21,.32,40,"terrazzo",true)
			box(0,y-.16,side*13.5,18,.32,13,"terrazzo",true)
			box(side*9,y+.55,0,.08,1.1,14,GLASS,true)
			box(side*9,y+1.12,0,.14,.075,14,GOLD)
			box(0,y+.55,side*7,10.8,1.1,.08,GLASS,true)
			box(0,y+1.12,side*7,10.8,.075,.14,GOLD)
			box(side*9,y-.15,0,.15,.35,14,OAK)
			box(0,y-.15,side*7,18,.35,.15,OAK)
			if level==2:
				box(side*7.2,y+.55,side*7,3.6,1.1,.1,GLASS,true)
				box(side*7.2,y+1.12,side*7,3.6,.08,.15,GOLD)
		if level<2:
			_stairs(side,y)
		if level==0:
			for end: int in [-1,1]:
				box(side*3.7,.37,end*4.6,2.8,.74,1.34,OAK,true)
				for i in 6:
					site._box(base+Vector3(side*3.7+i*.39-.975,.92,end*4.6),Vector3(.91,.84,1.18),"fruit/608053")
		for i in 3:
			_store(side,y,(i-1)*12,SHOPS[level][i+(3 if side>0 else 0)],level)
		for z in [-6,6]:
			box(side*22.5,y+2.25,z,15,4.5,.2,STONE,true)

func _stairs(side:int,y:float) -> void:
	var x := side*7.2
	var angle := atan(H/14)*side
	var slope := Basis(Vector3.RIGHT,angle)
	var run := Vector2(14,H).length()
	var middle := base+Vector3(x,y+H*.5,0)
	site._block(middle-slope.y*.12,Vector3(3.6,.24,run),slope)
	for j in 32:
		var z := side*(7-(j+.5)*14/32)
		box(x,y+(j+1)*H/32-.12,z,3.56,.24,14.0/32,OAK)
		box(x,y+(j+1)*H/32+.004,z+side*.19,3.54,.01,.047,GOLD)
	for edge in [-1,1]:
		var at := middle+Vector3(edge*1.74,0,0)
		site._box(at+Vector3.UP*.5,Vector3(.1,1.09,run),GLASS,true,slope)
		site._box(at+Vector3.UP*1.05,Vector3(.15,.096,run),METAL,false,slope)
		site._box(at-Vector3.UP*.14,Vector3(.16,.35,run),METAL,false,slope)

func _store(side:int,y:float,z:float,title:String,level:int) -> void:
	var x := side*15
	for end: int in [-1,1]:
		box(x,y+1.74,z+end*4, .09,3.48,4,GLASS,true)
		box(x,y+1.74,z+end*2,.24,3.48,.15,METAL)
		box(side*23,y+4.38,z+end*3,12,.12,.21,"retail_led")
		box(side*23,y+4.53,z+end*3,12.2,.23,.32,METAL)
	box(x,y+3.98,z,.45,1.04,11.98,METAL,true)
	site._sign(title,base+Vector3(x-side*.24,y+3.97,z),-side*PI/2,.51)
	_lamp(side*22,y+3.77,z,3.7)
	for end: int in [-1,1]:
		if level==2:
			for dx in [18,23,27]:
				_dining(side*dx,y,z+end*3,SHOPS[2].find(title))
		elif level==0:
			for dx in [19,25]:
				_display(side*dx,z+end*3,title)
		else:
			for dx in [19,25]:
				_shelf(side*dx,y,z+end*3,level==1,dx+int(z))
	box(side*28,y+.54,z,1,1.08,3.1,OAK,true)
	box(side*28,y+1.12,z,1.19,.09,3.22,STONE)
	box(side*28,y+1.39,z,.16,.47,.66,METAL)
	if level==2:
		_counter(side,y,z,title)

func _counter(side:int,y:float,z:float,title:String) -> void:
	var index := SHOPS[2].find(title)
	var dishes := [["菠萝包","冻奶茶"],["拿铁","手冲咖啡"],["牛肉面","拌面"],
		["可颂","吐司"],["鲜橙汁","青柠茶"],["意面","烩饭"]]
	var turn := -side*PI/2
	for i in range(-14,15):
		box(side*29.78,y+2.25,z+i*.35,.18,4.5,.31,OAK)
	box(side*29.62,y+2.72,z,.19,1.49,6.76,METAL)
	site._sign(title,base+Vector3(side*29.51,y+2.93,z),turn,.42)
	for end: int in [-1,1]:
		var dz := z+end*1.97
		site._sign(dishes[index][(end+1)/2],base+Vector3(side*29.51,y+2.66,dz),turn,.32)
		box(side*29.49,y+2.72,z+end*1.08,.05,1.21,.035,GOLD)
		box(side*28,y+.54,dz,1,1.08,.87,OAK,true)
		box(side*28,y+1.12,z+end*2.01,1.19,.09,.8,STONE)
		for j in 4:
			box(side*28,y+1.19+j*.045,z+end*1.72,.24,.044,.24,"round/eee7d6")
	for i in range(-11,12):
		box(side*27.48,y+.54,z+i*.20,.056,.95,.048,GOLD)
	box(side*27.45,y+1.045,z,.06,.032,4.69,"retail_led")

func _display(x:float,z:float,title:String) -> void:
	if title in ["潮流服饰","城市运动"]:
		box(x,.12,z,3.22,.24,1.13,STONE,true)
		for edge in [-1,1]:
			box(x+edge*1.43,1,z,.055,1.78,.055,GOLD)
		box(x,1.85,z,2.93,.06,.06,GOLD)
		site._block(base+Vector3(x,1,z),Vector3(2.91,1.72,.62))
		for i in 10:
			var dx := x-1.17+i*.26
			var tint: String = GOODS[posmod(i/2+int(z),6)]
			box(dx,1.71,z,.021,.28,.021,METAL)
			box(dx,1.16,z,.123,.88,.48,tint)
			box(dx,1.48,z,.156,.24,.72,tint)
			box(dx,1.62,z,.11,.12,.18,tint)
	elif title=="生活家居":
		box(x,.31,z,3.3,.62,1.43,"607574",true)
		box(x,.92,z-.59,3.3,.62,.25,"607574",true)
		for edge in [-1,1]:
			box(x+edge*1.51,.75,z,.28,.35,1.4,"607574")
			box(x+edge*.89,.93,z-.3,.62,.63,.29,GOLD)
	elif title=="数码体验":
		box(x,.49,z,2.87,.98,.88,OAK,true)
		box(x,1,z,3.23,.11,1.29,STONE)
		for i in [-1,0,1]:
			box(x+i,1.18,z,.13,.25,.13,METAL)
			box(x+i,1.47,z,.79,.44,.058,METAL)
			box(x+i,1.47,z+.032,.74,.39,.012,"567e95")
			box(x+i,1.07,z+.37,.49,.034,.18,METAL)
	elif title=="花艺工坊":
		box(x,.41,z,3,.82,1.12,OAK,true)
		for i in 5:
			var dx := x-1.18+.59*i
			box(dx,1,z,.4,.39,.4,STONE)
			box(dx,1.34,z,.67,.63,.66,"fruit/417454")
			for j in 5:
				box(dx+.24*cos(j*1.257),1.55,z+.24*sin(j*1.257),.19,.21,.18,"fruit/"+GOODS[i])
	else:
		_shelf(x,0,z,false,int(x+z))

func _dining(x:float,y:float,z:float,index:int) -> void:
	var fabric: String = ["487164","815649","435866","9c6047","648151","345865"][index]
	box(x,y+3.59,z,.028,1.68,.028,METAL)
	box(x,y+2.71,z,.21,.16,.21,"round/293c43")
	box(x,y+2.57,z,.59,.19,.59,"round/"+fabric)
	box(x,y+2.47,z,.55,.035,.55,"round/retail_led")
	box(x,y+.95,z,.19,.19,.125,STONE)
	box(x,y+1.068,z,.114,.054,.017,"fffbed")
	box(x,y+.81,z,1.68,.09,1.08,OAK,true)
	box(x,y+.4,z,.27,.8,.27,METAL,true)
	for side: int in [-1,1]:
		box(x,y+.26,z+side*.86,1.55,.52,.55,OAK,true)
		box(x,y+.74,z+side*1.09,1.55,.49,.1,fabric)
		for j in [-1,1]:
			box(x+j*.384,y+.52,z+side*.83,.75,.11,.45,fabric)
			box(x+j*.384,y+.79,z+side*1.03,.75,.43,.088,fabric)
		var px := x+side*.39
		var pz := z+side*.235
		box(px,y+.86,pz,.65,.01,.39,"c9aa7c")
		box(px,y+.88,pz,.3,.032,.3,"round/fff6e1")
		if posmod(int(x+z)+side,3)!=0:
			box(px,y+.934,pz,.218,.09,.218,"fruit/d6a15d")
			box(px+.05,y+.972,pz,.104,.063,.08,"fruit/629147")
		box(px+.22,y+.943,pz,.106,.157,.106,"round/eee7d6")
		box(px+.22,y+1.023,pz,.088,.005,.088,"round/653a24")
		for dx in [-.23,-.20]:
			box(px+dx,y+.873,pz,.012,.014,.26,METAL)

func _shelf(x:float,y:float,z:float,books:bool,seed_value:int) -> void:
	var levels := 5 if books else 3
	var h := levels*.38
	box(x,y+h*.5,z,3,h,.95,OAK,true)
	for row in levels:
		var top := y+row*.38+.12
		box(x,top,z,3.25,.064,1.44,STONE)
		for j in 7:
			var height := .17+.031*posmod(j*5+row+seed_value,5)
			var shade: String = GOODS[posmod(j*3+row*5+seed_value+j/3,6)]
			box(x-1.29+j*.43,top+.032+height*.5,z,.39,height,1.28,shade)
			if books:
				box(x-1.29+j*.43,top+.15,z,.31,.037,1.29,STONE)
	box(x,y+h+.09,z,3.24,.1,1.41,STONE)

func _market() -> void:
	for side: int in [-1,1]:
		for dx in [5,11,17]:
			for dz in [-9,-3,3]:
				_shelf(side*dx,0,dz,true,dx+dz)
			for dz in [-12,0,12]:
				box(side*dx,4.48,dz,3.55,.08,.24,"retail_led")
				box(side*dx,4.57,dz,3.68,.12,.36,METAL)
			box(side*dx,.51,13,1.48,1.02,3.7,METAL,true)
			box(side*dx,1.05,13,1.55,.07,3.74,"97aaa0")
			box(side*dx,1.32,13.9,.56,.54,.13,METAL)
			box(side*dx,1.093,12.66,1.18,.04,2.47,"303435")
			for edge in [-1,1]:
				box(side*dx+edge*.62,1.13,12.66,.055,.11,2.52,"bac2ba")
			box(side*dx,1.104,14.35,.47,.048,.27,METAL)
			for key in 8:
				box(side*dx-.17+key*.048,1.13,14.35,.032,.009,.19,"9baba6")
			box(side*dx,1.35,13.98,.48,.32,.03,"76bba6")
			box(side*dx,2.01,11.45,.07,1.86,.07,METAL)
			box(side*dx,2.85,11.45,1.09,.66,.12,"185955")
			site._sign(str(dx/6+1+(3 if side>0 else 0)),base+Vector3(side*dx,2.84,11.53),0,.38)
			box(side*dx,.47,8,3.6,.94,2.35,OAK,true)
			for i in 8:
				for j in 5:
					box(side*dx+i*.41-1.44,1.07+.035*sin(i+j),8+j*.4-.8,.38,.34,.39,"fruit/"+["c54325","ed9c2c","82a549"][dx/6])
			box(side*dx,1.41,8,1.6,.38,.11,METAL)
			box(side*dx,1.09,8,.045,.34,.05,METAL)
			for edge in [-1,1]:
				box(side*dx,1,8+edge*1.14,3.61,.15,.082,GOLD)
			for i in 11:
				box(side*dx-1.65+i*.33,.48,9.18,.034,.87,.031,"70452f")
			site._sign(["鲜果","柑橘","青梨"][dx/6],base+Vector3(side*dx,1.41,8.07),0,.22)
		for i in 8:
			var x := side*(3.8+i*2.05)
			box(x,1.34,-15,2,2.68,1.52,METAL,true)
			box(x,1.36,-14.2,1.86,2.1,.068,GLASS)
			for row in 4:
				box(x,.51+row*.47,-14.15,1.82,.067,.27,"retail_led")
				for k in 5:
					box(x-.7+k*.35,.72+row*.47,-14.16,.24,.32,.23,GOODS[(row+k+i)%6])
			box(x,1.32,-13.99,1.88,2.14,.04,GLASS)
			box(x+.78,1.31,-13.94,.05,.59,.07,STONE)
		for z in [-10,0,10]:
			_lamp(side*18,3.74,z,3.1)
		for i in 3:
			box(side*8,3.34,i*6-9,4.25,.69,.12,"185955")
			for dx in [-1,1]:
				box(side*8+dx,4.15,i*6-9,.025,1.04,.025,METAL)
			site._sign(["饮品 · 茶咖","米面 · 粮油","零食 · 烘焙"][i],base+Vector3(side*8,3.34,i*6-8.93),0,.39)

static func materials(site:Node3D) -> void:
	if not site.finishes.has(GLASS):
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(.39,.69,.76,.19)
		glass.roughness = .095
		glass.metallic = .28
		glass.rim_enabled = true
		glass.rim = .68
		site.finishes[GLASS] = glass
		var tile := StandardMaterial3D.new()
		tile.albedo_color = Color("e3dace")
		tile.albedo_texture = preload("res://assets/materials/paving.png")
		tile.uv1_world_triplanar = true
		tile.uv1_triplanar = true
		tile.uv1_scale = Vector3.ONE*.21
		tile.roughness = .3
		site.finishes["terrazzo"] = tile
		var led := StandardMaterial3D.new()
		led.albedo_color = Color("fff2d7")
		led.emission_enabled = true
		led.emission = Color("fff1d7")
		led.emission_energy_multiplier = 2.4
		site.finishes["retail_led"] = led
