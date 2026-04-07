shader_type canvas_item;
// Subtle screen-wide chromatic aberration — separates RGB at edges.
// Apply to a full-screen ColorRect on a CanvasLayer.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float intensity : hint_range(0.0, 5.0) = 1.0;
uniform float speed : hint_range(0.0, 3.0) = 0.5;

void fragment() {
	vec2 center = vec2(0.5);
	vec2 dir = SCREEN_UV - center;
	float dist = length(dir);

	float pulse = 1.0 + sin(TIME * speed) * 0.3;
	float offset = dist * intensity * pulse * 0.003;

	float r = texture(screen_texture, SCREEN_UV + dir * offset).r;
	float g = texture(screen_texture, SCREEN_UV).g;
	float b = texture(screen_texture, SCREEN_UV - dir * offset).b;

	COLOR = vec4(r, g, b, 1.0);
}
