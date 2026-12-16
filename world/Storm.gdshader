shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform float clock;
float h(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711,.00584))));}
void fragment(){
	vec2 p=UV*vec2(146.,20.);
	p.x+=p.y*.83;
	p.y-=clock*12.;
	vec2 r=fract(p);
	float a=h(floor(p));
	float streak=smoothstep(.58,1.,a)*(1.-smoothstep(.0,.175,abs(r.x-.5)))*(1.-smoothstep(.0,.21,abs(r.y-.5)));
	vec2 q=UV*vec2(350.,166.);
	float b=h(floor(q));
	float drop=length(fract(q)-vec2(.5));
	streak+=smoothstep(.925,1.,b)*(1.-smoothstep(0.,.34,drop))*(.72+.28*sin(b*1260.+clock*3.));
	ALBEDO=vec3(.42,.88,1.);
	ALPHA=streak*.44;
}
