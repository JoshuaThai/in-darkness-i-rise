shader_type canvas_item;
render_mode unshaded;

uniform float closure : hint_range(0.0, 1.0, 0.001) = 0.0;
uniform float curvature : hint_range(0.0, 0.5, 0.01) = 0.22;
uniform float edge_softness : hint_range(0.001, 0.05, 0.001) = 0.012;


void fragment() {
	float horizontal_distance = abs(UV.x * 2.0 - 1.0);
	float curve_strength = sin(closure * PI) * curvature;
	
	// Closes the outer corners before the center of the eye.
	float half_opening = (0.5 + edge_softness) * (1.0 - closure);
	half_opening -= pow(horizontal_distance, 2.0) * curve_strength;
	
	// Lets the upper eyelid travel slightly farther than the lower one.
	float center_y = 0.5 + sin(closure * PI) * 0.035;
	float vertical_distance = abs(UV.y - center_y);
	
	float darkness = smoothstep(half_opening - edge_softness, half_opening, vertical_distance);
	
	COLOR = vec4(0.0, 0.0, 0.0, darkness);
}
