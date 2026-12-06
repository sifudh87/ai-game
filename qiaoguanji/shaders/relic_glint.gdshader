shader_type canvas_item;
render_mode unshaded;

uniform float pearlescence : hint_range(0.0, 1.0) = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 0.48;
uniform float phase_offset = 0.0;

varying vec4 canvas_tint;

void vertex() {
	canvas_tint = COLOR;
}

void fragment() {
	vec4 relic = texture(TEXTURE, UV);
	float cycle = fract(TIME * 0.36 + phase_offset);
	float movement = clamp(cycle / 0.64, 0.0, 1.0);
	float band = abs(UV.x + UV.y * 0.38 - mix(-0.35, 1.72, movement));
	float light = 0.66 * exp(-band * band * 95.0) + 0.34 * exp(-band * band * 970.0);
	float envelope = smoothstep(0.04, 0.20, movement) * (1.0 - smoothstep(0.70, 1.0, movement));
	float inside = smoothstep(0.15, 0.86, relic.a);
	vec3 jade = vec3(0.69, 0.89, 0.84);
	vec3 rose = vec3(0.92, 0.73, 0.80);
	vec3 pearl = mix(jade, rose, 0.5 + 0.5 * sin(UV.y * 8.0 - TIME * 0.65));
	vec3 tint = mix(vec3(1.00, 0.87, 0.58), pearl, pearlescence);
	vec3 lit = 1.0 - (1.0 - relic.rgb) * (1.0 - tint * light * envelope * inside * strength);
	COLOR = vec4(lit * canvas_tint.rgb, relic.a * canvas_tint.a);
}
