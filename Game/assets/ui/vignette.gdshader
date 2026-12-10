shader_type canvas_item;
render_mode unshaded;
void fragment() {
    vec2 p = abs(UV * 2.0 - 1.0);
    float edge = smoothstep(0.48, 1.28, length(p));
    COLOR = vec4(0.025, 0.025, 0.03, edge * 0.55);
}
