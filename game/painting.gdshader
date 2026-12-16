shader_type canvas_item;

// Blend the edges into the location only when the screen extends past the painting.
uniform bool feather = false;
void fragment() {
	if (feather) {
		COLOR.a *= smoothstep(0.0, 0.18, min(UV.x, 1.0 - UV.x));
	}
}
