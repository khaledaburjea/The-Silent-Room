shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float recovery = 0.;
uniform float blackout = 0.;
uniform sampler2D panorama : source_color, filter_linear_mipmap;
varying vec3 p;
varying vec3 n;
varying vec4 finish;
varying vec3 eye;

void vertex(){
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	finish=COLOR;
	eye=CAMERA_POSITION_WORLD;
}
float sq(vec3 v){return dot(v,v);}
float spot(vec3 point,vec3 radius) {
	vec3 dist=(point-p)*radius;
	return (max(0.,dot(n,normalize(point-p)))+.18)/(1.+sq(dist));
}
vec2 city_uv(vec3 origin, vec3 ray){
	vec3 hit=origin+ray*((-27.-origin.z)/min(-0.001,ray.z));
	return vec2((hit.x-1.65)/92.,(1.65-hit.y)/46.)+.5;
}
void fragment(){
	vec3 v=normalize(eye-p);
	vec3 c=finish.rgb;
	vec3 alarm=mix(vec3(1.,.12,.23),vec3(.1,1.,.78),recovery);
	if(finish.a < .12) {
		c=alarm;
	}else if (finish.a < .32){
		c*=1.05;
	}else {
		float rim=pow(1.-abs(dot(v,n)),3.);
		vec3 l=vec3(.19,.22,.37) + max(0.,n.y)*vec3(.11,.15,.2);
		l+=vec3(.38,1.1,1.55)*spot(vec3(-2.9,1.8,-4.7),vec3(.32,.5,.52));
		l+=vec3(.18,1.1,1.38)*spot(vec3(-.4,2.94,.32),vec3(.64,.94,.49));
		l+=vec3(.95,.28,.94)*spot(vec3(-5.,1.82,1.42),vec3(.66,.75,.5));
		l+=vec3(1.1,.52,.22)*spot(vec3(1.55,2.8,3.5),vec3(.48,.84,.6));
		l+=alarm*1.43*spot(vec3(2.44,2.45,-3.82),vec3(.65,.78,.8));
		l+=vec3(.20,.86,1.12)*spot(vec3(5.15,1.85,-1.44),vec3(1.,.9,.62));
		l+=vec3(1.,.48,.26)*spot(vec3(-4.44,1.16,-3.22),vec3(1.56,1.42,1.34));
		l+=alarm*spot(vec3(.26,1.48,-3.35),vec3(1.8,1.86,1.6));
		l+=vec3(.28,1.14,1.27)*spot(vec3(2.54,2.47,-5.97),vec3(.72,1.32,.78));
		c=c*l+ (.016+rim*.14)*l;
		if(finish.a < .68){
			// Satin alloy floor: project the reflected window and luminous fixtures.
			vec3 d=reflect(-v,vec3(0.,1.,0.));
			vec3 at=p+d*((-4.3-p.z)/min(-.001,d.z));
			vec2 uv=city_uv(p,d);
			if(at.x> -5.6 && at.x<.68 && at.y<3.45 && at.y>.48 && d.z<-.01){
				c+=textureLod(panorama,uv,5.).rgb*vec3(.24,.24,.36);
			}
			vec3 ref=p+d*(3.6/max(.01,d.y));
			float strip=1.-smoothstep(.01,1.6,abs(abs(ref.x)-2.56));
			c+=vec3(.07,.28,.32)*strip*.7;
			vec2 dist=abs(at.xy-vec2(2.55,1.1));
			if(d.z<-.01)c+=.4*alarm*(1.-smoothstep(.0,.55,abs(dist.x-1.3)))*(1.-smoothstep(.1,2.,dist.y));
			vec2 tile=abs(fract(p.xz/1.42)-.5);
			float seam=max(tile.x,tile.y);
			c*=.57+.43*smoothstep(0.,.008,.50-seam);
			c+=.055*(1.-smoothstep(.0,.002,abs(seam-.491)));
			float patch=fract(sin(dot(floor(p.xz/1.42),vec2(12.13,21.73)))*180.);
			c*=.85+.22*patch;
			float ao = 1.;
			ao -= .71*exp(-sq(vec3((p.xz-vec2(-3.08,-2.24))*vec2(1.95,2.2),0.)));
			ao -= .67*exp(-sq(vec3((p.xz-vec2(-5.06,-3.68))*vec2(1.94),0.)));
			ao -= .68*exp(-sq(vec3((p.xz-vec2(-2.62,-3.65))*vec2(.45,1.73),0.)));
			ao -= .78*exp(-sq(vec3((p.xz-vec2(.23,-3.66))*vec2(1.69,1.87),0.)));
			ao -= .71*exp(-sq(vec3((p.xz-vec2(4.91,-1.93))*vec2(1.82,.46),0.)));
			ao -= .65*exp(-sq(vec3((p.xz-vec2(-4.1,1.336))*vec2(1.,.45),0.)));
			c*=clamp(ao,.12,1.);
			c*=.4+.6*smoothstep(.0,.64,min(5.58-abs(p.x),abs(4.28-abs(p.z))));
		}
	}
	c=mix(c,vec3(.045,.07,.155),smoothstep(1.,10.,length(p-eye))*.23);
	ALBEDO=mix(c,c*vec3(.29,.40,.59),blackout);
}
