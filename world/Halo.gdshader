shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec3 tint:source_color;
void fragment(){
	vec2 p=UV*2.-1.;
	float k=max(0.,1.-dot(p,p));
	ALBEDO=tint;
	ALPHA=.29*k*k*k*k;
}
