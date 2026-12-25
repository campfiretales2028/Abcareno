shader_type canvas_item;

#include "res://scripts/kid_pose.gdshaderinc"

uniform float idle_seconds;

void fragment() {
	vec4 eyelid;
	vec2 uv = idle_uv(UV, TEXTURE_PIXEL_SIZE, idle_seconds, eyelid);
	COLOR = texture(TEXTURE, uv);
	COLOR.rgb = mix(COLOR.rgb, eyelid.rgb, eyelid.a);
}
