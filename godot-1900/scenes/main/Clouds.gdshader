shader_type canvas_item;
// Sürüklenen bulutlar ve gölgeleri. Yakında yalnız hafif gölgeler; uzaklaştıkça bulutların
// kendisi belirir (strateji haritası atmosferi).

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float cloud_vis = 0.0;      // 0..1, kamera uzaklığına göre
uniform float shadow_vis = 0.22;
uniform vec2 wind = vec2(9.0, 3.0);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float clouds(vec2 p) {
	float a = texture(noise_tex, p * 0.00022).r;
	float b = texture(noise_tex, p * 0.00061 + vec2(0.31, 0.77)).r;
	float d = a * 0.7 + b * 0.3;
	return smoothstep(0.56, 0.74, d);
}

void fragment() {
	vec2 p = wpos * vec2(1.0, 1.6) - wind * TIME;
	float cl = clouds(p);
	float sh = clouds(p + vec2(-260.0, -420.0)) * shadow_vis;
	float ca = cl * cloud_vis;
	float a = ca + sh * (1.0 - ca);
	vec3 col = mix(vec3(0.02, 0.03, 0.06), vec3(0.97, 0.98, 1.0), ca / max(a, 0.001));
	COLOR = vec4(col, a);
}
