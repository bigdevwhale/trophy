shader_type canvas_item;

// Keep dry brush edges when enlarging the portrait plate. No sharpening
// below native size, and limit contrast at very dark and light edges.
void fragment() {
	vec2 texel = TEXTURE_PIXEL_SIZE;
	float footprint = max(fwidth(UV).x / texel.x, fwidth(UV).y / texel.y);
	float amount = 0.42 * (1.0 - smoothstep(0.45, 1.0, footprint));
	vec3 center = COLOR.rgb;
	if (amount > 0.0) {
		vec2 dx = vec2(texel.x, 0.0);
		vec2 dy = vec2(0.0, texel.y);
		vec3 near_color = 0.25 * (texture(TEXTURE, UV - dx).rgb + texture(TEXTURE, UV + dx).rgb
			+ texture(TEXTURE, UV - dy).rgb + texture(TEXTURE, UV + dy).rgb);
		COLOR.rgb += amount * clamp(center - near_color, vec3(-0.09), vec3(0.09));
	}
}
