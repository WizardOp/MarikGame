shader_type spatial;
render_mode cull_disabled;

uniform vec4 tint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float grain_strength = 0.1;
uniform float paving = 0.0;
uniform float height_offset = 0.0;
varying vec3 world_position;

float noise_at(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	VERTEX.y += height_offset;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float grains = noise_at(floor(world_position * 7.0));
	float panel = noise_at(floor(world_position / 2.7));
	float pattern = 0.95 + (grains * 0.42 + panel - 0.55) * grain_strength;
	if (paving > 0.0) {
		vec2 tile = abs(fract(world_position.xz / paving) - 0.5);
		vec2 aa = clamp(fwidth(world_position.xz / paving), vec2(0.002), vec2(0.095));
		vec2 grout = smoothstep(vec2(0.487) - aa, vec2(0.5), tile);
		pattern -= max(grout.x, grout.y) * 0.14;
	}
	ALBEDO = tint.rgb * pattern;
	ROUGHNESS = 0.91;
}
