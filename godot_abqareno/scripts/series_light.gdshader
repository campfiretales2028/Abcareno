shader_type canvas_item;
render_mode unshaded, blend_mul;

void fragment() {
	vec3 irradiance = texture(TEXTURE, UV).rgb;
	// Keep the darker walkway readable and preserve the self-lit cables below it.
	float cutaway = smoothstep(0.68, 0.74, UV.y);
	COLOR = vec4(mix(irradiance, vec3(1.0), mix(0.22, 0.88, cutaway)), 1.0);
}
