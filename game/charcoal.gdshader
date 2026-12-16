shader_type canvas_item;

// A rough two-tone impression without colour or readable fine detail.
void fragment() {
	vec3 wash = textureLod(TEXTURE,UV,1.75).rgb;
	vec3 detail = texture(TEXTURE,UV).rgb;
	vec3 weights = vec3(0.30,0.56,0.14);
	float light = dot(wash,weights);
	float marks = dot(detail-wash,weights);
	float grain = fract(52.982 * fract(dot(floor(UV*340.0),vec2(0.06711,0.00584)))) - 0.5;
	float paper = smoothstep(0.28,0.46,light + 0.35*marks + 0.055*grain);
	vec3 ink = mix(vec3(0.14,0.085,0.075),vec3(0.60,0.46,0.30),paper);
	COLOR = vec4(ink + 0.11*grain + 0.18*marks,0.89);
}
