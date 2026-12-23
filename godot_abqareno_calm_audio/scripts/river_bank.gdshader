shader_type canvas_item;
render_mode unshaded;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform sampler2D meadow : source_color, repeat_enable, filter_linear_mipmap;
uniform float top;
uniform bool wall;
varying vec2 local;
void vertex(){
	local = VERTEX;
}
void fragment(){
	vec2 uv = local / 490.0;
	vec3 n = texture(relief, uv, 1.4).rgb * 2.0 - 1.0;
	float light = clamp(dot(n,normalize(vec3(0.55,0.78,0.4))),-0.5,1.0);
	float depth = local.y - top;
	vec3 stone = texture(rock,uv, 1.2).rgb * (0.87 + 0.62 * light);
	stone *= mix(vec3(1.1,1.05,0.91),vec3(0.58,0.68,0.69),smoothstep(0.0,180.0,depth));
	vec3 grass = texture(meadow,vec2(local.x/340.0,depth/165.0), 0.9).rgb;
	grass = mix(grass,vec3(dot(grass,vec3(0.3,0.6,0.1))),0.38)*vec3(1.22,1.0,0.75);
	float edge = 17.0 + 9.0*sin(local.x*0.045) + 9.0*n.x;
	COLOR = vec4(wall ? stone : mix(grass,stone,smoothstep(edge-5.0,edge+5.0,depth)),1.0);
}
