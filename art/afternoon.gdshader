shader_type sky;
float hash(vec2 p){
	vec3 a=fract(vec3(p.xyx)*0.1031);
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float n(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void sky(){
	float y=max(EYEDIR.y,.001);
	vec2 uv=EYEDIR.xz/(y+.10)*1.4;
	float f=n(uv)*.58+n(uv*2.5)*.26+n(uv*5.8)*.12+n(uv*12.)*.04;
	float c=smoothstep(.52,.61,f);
	vec3 haze=vec3(.83,.92,1.);
	vec3 blue=mix(haze,vec3(.073,.415,.81),smoothstep(0.,.4,pow(y,.78)));
	vec3 cloud=mix(vec3(.71,.84,.97),vec3(1.2,1.18,1.09),smoothstep(.5,.69,f));
	COLOR=mix(blue,cloud,c*smoothstep(.01,.095,y));
}
