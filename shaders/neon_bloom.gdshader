shader_type canvas_item;
// Screen-wide neon bloom — bright pixels bleed light. Hong Kong neon vibe.
// Apply to a full-screen ColorRect on a high CanvasLayer.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float bloom_threshold : hint_range(0.0, 1.0) = 0.4;
uniform float bloom_intensity : hint_range(0.0, 3.0) = 0.8;
uniform float bloom_spread : hint_range(1.0, 10.0) = 3.0;

void fragment() {
	vec2 pixel = vec2(1.0) / vec2(640.0, 360.0);
	vec4 base = texture(screen_texture, SCREEN_UV);

	// Sample surrounding pixels for bloom
	vec3 bloom = vec3(0.0);
	float total = 0.0;
	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			vec2 offset = vec2(float(x), float(y)) * pixel * bloom_spread;
			vec3 sample_col = texture(screen_texture, SCREEN_UV + offset).rgb;
			// Only bloom bright pixels
			float brightness = max(sample_col.r, max(sample_col.g, sample_col.b));
			float weight = max(brightness - bloom_threshold, 0.0);
			bloom += sample_col * weight;
			total += 1.0;
		}
	}
	bloom /= total;

	COLOR = vec4(base.rgb + bloom * bloom_intensity, 1.0);
}
