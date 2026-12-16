shader_type canvas_item;
uniform float lobby;
uniform float shade;
void fragment(){
	vec2 p=UV*2.-1.;
	float r=dot(p,p);
	float side=1.-smoothstep(.0,.735,UV.x);
	float a=max(.32*smoothstep(.37,1.98,r),shade);
	a=mix(a,max(a,.49+.44*side),lobby*side);
	a=max(a,lobby*(.64*smoothstep(.56,1.,UV.y)));
	COLOR=vec4(.008,.017,.074,a);
}
