shader_type spatial;
render_mode cull_back, diffuse_lambert;
// Ground without any cut-outs, so the GPU can skip what is hidden.
#include "terrain.gdshaderinc"
