shader_type canvas_item;

uniform float glow_intensity : hint_range(1.0, 5.0) = 2.0;
uniform float pulse_speed : hint_range(0.0, 10.0) = 3.0;
uniform float pulse_min : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	float pulse = mix(pulse_min, 1.0, sin(TIME * pulse_speed) * 0.5 + 0.5);
	COLOR.rgb *= glow_intensity * pulse;
}
