shader_type canvas_item;

// Six printing inks. Keep the marks fixed in the space of the painting.
uniform vec3 dark : source_color = vec3(0.13,0.09,0.10);
uniform vec3 low : source_color;
uniform vec3 middle : source_color;
uniform vec3 ochre : source_color;
uniform vec3 straw : source_color;
uniform vec3 paper : source_color = vec3(0.96,0.86,0.71);

float noise_at(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z)-0.5;
}

void fragment() {
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	float grain = noise_at(floor(pixel*0.68));
	float fibre = noise_at(floor(vec2(pixel.x*0.25, (pixel.y+pixel.x*0.72)*0.63)));
	vec2 drift = vec2(grain,fibre) * TEXTURE_PIXEL_SIZE;
	// Preserve the painted edges at phone resolution. Let the sampler
	// select finer mip levels when the picture occupies more screen pixels.
	vec3 paint = texture(TEXTURE,UV+drift*0.24,-0.25).rgb;
	float value = dot(paint,vec3(0.3,0.57,0.13)) + fibre*0.027 + grain*0.016;
	vec3 ink = mix(dark,low,smoothstep(0.148,0.195,value));
	ink = mix(ink,middle,smoothstep(0.255,0.315,value));
	ink = mix(ink,ochre,smoothstep(0.385,0.437,value));
	ink = mix(ink,straw,smoothstep(0.52,0.60,value));
	ink = mix(ink,paper,smoothstep(0.69,0.78,value));
	// Keep vermilion cloth visible even in the shade.
	float red = smoothstep(0.10,0.26,paint.r-paint.g)*smoothstep(0.06,0.18,paint.r-paint.b);
	ink = mix(ink,paint,0.23+red*0.34);
	COLOR = vec4(ink + grain*0.041 + fibre*0.034,1.0);
}

