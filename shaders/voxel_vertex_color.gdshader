shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.92;
	if (COLOR.b > 0.72 && COLOR.g > 0.55) {
		EMISSION = COLOR.rgb * 0.18;
	}
}
