#version 450

layout(location = 0) out vec4 out_color;

void main() {
	vec2 pos[3] = vec2[](vec2(-0.8, -0.8), vec2(0.8, -0.8), vec2(-0.8, 0.8));
	gl_Position = vec4(pos[gl_VertexIndex], 0.0, 1.0);
	out_color = vec4(0.3, 0.7, 1.0, 0.3);
}
