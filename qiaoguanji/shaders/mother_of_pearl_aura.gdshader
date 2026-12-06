shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float hue_strength : hint_range(0.0, 1.0) = 0.52;
uniform float flow_speed : hint_range(0.0, 2.0) = 0.25;
uniform float phase_offset = 0.0;

varying vec4 canvas_tint;

void vertex() {
	canvas_tint = COLOR;
}

vec3 nacre(float phase) {
	vec3 ivory = vec3(1.00, 0.94, 0.80);
	vec3 celadon = vec3(0.65, 0.85, 0.80);
	vec3 rose = vec3(0.90, 0.70, 0.70);
	vec3 amber = vec3(0.99, 0.74, 0.45);
	vec3 lotus = vec3(0.73, 0.67, 0.87);
	float p = fract(phase) * 5.0;
	float w = smoothstep(0.0, 1.0, fract(p));
	if (p < 1.0) { return mix(ivory, celadon, w); }
	if (p < 2.0) { return mix(celadon, rose, w); }
	if (p < 3.0) { return mix(rose, amber, w); }
	if (p < 4.0) { return mix(amber, lotus, w); }
	return mix(lotus, ivory, w);
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	float luminance = max(ink.r, max(ink.g, ink.b));
	float phase = UV.x * 0.74 + UV.y * 0.33 + sin(UV.y * 11.0 + TIME * 0.6) * 0.095;
	phase += TIME * flow_speed + phase_offset;
	vec3 pigment = mix(ink.rgb, nacre(phase) * luminance, hue_strength);
	float feather = smoothstep(0.0, 0.09, min(UV.x, 1.0 - UV.x))
		* smoothstep(0.0, 0.09, min(UV.y, 1.0 - UV.y));
	float breath = 0.89 + 0.11 * sin(TIME * 1.5 + phase_offset * 6.283);
	COLOR = vec4(pigment * canvas_tint.rgb, ink.a * canvas_tint.a * breath * feather);
}
