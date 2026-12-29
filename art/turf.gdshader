shader_type spatial;
render_mode specular_disabled;
uniform bool clay = false;
varying vec3 pos;
float hash(vec2 p){
	vec3 a = fract(vec3(p.xyx)*0.1031);
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float noise(vec2 p){
	vec2 i = floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
void vertex(){ pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
	vec2 uv=pos.xz;
	float fade = 1.0 - smoothstep(.008,.10,length(fwidth(uv)));
	float broad=noise(uv*.6)-.5;
	float grain=(noise(uv*40.0)-.5)*fade;
	if(clay){
		float rake=sin(length(uv-vec2(0,-18.9))*161.0)*fade;
		float spots=noise(uv*5.0)-.5;
		ALBEDO=vec3(.46,.206,.106)*(1.0+.16*broad+.15*spots+.42*grain+.025*rake);
	}else{
		vec2 a = vec2(uv.x+uv.y,uv.x-uv.y)*.29;
		float stripes=.07*tanh(12.*sin(a.x))+.043*tanh(12.*sin(a.y));
		ALBEDO=vec3(.088,.313,.133)*(1.+stripes+.14*broad+.35*grain);
	}
	ROUGHNESS=1.;
}
