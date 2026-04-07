shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float scanline_opacity : hint_range(0.0, 1.0) = 0.15;
uniform float scanline_spacing : hint_range(1.0, 8.0) = 2.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.5;
uniform float chromatic_amount : hint_range(0.0, 5.0) = 1.2;
uniform float flicker_strength : hint_range(0.0, 0.1) = 0.025;
uniform float warp_amount : hint_range(0.0, 0.1) = 0.02;
uniform float glow_strength : hint_range(0.0, 0.5) = 0.15;

void fragment() {
	// CRT barrel distortion
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - 0.5;
	float dist2 = dot(centered, centered);
	uv = uv + centered * dist2 * warp_amount;

	float dist_from_center = length(uv - 0.5) * 2.0;

	// Chromatic aberration — strong at edges
	float chroma = chromatic_amount * dist_from_center * 0.003;
	float r = texture(screen_texture, uv + vec2(chroma, 0.0)).r;
	float g = texture(screen_texture, uv).g;
	float b = texture(screen_texture, uv - vec2(chroma, 0.0)).b;
	vec3 col = vec3(r, g, b);

	// Bloom/glow — add a soft overbright
	vec3 bloom = texture(screen_texture, uv).rgb;
	col += max(bloom - 0.5, vec3(0.0)) * glow_strength;

	// Scanlines — every other line darkened
	float scanline = sin(FRAGCOORD.y * 3.14159 / scanline_spacing);
	col *= 1.0 - scanline_opacity * max(scanline, 0.0);

	// Subtle rolling bar (like a CRT refresh)
	float roll = sin(uv.y * 20.0 + TIME * 2.0) * 0.01;
	col += roll;

	// Flicker
	float flicker = 1.0 - flicker_strength * sin(TIME * 13.0 + sin(TIME * 7.0));
	col *= flicker;

	// Vignette — heavy darkening at corners
	float vignette = 1.0 - dist_from_center * dist_from_center * vignette_strength;
	vignette = max(vignette, 0.0);
	col *= vignette;

	// Clamp and output
	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
