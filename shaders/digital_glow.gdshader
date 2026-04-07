shader_type canvas_item;
// Pulsing digital glow for geometric primitives (Line2D, Polygon2D).
// Works with vertex color — no texture needed.

uniform vec4 glow_color : source_color = vec4(0.0, 0.9, 0.8, 1.0);
uniform float glow_intensity : hint_range(0.5, 8.0) = 2.0;
uniform float pulse_speed : hint_range(0.0, 10.0) = 2.0;
uniform float pulse_min : hint_range(0.0, 1.0) = 0.6;
uniform float noise_strength : hint_range(0.0, 1.0) = 0.1;

void fragment() {
	float pulse = mix(pulse_min, 1.0, (sin(TIME * pulse_speed) * 0.5 + 0.5));

	// Digital noise flicker
	float noise = fract(sin(dot(VERTEX.xy * 0.01 + TIME * 0.1, vec2(12.9898, 78.233))) * 43758.5453);
	float flicker = 1.0 + (noise - 0.5) * noise_strength;

	vec3 glow = glow_color.rgb * glow_intensity * pulse * flicker;
	COLOR.rgb += glow * COLOR.a;
}
