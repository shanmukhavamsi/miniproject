shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;
// Vertex colors preserve the lens variation measured from the original
// PBR diffuse atlas, while emissive color is independent of body paint.
uniform vec4 lamp_tint: source_color = vec4(1.0,0.88,0.70,1.0);
uniform float lamp_brightness=1.0;
void fragment() {
	float detail=clamp(COLOR.r,0.3,1.0);
	ALBEDO=lamp_tint.rgb*detail*0.70;
	EMISSION=lamp_tint.rgb*detail*lamp_brightness;
}
