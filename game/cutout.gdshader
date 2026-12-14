shader_type canvas_item;

// The painted sheets have a faint translucent wash between sprites.
// Test texture coverage separately so the whole figure can still fade.
void fragment() {
	float coverage = texture(TEXTURE, UV).a;
	COLOR.a *= smoothstep(0.43, 0.78, coverage);
}
