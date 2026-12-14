shader_type canvas_item;

// Let the paper show through the borders of each landscape.
uniform vec2 extent = vec2(300.0, 150.0);
varying vec2 local;

void vertex() {
	local = VERTEX / extent;
}

void fragment() {
	vec2 p = (local - vec2(0.5)) * 2.0;
	float grain = fract(sin(dot(floor(UV * 180.0), vec2(31.3,17.1))) * 987.6);
	float edge = max(abs(p.x), abs(p.y)) + 0.17 * dot(p,p) + grain * 0.13;
	COLOR.a *= 1.0 - smoothstep(0.76, 1.16, edge);
	COLOR.rgb = mix(COLOR.rgb, vec3(0.54,0.36,0.16), 0.13);
}
