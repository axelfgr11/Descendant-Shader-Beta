#version 450 compatibility

// finalUV is 0..1 over the whole output viewport, whatever its size is (render scale / upscaler mods).
out vec2 finalUV;

void main() {
	finalUV = gl_Vertex.xy;
	gl_Position = vec4(gl_Vertex.xy * 2.0 - 1.0, 0.0, 1.0);
}
