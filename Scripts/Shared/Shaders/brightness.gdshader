shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform float brightness : hint_range(0.75, 1.5, 0.05) = 1.0;


void fragment() {
	vec3 screen_color = texture(screen_texture, SCREEN_UV).rgb;
	
	// Lift or darken intermediate colors while preserving pure black.
	float gamma = 1.0 / brightness;
	vec3 adjusted_color = pow(clamp(screen_color, vec3(0.0), vec3(1.0)), vec3(gamma));
	
	COLOR = vec4(adjusted_color, 1.0);
}
