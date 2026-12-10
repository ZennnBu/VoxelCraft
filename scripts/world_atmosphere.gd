extends Node

var environment: Environment
var sun: DirectionalLight3D
var elapsed := 0.0
var day_length := 900.0
var weather_clock := 0.0
var weather := "Clear"
var dimension := "Overworld"
var day_number := 1

func configure(target_environment: Environment, target_sun: DirectionalLight3D) -> void:
	environment = target_environment
	sun = target_sun
	set_process(true)

func set_dimension(value: String) -> void:
	dimension = value

func _process(delta: float) -> void:
	if environment == null or sun == null:
		return
	elapsed += delta
	day_number = floori(elapsed / day_length) + 1
	weather_clock += delta
	if weather_clock >= 150.0:
		weather_clock = 0.0
		var choices := ["Clear", "Cloudy", "Misty", "Rain"]
		weather = choices[randi() % choices.size()]
	var phase := fposmod(elapsed, day_length) / day_length
	var fog_target := weather == "Misty" or weather == "Rain"
	environment.fog_enabled = fog_target
	if fog_target:
		environment.fog_light_color = Color(0.55, 0.62, 0.68)
		environment.fog_density = 0.012 if weather == "Misty" else 0.004
	else:
		environment.fog_density = 0.0
	var daylight := maxf(0.0, sin(phase * TAU - PI * 0.5))
	if dimension == "Hell":
		daylight = 0.28 + daylight * 0.22
	elif dimension == "Deepwild":
		daylight = 0.08 + daylight * 0.12
	elif dimension == "Skyreach":
		daylight = 0.35 + daylight * 0.65
	var weather_factor := 1.0
	if weather == "Cloudy":
		weather_factor = 0.72
	elif weather == "Misty":
		weather_factor = 0.58
	sun.light_energy = (0.08 + daylight * 1.2) * weather_factor
	environment.ambient_light_energy = 0.18 + daylight * 0.55
	if environment.sky != null and environment.sky.sky_material is ProceduralSkyMaterial:
		var sky := environment.sky.sky_material as ProceduralSkyMaterial
		var night := 1.0 - daylight
		sky.sky_top_color = Color(0.025, 0.045, 0.12).lerp(Color(0.12, 0.32, 0.62), daylight)
		sky.sky_horizon_color = Color(0.07, 0.09, 0.17).lerp(Color(0.65, 0.78, 0.9), daylight)
		if weather == "Misty":
			sky.sky_horizon_color = sky.sky_horizon_color.lerp(Color(0.62, 0.66, 0.68), 0.48)
		if dimension == "Hell":
			sky.sky_top_color = Color(0.20, 0.035, 0.045).lerp(Color(0.42, 0.08, 0.04), daylight)
			sky.sky_horizon_color = Color(0.32, 0.07, 0.06).lerp(Color(0.72, 0.16, 0.07), daylight)
		elif dimension == "Deepwild":
			sky.sky_top_color = Color(0.008, 0.018, 0.03)
			sky.sky_horizon_color = Color(0.035, 0.09, 0.11)
		elif dimension == "Skyreach":
			sky.sky_top_color = Color(0.12, 0.20, 0.42).lerp(Color(0.24, 0.42, 0.72), daylight)
			sky.sky_horizon_color = Color(0.42, 0.50, 0.68).lerp(Color(0.78, 0.84, 0.98), daylight)


func get_status() -> String:
	var phase := fposmod(elapsed, day_length) / day_length
	var phase_name := "Night"
	if phase >= 0.20 and phase < 0.43:
		phase_name = "Morning"
	elif phase >= 0.43 and phase < 0.68:
		phase_name = "Day"
	elif phase >= 0.68 and phase < 0.82:
		phase_name = "Evening"
	return "Day %d • %s • %s" % [day_number, phase_name, weather]
