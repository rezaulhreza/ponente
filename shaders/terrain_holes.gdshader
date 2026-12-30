shader_type spatial;
render_mode cull_back, diffuse_lambert;
// Only for the few tiles that contain a tunnel mouth.
#define HOLES
#include "terrain.gdshaderinc"
