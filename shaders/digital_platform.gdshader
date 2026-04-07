shader_type canvas_item;
// Digital platform effect — scrolling scanlines, edge glow, data noise.
// Works on ColorRect (uses UV directly).

uniform vec4 line_color : source_color = vec4(0.0, 0.8, 0.6, 0.15);
uniform float scanline_spacing : hint_range(1.0, 8.0) = 3.0;
uniform float scroll_speed : hint_range(0.0, 5.0) = 1.5;
uniform float edge_glow : hint_range(0.0, 2.0) = 0.8;
uniform float noise_amount : hint_range(0.0, 0.5) = 0.08;

void fragment() {
	vec4 base = COLOR;

	// Scrolling horizontal scanlines
	float scaled_y = UV.y * 30.0 + TIME * scroll_speed * 10.0;
	float line_y = fract(scaled_y / scanline_spacing);
	float scanline = step(0.7, line_y) * line_color.a;
	base.rgb += line_color.rgb * scanline;

	// Edge glow — brighter near top and bottom edges
	float edge_dist = min(UV.y, 1.0 - UV.y) * 2.0;
	float edge = (1.0 - smoothstep(0.0, 0.3, edge_dist)) * edge_glow;
	base.rgb += line_color.rgb * edge;

	// Digital noise — flickering pixels
	float noise = fract(sin(dot(UV * 100.0 + TIME * 3.0, vec2(12.9898, 78.233))) * 43758.5453);
	float data_noise = step(1.0 - noise_amount, noise);
	base.rgb += vec3(data_noise) * line_color.rgb * 0.5;

	COLOR = base;
}
