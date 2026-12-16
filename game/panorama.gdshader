shader_type canvas_item;

uniform vec2 crop = vec2(1.0);
uniform vec2 focus = vec2(0.5);
uniform vec3 light = vec3(1.0);
uniform float shade = 0.9;
varying vec3 tint;

void vertex() {
	tint = COLOR.rgb;
}

void fragment() {
	vec2 p = UV * crop + clamp(focus - crop * 0.5, vec2(0.0), vec2(1.0) - crop);
	vec3 paint = texture(TEXTURE, p).rgb;

	paint *= light * tint;
	float edge = smoothstep(0.32, 1.0, UV.y);
	float vignette = smoothstep(0.2, 0.72, distance(UV,vec2(0.5)));
	COLOR.rgb = mix(paint, vec3(0.022,0.043,0.045), max(edge * shade, 0.30 * vignette));
}
