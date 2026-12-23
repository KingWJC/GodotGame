shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.55;
uniform vec4 color : source_color = vec4(0.02, 0.04, 0.08, 1.0);

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float dist = length(uv);
	float vignette = smoothstep(0.35, 1.25, dist);
	COLOR = vec4(color.rgb, vignette * strength);
}
