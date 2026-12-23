shader_type canvas_item;

uniform float idle_seconds;

void fragment() {
	// Coordinates in the original 256 px idle pose, independent of facing.
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	float phase = idle_seconds * 2.35;
	float breath = 0.5 - 0.5 * cos(phase);
	float sway = sin(phase * 0.5);
	float torso = 1.0 - smoothstep(120.0, 211.0, p.y);
	float head = 1.0 - smoothstep(95.0, 120.0, p.y);
	p.y += torso * (5.5 * breath + head * sin(phase - 0.3));
	p.x -= torso * (4.0 * sway + head * 1.8 * sin(phase));
	// Let the free end trail behind the shoulders.
	float scarf = (1.0 - smoothstep(92.0, 119.0, p.x))
		* smoothstep(97.0, 105.0, p.y) * (1.0 - smoothstep(118.0, 124.0, p.y));
	p.y += scarf * (3.5 * sin(phase * 2.0 + p.x * 0.12) + 2.0 * sway);
	vec4 pose = texture(TEXTURE, p * TEXTURE_PIXEL_SIZE);
	float blink = 1.0 - smoothstep(0.025, 0.105, abs(mod(idle_seconds, 3.7) - 2.1));
	float eye = 1.0 - smoothstep(0.78, 1.0, length((p - vec2(148.0, 83.5)) / vec2(2.3, 3.6)));
	vec3 lid = mix(vec3(0.31, 0.15, 0.10), vec3(0.96, 0.70, 0.51), smoothstep(0.4, 1.1, abs(p.y - 84.5)));
	pose.rgb = mix(pose.rgb, lid, blink * eye);
	COLOR = pose;
}
