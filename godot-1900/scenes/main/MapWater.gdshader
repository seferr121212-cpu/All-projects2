shader_type canvas_item;
// Blender'da pişirilmiş harita döşemeleri üzerinde hareketli su: rengi sudan olan pikseller
// (mavi baskın, koyu) dalga ışığı, kıyıya yakın köpük titreşimi ve güneş parıltısı alır.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float wave_strength = 0.10;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float water = smoothstep(0.08, 0.16, c.b - c.r) * smoothstep(-0.06, 0.02, c.b - c.g) * (1.0 - smoothstep(0.55, 0.7, lum));
	if (water > 0.001) {
		vec2 p = wpos * vec2(1.0, 2.0);   // izometrik: dikeyde sıkıştırılmış
		float n1 = texture(noise_tex, p * 0.0011 + vec2(TIME * 0.012, TIME * 0.006)).r;
		float n2 = texture(noise_tex, p * 0.0023 - vec2(TIME * 0.010, -TIME * 0.015)).r;
		float waves = (n1 + n2) - 1.0;
		vec3 w = c.rgb * (1.0 + waves * wave_strength * 2.2);
		// Uzun dalga sırtları
		float ridge = sin(p.x * 0.018 + p.y * 0.009 + n1 * 6.0 - TIME * 0.9) * 0.5 + 0.5;
		w += vec3(0.05, 0.09, 0.11) * pow(ridge, 6.0) * (0.6 + n2) * (1.0 - 0.7 * smoothstep(1.2, 3.0, fwidth(wpos.x)));
		// Güneş parıltısı
		// Uzaktan bakınca ince ayrıntılar karıncalanmasın: piksel başına dünya birimiyle söndür.
		float far = smoothstep(1.2, 3.0, fwidth(wpos.x));
		float glint = pow(clamp(n1 * n2 * 2.1, 0.0, 1.0), 12.0);
		w += vec3(0.9, 0.95, 1.0) * glint * 0.4 * (1.0 - far);
		c.rgb = mix(c.rgb, w, water);
	}
	COLOR = c;
}
