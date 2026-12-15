shader_type canvas_item;
// Fotoğraf dokulu izometrik arazi: su, kıyı köpüğü, kum, çim/orman/kuru zemin, kaya, dağ ve kar.

uniform sampler2D elev_tex : filter_linear, repeat_disable;
uniform sampler2D moist_tex : filter_linear, repeat_disable;
uniform sampler2D t_grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_meadow : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_forest : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_dry : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_sand : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_cliff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_snow : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 map_origin;
uniform vec2 map_size;
uniform vec2 world_size = vec2(4000.0, 2400.0);
uniform vec2 cities[10];
uniform float tex_scale = 0.0032;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec2 to_flat(vec2 w) {
	return vec2((w.x + 2.0 * w.y) * 0.5, (2.0 * w.y - w.x) * 0.5);
}

float elevation(vec2 w) {
	vec2 uv = (to_flat(w) - map_origin) / map_size;
	float n = texture(elev_tex, uv).r * 2.0 - 1.0;
	vec2 c = (w / world_size - 0.5) * 2.0;
	n -= max(0.0, max(abs(c.x), abs(c.y)) - 0.62) * 2.2;
	for (int i = 0; i < 10; i++) {
		float d = distance(w, cities[i]);
		if (d < 760.0) {
			float k = 1.0 - d / 760.0;
			n += 0.55 * k * k;
		}
	}
	return n;
}

vec3 tex_mix(sampler2D t, vec2 uv) {
	// Tekrar belirginliğini kırmak için iki farklı ölçek karıştırılır.
	return mix(texture(t, uv).rgb, texture(t, uv * 0.37 + vec2(0.37, 0.11)).rgb, 0.45);
}

void fragment() {
	vec2 w = wpos;
	vec2 f = to_flat(w);
	float e = elevation(w);
	float m = texture(moist_tex, (f - map_origin) / map_size).r * 2.0 - 1.0;
	vec2 uv = f * tex_scale;

	// Kabartma: yükseklik eğiminden ışık (sol-üstten).
	float eps = 16.0;
	float ex = elevation(w + vec2(eps, 0.0)) - elevation(w - vec2(eps, 0.0));
	float ey = elevation(w + vec2(0.0, eps)) - elevation(w - vec2(0.0, eps));
	float relief = clamp((-ex * 0.7 - ey * 1.0) * 5.0, -0.4, 0.4) * smoothstep(0.0, 0.35, e);

	vec3 grass = tex_mix(t_grass, uv);
	vec3 meadow = tex_mix(t_meadow, uv * 0.9);
	vec3 forest = tex_mix(t_forest, uv * 1.3);
	vec3 dry = tex_mix(t_dry, uv);
	vec3 sand = tex_mix(t_sand, uv * 1.1);
	vec3 rock = tex_mix(t_rock, uv * 0.8);
	vec3 cliff = tex_mix(t_cliff, uv * 0.7);
	vec3 snow = tex_mix(t_snow, uv);

	vec3 land = mix(meadow, grass, smoothstep(-0.25, 0.05, m));
	land = mix(land, forest * 0.8, smoothstep(0.12, 0.38, m));
	land = mix(land, dry, smoothstep(-0.25, -0.55, m) * 0.85);
	land = mix(land, rock, smoothstep(0.36, 0.50, e));
	land = mix(land, cliff, smoothstep(0.55, 0.68, e));
	land = mix(land, snow, smoothstep(0.74, 0.86, e));
	float wet = smoothstep(-0.05, 0.02, e);
	vec3 beach = sand * mix(0.72, 1.0, wet);
	land = mix(beach, land, smoothstep(0.0, 0.07, e));
	land *= 1.0 + relief;

	// Su
	float depth = smoothstep(-0.05, -0.40, e);
	vec3 shallow = vec3(0.16, 0.52, 0.58);
	vec3 deep = vec3(0.03, 0.14, 0.27);
	vec3 water = mix(shallow, deep, depth);
	float wave = sin(f.x * 0.045 + TIME * 1.1 + sin(f.y * 0.035 + TIME * 0.6) * 2.5) * 0.5 + 0.5;
	float wave2 = sin(f.y * 0.07 - TIME * 0.9 + sin(f.x * 0.05) * 2.0) * 0.5 + 0.5;
	water += vec3(0.05, 0.08, 0.1) * (wave * wave2) * (1.0 - depth * 0.6);
	water += vec3(0.5) * pow(wave * wave2, 12.0) * 0.35;
	// Kıyı köpüğü
	float foam_line = -0.062 + 0.008 * sin(TIME * 1.4 + f.x * 0.03 + f.y * 0.02);
	float foam = (1.0 - smoothstep(0.0, 0.022, abs(e - foam_line))) * step(e, -0.05);
	water = mix(water, vec3(0.95, 0.98, 1.0), foam * 0.75);

	float landmask = smoothstep(-0.058, -0.046, e);
	vec3 col = mix(water, land, landmask);

	// Makro renk varyasyonu (tekrarı gizler)
	float macro = texture(moist_tex, (f - map_origin) / map_size * 3.1).r;
	col *= 0.9 + 0.2 * macro;
	COLOR = vec4(col, 1.0);
}
