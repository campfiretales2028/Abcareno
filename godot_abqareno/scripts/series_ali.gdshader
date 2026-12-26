shader_type canvas_item;

#include "res://scripts/kid_pose.gdshaderinc"

uniform float idle_seconds = -1.0;
uniform sampler2D workshop : source_color, filter_linear, repeat_disable;
uniform float bounce = 0.0;
varying vec2 world;
varying vec2 local;
varying vec4 tint;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	local = VERTEX;
	tint = COLOR;
}

void fragment() {
	vec2 uv = UV;
	vec4 eyelid = vec4(0.0);
	if (idle_seconds >= 0.0) {
		uv = idle_uv(UV, TEXTURE_PIXEL_SIZE, idle_seconds, eyelid);
	}
	vec4 pose = texture(TEXTURE, uv);
	pose.rgb = mix(pose.rgb, eyelid.rgb, eyelid.a);
	// Light from the arch stays on the same side of the room when Ali turns.
	vec3 light = texture(workshop, (world - vec2(640.0,360.0)) / vec2(1920.0,1080.0) + 0.5).rgb;
	float sun = smoothstep(0.54, 0.94, light.r);
	float side = clamp((805.0 - world.x) / 160.0, -1.0, 1.0);
	float facing_light = smoothstep(-45.0, 42.0, local.x * side - local.y * 0.22);
	vec2 ray = vec2(side * sign(dFdx(UV.x)), -0.65) * TEXTURE_PIXEL_SIZE;
	float rim = 1.0 - 0.6 * texture(TEXTURE, uv + ray * 2.2).a
	                - 0.4 * texture(TEXTURE, uv + ray * 5.0).a;
	vec3 shadow = vec3(0.69, 0.76, 0.89);
	vec3 gold = vec3(1.0, 0.62, 0.23);
	pose.rgb *= mix(shadow, vec3(1.17,1.04,0.87), facing_light);
	pose.rgb += gold * (0.03 + 0.12 * sun) * facing_light;
	pose.rgb += gold * rim * (0.32 + 0.32 * sun);
	pose.rgb += gold * bounce * smoothstep(420.0, 545.0, world.y);
	COLOR = pose * tint;
}
