shader_type spatial;
#include "pine_surface.gdshaderinc"

// Primitive meshes used by the spike trap and torch.
void vertex() {
	bool rail = abs(VERTEX.x) > 0.1;
	UV = rail ? vec2(VERTEX.y + VERTEX.z * 0.5, VERTEX.x) : vec2(UV.x * 0.44, VERTEX.y);
	UV2 = vec2(0.0, rail ? 1.09 : 1.5);
	COLOR = vec4(vec3(0.18,0.094,0.051) * (rail ? 0.66 : 1.0), 1.0);
}
