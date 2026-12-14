extends Node

enum Mode { NATURAL, SUNNY, CLOUDY, RAIN }

const MINUTES_PER_HOUR := 60.0
const CAMPUS_LATITUDE := deg_to_rad(26.0)
const RAIN_OPEN := preload("res://assets/weather/rain-open.wav")
const RAIN_COVERED := preload("res://assets/weather/rain-covered.wav")
const THUNDER_SOUNDS := [
	preload("res://assets/weather/thunder-crack.wav"),
	preload("res://assets/weather/thunder-roll.wav"),
	preload("res://assets/weather/thunder-split.wav"),
	preload("res://assets/weather/thunder-distant.wav"),
]
const RAIN_AUDIO_GAIN := 0.029
const RAIN_THRESHOLD := 0.065
const THUNDER_INTERVAL := 30.0
const FLASH_LEAD := 2.4
const STRIKE_ANGLES := [-42.0, 24.0, -15.0, 50.0]
const THUNDER_VOLUME := [-34.0, -35.5, -34.8, -37.0]
const WEATHER_PRESETS := [
	Vector3.ZERO, Vector3(0.28, 0.0, 0.09), Vector3(0.82, 0.0, 0.26),
	Vector3(0.97, 0.86, 0.65),
]
# Hour, cloud cover, rain intensity, and mist. The endpoints match at midnight.
const FORECAST := [
	Vector4(0.0, 0.13, 0.0, 0.08),
	Vector4(4.5, 0.18, 0.0, 0.28),
	Vector4(6.1, 0.26, 0.0, 0.37),
	Vector4(8.0, 0.28, 0.0, 0.09),
	Vector4(10.7, 0.36, 0.0, 0.05),
	Vector4(12.2, 0.72, 0.0, 0.19),
	Vector4(13.7, 0.97, 0.88, 0.68),
	Vector4(14.9, 0.99, 1.0, 0.83),
	Vector4(15.7, 0.86, 0.50, 0.51),
	Vector4(16.6, 0.62, 0.0, 0.26),
	Vector4(18.05, 0.32, 0.0, 0.12),
	Vector4(20.1, 0.20, 0.0, 0.09),
	Vector4(24.0, 0.13, 0.0, 0.08),
]
var hour := 8.0
var weather_mode: int = Mode.NATURAL
var rain_strength := 0.0
var cloud_cover := 0.28
var mist := 0.09
var weather_timer := 0.0
const CHANGE_TIME := 4.5
var change_elapsed := CHANGE_TIME
var previous_sky := Vector3.ZERO
var previous_wetness := 0.0
var dry_elapsed := 15.0
var covered := false
var rain: GPUParticles3D
var shelter := preload("res://game/weather/rain_cover.gd").new()
var streak_material := ShaderMaterial.new()
var thunder: AudioStreamPlayer
var surf: AudioStreamPlayer
var outdoor_rain: AudioStreamPlayer
var sheltered_rain: AudioStreamPlayer
var rain_gain := 0.0
var play_audio := DisplayServer.get_name() != "headless"
var shelter_blend := 0.0
var thunder_sample := 0
var thunder_elapsed := 0.0
var ambient_energy := 0.83
var classroom_lights: Array[Node]
var wall_clocks: Array[Node]
var wall_clock_minute := -1
var lightning := 0.0
var cover_query := PhysicsRayQueryParameters3D.new()
var status_minute := -1
var status_text := ""
var night_lamps: Array[Node]
var lamp_energies: Array[float] = []
var lamp_glows: Array[Node3D] = []
var pavement_materials: Dictionary[ShaderMaterial, bool] = {}
var pavement_rain := -1.0
var reflections_enabled := true
var pavement_wetness := -1.0

@onready var environment: Environment = $"../WorldEnvironment".environment
@onready var sky: ShaderMaterial = environment.sky.sky_material
@onready var sun: DirectionalLight3D = $"../Sun"
@onready var moon: DirectionalLight3D = $"../Moon"
@onready var walker: CharacterBody3D = $"../Walker"

func _ready() -> void:
	environment.ssr_max_steps = 40
	cover_query.collision_mask = 1
	cover_query.exclude = [walker.get_rid()]
	night_lamps = get_parent().find_children("NightLamp*", "Light3D", true, false)
	for lamp: Light3D in night_lamps:
		lamp_energies.append(lamp.light_energy)
		lamp_glows.append(lamp.get_node_or_null("../LampGlow") as Node3D)
	for surface in get_tree().get_nodes_in_group("weather_surfaces"):
		_track_pavement(surface)
	rain = _build_rain()
	add_child(rain)
	surf = _loop_player("Shore", preload("res://assets/weather/harbor-surf.wav"))
	outdoor_rain = _loop_player("OutdoorRain", RAIN_OPEN)
	sheltered_rain = _loop_player("ShelteredRain", RAIN_COVERED)
	thunder = AudioStreamPlayer.new()
	thunder.name = "Thunder"
	add_child(thunder)
	_apply_weather()
	_index_indoor_fixtures.call_deferred()

func _track_pavement(surface: MeshInstance3D) -> void:
	var material := surface.get_active_material(0) as ShaderMaterial
	if material:
		pavement_materials[material] = true

func _index_indoor_fixtures() -> void:
	classroom_lights = get_tree().get_nodes_in_group("classroom_lighting")
	wall_clocks = get_tree().get_nodes_in_group("campus_wall_clocks")
	wall_clock_minute = -1
	_apply_weather()

func _process(delta: float) -> void:
	hour = fposmod(hour + delta / MINUTES_PER_HOUR, 24.0)
	change_elapsed = minf(CHANGE_TIME,change_elapsed+delta)
	dry_elapsed += delta
	weather_timer += delta
	var tick := .075 if change_elapsed<CHANGE_TIME else .25
	if weather_timer >= tick:
		weather_timer = fposmod(weather_timer, tick)
		_apply_weather()
	_update_thunder(delta)
	if play_audio:
		_update_weather_audio(delta)
	if rain.emitting:
		_follow_walker()

func _physics_process(_delta: float) -> void:
	shelter.update(walker)
	var was_covered := covered
	var position := walker.global_position
	cover_query.from = position + Vector3.UP * 1.63
	cover_query.to = position + Vector3.UP * 31.0
	covered = not walker.get_world_3d().direct_space_state.intersect_ray(cover_query).is_empty()
	if was_covered != covered:
		_update_rain()

func set_hour(value: float) -> void:
	hour = fposmod(value, 24.0)
	_apply_weather()

func jump_to_hour(value: float) -> void:
	set_hour(value)

func set_weather_mode(mode: int,instant := false) -> void:
	if mode < 0 or mode >= WEATHER_PRESETS.size() or (mode == weather_mode and not instant):
		return
	previous_sky = Vector3(cloud_cover,rain_strength,mist)
	previous_wetness = maxf(0.0,pavement_wetness)
	change_elapsed = CHANGE_TIME if instant else 0.0
	dry_elapsed = 15.0 if instant else 0.0
	weather_mode = mode
	_apply_weather()

func status() -> String:
	var minutes := floori(hour * 60.0 + 0.0000001) % 1440
	if minutes != status_minute:
		status_minute = minutes
		status_text = "%02d:%02d" % [minutes / 60, minutes % 60]
	return status_text

func _sample_forecast() -> Vector4:
	if weather_mode != Mode.NATURAL:
		var preset: Vector3 = WEATHER_PRESETS[weather_mode]
		return Vector4(hour, preset.x, preset.y, preset.z)
	for index in range(1, FORECAST.size()):
		var next: Vector4 = FORECAST[index]
		if hour <= next.x:
			var previous: Vector4 = FORECAST[index - 1]
			return previous.lerp(next, smoothstep(previous.x, next.x, hour))
	return FORECAST.back()

func _celestial_direction(transit: float, declination: float) -> Vector3:
	var angle := (hour - transit) * TAU / 24.0
	return Vector3(
		-cos(declination) * sin(angle),
		sin(CAMPUS_LATITUDE) * sin(declination) + cos(CAMPUS_LATITUDE) * cos(declination) * cos(angle),
		sin(CAMPUS_LATITUDE) * cos(declination) * cos(angle) - cos(CAMPUS_LATITUDE) * sin(declination)
	)

func _apply_weather() -> void:
	var clock_minute := floori(hour * MINUTES_PER_HOUR + 0.0000001)
	if clock_minute != wall_clock_minute:
		wall_clock_minute = clock_minute
		for clock in wall_clocks:
			clock.show_time(clock_minute)
	var forecast := _sample_forecast()
	if change_elapsed<CHANGE_TIME:
		var t := change_elapsed/CHANGE_TIME
		var gathering := forecast.z>previous_sky.y
		var clouds := smoothstep(0,.75,t) if gathering else smoothstep(.23,1.,t)
		var rain_mix := smoothstep(.32,1.,t) if gathering else smoothstep(0,.69,t)
		forecast.y = lerpf(previous_sky.x,forecast.y,clouds)
		forecast.z = lerpf(previous_sky.y,forecast.z,rain_mix)
		forecast.w = lerpf(previous_sky.z,forecast.w,smoothstep(0,1,t))
	cloud_cover = forecast.y
	rain_strength = forecast.z
	if rain_strength <= RAIN_THRESHOLD and (thunder_elapsed > 0.0 or thunder.playing):
		thunder_elapsed = 0.0
		thunder.stop()
		_set_lightning(0.0)
	var check_cover := rain_strength > 0.04
	if not check_cover:
		covered = false
	if check_cover != is_physics_processing():
		set_physics_process(check_cover)
	mist = forecast.w
	var solar := _celestial_direction(12.0, 0.0)
	var lunar := _celestial_direction(23.1, deg_to_rad(-14.0))
	var daylight := smoothstep(-0.21, 0.31, solar.y)
	streak_material.set_shader_parameter("sunlit",daylight)
	var twilight := smoothstep(-0.24, 0.015, solar.y) * (1.0 - smoothstep(0.055, 0.48, solar.y))
	var sunlight := smoothstep(-0.012, 0.29, solar.y)
	var overcast := smoothstep(0.40, 0.98, cloud_cover)
	var storm := smoothstep(0.08, 0.94, rain_strength)
	var darkness := 1.0 - smoothstep(-0.29, -0.08, solar.y)
	var moonlight := smoothstep(-0.01, 0.28, lunar.y) * (1.0 - overcast * 0.83)
	var golden_light := Color("#ffbb7d") if solar.x > 0.0 else Color("#ff945d")
	var sun_color := Color("#fff0d4").lerp(golden_light, twilight * 0.87)
	sun.basis = Basis.looking_at(-solar)
	sun.light_color = sun_color
	sun.light_energy = sunlight * lerpf(2.18, 0.18, overcast)
	sun.visible = sun.light_energy > 0.001
	moon.basis = Basis.looking_at(-lunar)
	moon.light_energy = moonlight * (1.0 - daylight) * 0.066
	moon.visible = moon.light_energy > 0.001
	var night_ambient := Color("#7889ac").lerp(Color("#58657e"), overcast)
	var day_ambient := Color("#d6e4fa").lerp(Color("#c0ccdf"), overcast * 0.72)
	environment.ambient_light_color = night_ambient.lerp(day_ambient, daylight)
	environment.ambient_light_sky_contribution = lerpf(0.035, 0.22, daylight)
	ambient_energy = lerpf(lerpf(0.009, 0.020, moonlight), lerpf(0.65, 0.62, storm), daylight)
	environment.ambient_light_energy = ambient_energy + lightning * (0.13 if covered else 0.23)
	var golden_hour := twilight * (1.0 - overcast)
	environment.fog_sun_scatter = .12 + golden_hour * .48
	environment.glow_intensity = .32 + golden_hour * .14 + darkness * .08
	environment.adjustment_saturation = 1.08 + golden_hour * .09 - storm * .12
	environment.adjustment_contrast = 1.0 + daylight * .035 * (1.0 - storm)
	environment.fog_density = 0.00052 + mist * 0.0028 + rain_strength * 0.0021
	environment.fog_light_energy = lerpf(lerpf(0.11, 0.20, moonlight), lerpf(0.93, 0.64, storm), daylight)
	var night_horizon := Color("#131d31").lerp(Color("#0b101c"), overcast)
	var horizon := night_horizon.lerp(Color("#b9d9f6").lerp(Color("#788598"), overcast * 0.76), daylight)
	environment.fog_light_color = horizon.lerp(Color("#d9a987"), golden_hour * 0.48)
	sky.set_shader_parameter("zenith_tint", Color("#070b16").lerp(
		Color("#2475cd").lerp(Color("#65758b"), overcast), daylight))
	sky.set_shader_parameter("horizon_tint", horizon)
	sky.set_shader_parameter("low_tint", horizon.darkened(0.30))
	var night_cloud := Color("#141d31").lerp(Color("#0b1220"), overcast)
	sky.set_shader_parameter("cloud_tint", night_cloud.lerp(
		Color("#fffdf6").lerp(Color("#535e72"), storm), daylight))
	$"../TidalBay".local_hour = hour
	$"../TidalBay".set_weather(solar, lunar, daylight, twilight, storm)
	sky.set_shader_parameter("sun_vector", solar)
	sky.set_shader_parameter("moon_vector", lunar)
	sky.set_shader_parameter("sun_tint", sun_color)
	sky.set_shader_parameter("sun_strength", smoothstep(-0.023, 0.04, solar.y) * (1.0 - 0.78 * overcast))
	sky.set_shader_parameter("twilight", twilight * (1.0 - 0.75 * overcast))
	sky.set_shader_parameter("darkness", darkness)
	sky.set_shader_parameter("cloud_cover", cloud_cover)
	sky.set_shader_parameter("storm", storm)
	var arc := hour * TAU / 24.0
	sky.set_shader_parameter("cloud_offset", Vector2(cos(arc), sin(arc)) * 2.15)
	var lamp_power := 1.0 - smoothstep(-0.08, 0.12, solar.y)
	var window_tint := Color("#8aa0cf").lerp(Color("#fff3df"), daylight)
	var window_energy := lerpf(lerpf(0.025, 0.078, moonlight), lerpf(1.36, 0.92, overcast), daylight)
	var corridor_energy := lerpf(0.18, 0.54, daylight)
	for classroom in classroom_lights:
		classroom.set_daylight(window_energy + lightning * 0.36, corridor_energy, window_tint)
	for index in range(night_lamps.size()):
		var lamp: Light3D = night_lamps[index]
		var shining := lamp_power > 0.025
		if lamp.visible != shining:
			lamp.visible = shining
		var glow := lamp_glows[index]
		if glow and glow.visible != shining:
			glow.visible = shining
		if lamp.visible:
			var energy := lamp_energies[index] * lamp_power
			if not is_equal_approx(lamp.light_energy, energy):
				lamp.light_energy = energy
	_update_rain()
	_update_pavement()

func set_quality(level: int) -> void:
	reflections_enabled = level >= 2
	environment.ssr_enabled = reflections_enabled and pavement_wetness > 0.52
	environment.ssao_enabled = level >= 1
	environment.glow_enabled = level >= 1
	sun.directional_shadow_max_distance = [66.0, 88.0, 108.0][level]
	# Moonlight is subtle. Keep shadow detail close to the player and let
	# local lamps light distant landmarks.
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_split_1 = .27
	moon.directional_shadow_max_distance = [36.0, 52.0, 68.0][level]
	rain.amount = [960, 1560, 2160][level]

func _update_pavement() -> void:
	# Pavement dries gradually after the rain rate has fallen back to zero.
	var wetness := smoothstep(12.75, 14.5, hour) * (1.0 - smoothstep(15.15, 18.3, hour))
	if weather_mode != Mode.NATURAL:
		wetness = rain_strength
	if dry_elapsed<15.0:
		var progress := smoothstep(.0,15.0,dry_elapsed) if wetness<previous_wetness else smoothstep(.0,CHANGE_TIME,change_elapsed)
		wetness = lerpf(previous_wetness,wetness,progress)
	if is_equal_approx(pavement_wetness, wetness) and is_equal_approx(pavement_rain, rain_strength):
		return
	# Trace reflections only while there is standing water.
	environment.ssr_enabled = reflections_enabled and wetness > 0.52
	pavement_wetness = wetness
	pavement_rain = rain_strength
	for material in pavement_materials:
		material.set_shader_parameter("wetness", wetness)
		material.set_shader_parameter("rain_rate", rain_strength)

func _update_thunder(delta: float) -> void:
	if rain_strength <= RAIN_THRESHOLD:
		return
	thunder_elapsed += delta
	if thunder_elapsed >= THUNDER_INTERVAL:
		thunder_elapsed = fposmod(thunder_elapsed, THUNDER_INTERVAL)
		thunder.stream = THUNDER_SOUNDS[thunder_sample]
		thunder.volume_db = THUNDER_VOLUME[thunder_sample] - (4.0 if covered else 0.0)
		if play_audio:
			thunder.play()
		thunder_sample = (thunder_sample + 1) % THUNDER_SOUNDS.size()
	var age := thunder_elapsed - (THUNDER_INTERVAL - FLASH_LEAD)
	var strength := 0.0
	if age >= 0.0 and age < 0.67:
		if lightning == 0.0:
			var angle := deg_to_rad(STRIKE_ANGLES[thunder_sample])
			sky.set_shader_parameter("strike_direction", Vector3(sin(angle), 0.0, -cos(angle)))
			sky.set_shader_parameter("strike_seed", STRIKE_ANGLES[thunder_sample])
		strength = 0.78 * exp(-age * 9.0) + 0.44 * exp(-pow((age - 0.17) / 0.055, 2.0))
	_set_lightning(strength)

func _set_lightning(strength: float) -> void:
	if strength != lightning:
		lightning = strength
		sky.set_shader_parameter("lightning", lightning)
		environment.ambient_light_energy = ambient_energy + lightning * (0.13 if covered else 0.23)

func _loop_player(label: String, asset: AudioStreamWAV) -> AudioStreamPlayer:
	var stream := asset.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer.new()
	player.name = label
	player.stream = stream
	player.volume_db = -70.0
	add_child(player)
	return player

func _update_weather_audio(delta: float) -> void:
	var shore := smoothstep(136.0, 162.0, walker.global_position.z)
	if shore > 0.001:
		if not surf.playing:
			surf.play()
		surf.volume_db = linear_to_db(shore * lerpf(.031, .019, rain_strength))
	elif surf.playing:
		surf.stop()
	var target := RAIN_AUDIO_GAIN * smoothstep(0.025, 1.0, rain_strength)
	rain_gain = lerpf(rain_gain, target, 1.0 - exp(-delta * 2.8))
	shelter_blend = lerpf(shelter_blend, 1.0 if covered else 0.0, 1.0 - exp(-delta * 4.2))
	if target > 0.001 and not outdoor_rain.playing:
		outdoor_rain.play()
		sheltered_rain.play()
	outdoor_rain.volume_db = linear_to_db(maxf(0.0003, rain_gain * (1.0 - shelter_blend)))
	sheltered_rain.volume_db = linear_to_db(maxf(0.0003, rain_gain * shelter_blend * 0.44))
	if target < 0.001 and rain_gain < 0.001 and outdoor_rain.playing:
		outdoor_rain.stop()
		sheltered_rain.stop()

func _update_rain() -> void:
	rain.amount_ratio = rain_strength
	var outdoors := rain_strength > RAIN_THRESHOLD
	if outdoors:
		_follow_walker()
	rain.emitting = outdoors
	rain.visible = outdoors

func _follow_walker() -> void:
	rain.global_position = walker.global_position + Vector3.UP * 7.7

func _build_rain() -> GPUParticles3D:
	var drops := GPUParticles3D.new()
	drops.name = "Rain"
	drops.emitting = false
	drops.amount = 2160
	drops.lifetime = 1.26
	drops.local_coords = false
	drops.visibility_aabb = AABB(Vector3(-15, -22, -15), Vector3(30, 33, 30))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(9.6, 0.50, 9.6)
	motion.direction = Vector3(0.19, -1.0, 0.08)
	motion.spread = 4.0
	motion.initial_velocity_min = 9.2
	motion.initial_velocity_max = 12.8
	motion.gravity = Vector3(0.0, -6.5, 0.0)
	drops.process_material = motion
	streak_material.shader = preload("res://game/weather/rain_streak.gdshader")
	streak_material.set_shader_parameter("cover",shelter.texture)
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var streak := BoxMesh.new()
	streak.size = Vector3(0.008, 0.29, 0.008)
	streak.material = streak_material
	drops.draw_pass_1 = streak
	return drops
