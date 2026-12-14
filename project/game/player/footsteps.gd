extends AudioStreamPlayer

# Keep the cadence local to the listener. Replicas receive velocity from the host.
enum Surface { STONE, PLANKS, WET }
const RATE := 22050
var clips: Array[AudioStreamWAV] = []
var stride := 0.0
var last_speed_y := 0.0
var serial := -1
var rng := RandomNumberGenerator.new()
@onready var walker: CharacterBody3D = get_parent()
@onready var sky: Node = walker.get_parent().get_node_or_null("CampusWeather")

func _ready() -> void:
	rng.seed = 8152
	for surface in 3:
		clips.append(_sample(surface))
	max_polyphony = 2

func _sample(surface: int) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = RATE
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	pcm.resize(int(RATE*.26)*2)
	var bass := 0.0
	var grit := 0.0
	for i in pcm.size()/2:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.0,1.0)
		bass = lerpf(bass,noise,.048)
		grit = lerpf(grit,noise,.32)
		var heel := bass*1.7*exp(-32*t)
		var toe := maxf(0.0,t-.054)
		var scuff := grit*.33*toe*68*exp(-44*toe)
		var impact := .23*sin(TAU*(112.0-85*t)*t)*exp(-38*t)
		if surface == Surface.PLANKS:
			impact += (.15*sin(173*TAU*t)+.09*sin(267*TAU*t))*exp(-24*t)
		elif surface == Surface.WET:
			scuff += noise*.14*toe*53*exp(-35*toe)
		var value := (heel+scuff+impact)*smoothstep(0,.004,t)*(1.0-smoothstep(.21,.26,t))
		pcm.encode_s16(i*2,roundi(clampf(value,-1,1)*32767))
	clip.data = pcm
	return clip

func _physics_process(delta: float) -> void:
	var grounded: bool = absf(walker.velocity.y)<.05 if walker.replica else walker.is_on_floor()
	var blocked: bool = walker.riding or walker.active_lift != null or walker.frozen or walker.position_locked
	if serial != walker.travel_serial or blocked or not walker.local_view:
		serial = walker.travel_serial
		stride = 0.0
		last_speed_y = 0.0
		return
	var landing := grounded and last_speed_y < -3.4
	last_speed_y = walker.velocity.y
	var speed := Vector2(walker.velocity.x,walker.velocity.z).length()
	if not grounded or speed < .28:
		stride = 0.0
	else:
		stride += speed * delta
	var intensity := smoothstep(2.7,5.35,speed)
	if not landing and stride < lerpf(1.36,1.69,intensity):
		return
	stride = 0.0
	var surface := Surface.STONE
	if walker.global_position.z >= 160.0:
		surface = Surface.PLANKS
	if sky and sky.rain_strength > .12 and not sky.covered:
		surface = Surface.WET
	stream = clips[surface]
	pitch_scale = rng.randf_range(.93,1.07) * (.85 if landing else 1.0)
	volume_db = -22.0 if landing else lerpf(-29.0,-24.0,intensity)
	play()
