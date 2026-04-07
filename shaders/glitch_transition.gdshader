shader_type canvas_item;
// Glitch transition — chromatic aberration + horizontal tear + noise.
// Animate 'progress' from 0.0 (no effect) to 1.0 (full glitch) and back.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float aberration_strength : hint_range(0.0, 30.0) = 15.0;
uniform float tear_count : hint_range(1.0, 20.0) = 8.0;
uniform float block_size : hint_range(2.0, 40.0) = 12.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	float p = progress;

	// Horizontal tears — offset UV.x based on vertical position
	float tear_line = floor(uv.y * tear_count);
	float tear_hash = fract(sin(tear_line * 43.23 + TIME * 7.0) * 4832.32);
	float tear_offset = (tear_hash - 0.5) * p * 0.08;
	uv.x += tear_offset;

	// Block displacement — shift blocks of pixels
	vec2 block = floor(uv * vec2(640.0 / block_size, 360.0 / block_size));
	float block_hash = fract(sin(dot(block, vec2(12.9898, 78.233)) + TIME * 5.0) * 43758.5453);
	if (block_hash > 1.0 - p * 0.3) {
		uv.x += (block_hash - 0.5) * p * 0.05;
	}

	// Chromatic aberration — scales with progress
	float offset = aberration_strength * p * 0.001;
	float r = texture(screen_texture, uv + vec2(offset, 0.0)).r;
	float g = texture(screen_texture, uv).g;
	float b = texture(screen_texture, uv - vec2(offset, 0.0)).b;

	// Noise overlay
	float noise = fract(sin(dot(uv * 500.0 + TIME * 10.0, vec2(12.9898, 78.233))) * 43758.5453);
	float noise_mask = step(1.0 - p * 0.15, noise);

	vec3 col = vec3(r, g, b) + vec3(noise_mask) * 0.3 * p;

	// Dim towards black at peak
	col *= 1.0 - p * 0.4;

	COLOR = vec4(col, 1.0);
}
