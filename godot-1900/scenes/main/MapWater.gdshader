shader_type canvas_item;
// Blender'da pişirilmiş harita döşemeleri üzerinde canlı katman:
//  * su: dalga ışığı, dalga sırtları, güneş parıltısı ve kıyıya vuran köpük
//  * mevsimler: kışın kar örtüsü (kuzey ve dağlarda daha çok) ve kıyıda buz, ilkbaharda canlı yeşil,
//    yazın kuruyan çayırlar, sonbaharda sarı-turuncu ormanlar.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float wave_strength = 0.10;
uniform float snow = 0.0;     // 0..1
uniform float autumn = 0.0;   // 0..1
uniform float spring = 0.0;   // 0..1
uniform float summer = 0.0;   // 0..1
uniform vec2 lat_range = vec2(-300.0, 5000.0);   // kuzey → güney (dünya y)

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float water_of(vec3 c) {
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	return smoothstep(0.08, 0.16, c.b - c.r) * smoothstep(-0.06, 0.02, c.b - c.g) * (1.0 - smoothstep(0.55, 0.7, lum));
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float water = water_of(c.rgb);
	// Uzaktan bakınca ince ayrıntılar karıncalanmasın: piksel başına dünya birimiyle söndür.
	float far = smoothstep(1.2, 3.0, fwidth(wpos.x));
	float n_big = texture(noise_tex, wpos * 0.00045).r;
	float n_mid = texture(noise_tex, wpos * 0.0019 + vec2(0.37, 0.11)).r;
	float north = 1.0 - smoothstep(lat_range.x, lat_range.y, wpos.y);   // 1 kuzey, 0 güney

	if (water > 0.001) {
		vec2 p = wpos * vec2(1.0, 2.0);   // izometrik: dikeyde sıkıştırılmış
		float n1 = texture(noise_tex, p * 0.0011 + vec2(TIME * 0.012, TIME * 0.006)).r;
		float n2 = texture(noise_tex, p * 0.0023 - vec2(TIME * 0.010, -TIME * 0.015)).r;
		float waves = (n1 + n2) - 1.0;
		vec3 w = c.rgb * (1.0 + waves * wave_strength * 2.2);
		// Uzun dalga sırtları
		float ridge = sin(p.x * 0.018 + p.y * 0.009 + n1 * 6.0 - TIME * 0.9) * 0.5 + 0.5;
		w += vec3(0.05, 0.09, 0.11) * pow(ridge, 6.0) * (0.6 + n2) * (1.0 - 0.7 * far);
		// Güneş parıltısı
		float glint = pow(clamp(n1 * n2 * 2.1, 0.0, 1.0), 12.0);
		w += vec3(0.9, 0.95, 1.0) * glint * 0.4 * (1.0 - far);
		// Kıyı: yakındaki kara pikselleri (iki halka, 8 yön)
		vec2 px = TEXTURE_PIXEL_SIZE;
		float land = 0.0;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.785398;
			vec2 d = vec2(cos(a), sin(a) * 0.6);
			land = max(land, (1.0 - water_of(texture(TEXTURE, UV + d * px * 7.0).rgb)));
			land = max(land, (1.0 - water_of(texture(TEXTURE, UV + d * px * 16.0).rgb)) * 0.55);
		}
		// Kıyıya vuran köpük: kıyıya doğru ilerleyen bantlar
		float surge = sin(land * 9.0 - TIME * 1.7 + n1 * 5.0) * 0.5 + 0.5;
		float foam = land * smoothstep(0.35, 0.95, surge * (0.55 + n2 * 0.9)) * (1.0 - 0.6 * far);
		w = mix(w, vec3(0.86, 0.93, 0.96), clamp(foam * 0.55, 0.0, 0.6));
		// Kışın kuzey kıyılarında buz
		float ice = snow * smoothstep(0.35, 0.8, north) * smoothstep(0.15, 0.6, land + n_mid * 0.25);
		w = mix(w, vec3(0.78, 0.86, 0.92) * (0.9 + n_mid * 0.2), ice * 0.85);
		c.rgb = mix(c.rgb, w, water);
	}

	float ground = 1.0 - water;
	if (ground > 0.001) {
		vec3 g = c.rgb;
		float green = smoothstep(0.0, 0.07, g.g - max(g.r, g.b));
		float dark = 1.0 - smoothstep(0.08, 0.3, lum);   // orman örtüsü
		// İlkbahar: canlı, doygun yeşil
		vec3 vivid = mix(vec3(lum), g, 1.35) * vec3(0.96, 1.07, 0.92);
		g = mix(g, vivid, spring * green * 0.8);
		// Yaz: açık çayırlar sararır
		vec3 dry = vec3(lum * 1.3, lum * 1.08, lum * 0.45);
		g = mix(g, dry, summer * green * (1.0 - dark) * smoothstep(0.45, 0.75, n_big) * 0.32);
		// Sonbahar: yapraklar sarı → turuncu → kızıl, çayırlar kahverengi
		vec3 leaf = mix(vec3(1.0, 0.68, 0.18), vec3(0.85, 0.28, 0.1), smoothstep(0.3, 0.75, n_mid));
		vec3 fall = mix(vec3(lum * 1.25, lum * 0.98, lum * 0.5), leaf * (lum * 3.0 + 0.08), dark * 0.9 + 0.1);
		g = mix(g, fall, autumn * green * (0.55 + 0.45 * n_big));
		// Kış: kuzey ve yükseklerden başlayan kar örtüsü; ormanlarda koyu benekler kalır
		float alt = smoothstep(0.42, 0.7, lum) * (1.0 - green);   // açık gri kayalık
		float cover_need = 1.0 - snow * (0.3 + 0.68 * north) - alt * 0.5 * snow;
		float cover = smoothstep(cover_need - 0.08, cover_need + 0.08, n_big * 0.55 + n_mid * 0.45 + 0.05);
		cover *= mix(0.3, 1.0, 1.0 - dark);
		vec3 snowc = vec3(0.86, 0.92, 1.0) * (0.62 + lum * 0.95);
		vec3 bare = mix(vec3(lum), g, 0.55) * vec3(0.95, 0.97, 1.03);   // kış soluk
		g = mix(g, bare, snow * 0.6);
		g = mix(g, snowc, clamp(cover * snow * 1.4, 0.0, 0.92));
		c.rgb = mix(c.rgb, g, ground);
	}
	COLOR = c;
}
