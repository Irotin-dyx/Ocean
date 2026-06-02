shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

//render_mode ambient_light_disabled;//渲染模式：该物体不参与全局光照明关掉了世界光天空光，保留直接光自发光还有手动自定义的光

uniform vec4 _Shadow:source_color;//告知贴图是颜色不是数据，如果贴图是数据则不能加
uniform vec4 _Mid:source_color;
uniform vec4 _Highlight:source_color;

uniform float _step1 : hint_range(0.0,1.0)=0.3;
uniform float _step2 : hint_range(0.0,1.0)=0.7;

uniform float _RimThreshould :hint_range(0.0, 1.0)=0.7;//边缘光阈值
uniform float _RimStrength :hint_range(0.0, 1.0)=0.25;//边缘光强度

uniform float _SpecularSize:hint_range(0.0, 1.0)=0.5;//高光的控制
uniform float _SpecularStrengthen:hint_range(0.0, 1.0)=0.3;//
uniform float _SpecularPower=.0;//瓦数

uniform sampler2D _MainTex : source_color;//留给可能存在的材质纹理

varying vec3 base_color;//让基础颜色可以从fragment传到light


float blinn_phone(vec3 v,vec3 l,vec3 n,float m){
	vec3 h = normalize(l+v);
	
	float s = pow(max(0.0,dot(n,h)),m);
	
	//防止背面高光
	s*=step(0.0,dot(n,l));//如果dot（n，l）<0.0则返回0.0可以说成为替代max的作用
	
	return s;
}













/* ========== 波浪 ========== */
uniform sampler2D wave_noise : repeat_enable;
uniform float amplitude = 12.0;
uniform float speed = 1.0;

/* ========== 颜色 ========== */
uniform vec3 deep_color : source_color = vec3(0.01, 0.05, 0.1);
uniform vec3 shallow_color : source_color = vec3(0.3, 0.6, 0.8);



/* ========== 法线 ========== */
uniform sampler2D normal_map : repeat_enable;
uniform float normal_strength = 0.8;

/* ========== 光照 ========== */
uniform vec3 light_dir = vec3(0.6, 0.8, 0.4);

/* ================== 顶点 ================== */
void vertex() {
    vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    vec2 uv = world_pos.xz * 0.002;
	
    float t = TIME * speed;

    float h =
        texture(wave_noise, uv + t * 0.05).r * 1.0 +
        texture(wave_noise, uv * 2.0 + t * 0.08).r * 0.6 +
        texture(wave_noise, uv * 4.0 + t * 0.12).r * 0.4 +
        texture(wave_noise, uv * 8.0 + t * 0.18).r * 0.25;

    VERTEX.y += h * amplitude;
}

/* ================== 片元 ================== */
void fragment() {
    /* ---- 法线 ---- */
    vec3 n = texture(normal_map, UV * 4.0 + TIME * 0.04).rgb;
    NORMAL = mix(NORMAL, normalize(NORMAL + (n * 2.0 - 1.0) * normal_strength), 0.5);


    /* ---- 菲涅尔 ---- */
    float fresnel = pow(1.0 - dot(NORMAL, light_dir), 5.0);

    /* ---- 背光 ---- */
    float back_light = clamp(dot(NORMAL, -light_dir), 0.0, 1.0);

    /* ---- 颜色 ---- */
    vec3 water = mix(deep_color, shallow_color, fresnel);
    water *= mix(0.5, 1.0, back_light);


    METALLIC = 0.0;
    ROUGHNESS = 0.05 + fresnel * 0.1;
	
	base_color = texture(_MainTex,UV).rgb;
	ALBEDO=base_color;
	
	
}



void light() {
	//动画光
	//float ndl = dot(NORMAL,LIGHT);
	//DIFFUSE_LIGHT = vec3(ndl);
	
	//边缘光的实现原理，同时将LIGHT改成VIEW可以实现由视角变化的控制属性
	//float fresnel =pow (1.0-dot(NORMAL,LIGHT),4.0);//计算法线向量和视角向量的点积,边缘亮中间暗，pow幂次方,次方越大边缘越小，高光计算。这采用了法线与光线点积值与1作差，使得夹角为90度原本为最暗的部分
	//DIFFUSE_LIGHT = vec3(fresnel);//漫反射赋值，
	
	//半程向量计算反射高光区域Blinn-Phone算法
	//vec3 half_vec = normalize(LIGHT+VIEW);//把向量变成长度为1的单位向量，计算光线和视角向量的合成方向半程向量，判断有没有高光，越靠近半程向量越明显，计算这个更快，实时渲染的首选，当然也可以使用反射方向算法但这个算法算力要求高
	//float spec = pow (max(dot(NORMAL,half_vec),0.0),32.0);//针对合成方向对高光赋值，max防止出现负数产生死黑，其他背光和角度不对的地方全为0
	//SPECULAR_LIGHT =vec3(spec);
	
	float base_light = max(dot(NORMAL,LIGHT),0.0)*ATTENUATION;//attenuation衰减
	//两个临界值
	float band1 = step(_step1,base_light);
	float band2 = step(_step2,base_light);
	
	//混合出三个色
	vec3 toon=mix(_Shadow.rgb,_Mid.rgb,band1);
	toon=mix(toon,_Highlight.rgb,band2);
	
	float rim =1.0-clamp(dot(normalize(NORMAL),normalize(light_dir)),0.0,1.0);//安全保护函数，限制在0和1中
	
	rim = step(_RimThreshould,rim);
	
	rim*=base_light;
	//边缘光计算
	vec3 rim_light = rim*_RimStrength*LIGHT_COLOR;
	//高光计算
	float spec_raw = blinn_phone(VIEW,LIGHT,NORMAL,_SpecularPower);
	float spec =step(_SpecularSize,spec_raw);//限制高光的大小
	vec3 spec_light = spec* _SpecularStrengthen*LIGHT_COLOR;
	
	
	
	vec3 final_light = base_color*toon;
	
	DIFFUSE_LIGHT+=final_light*ATTENUATION;
	SPECULAR_LIGHT+=rim_light+spec_light;
	
	


}