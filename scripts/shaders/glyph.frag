#version 450
layout(set = 0, binding = 0) uniform texture2D atlas_tex;
layout(set = 0, binding = 1) uniform sampler atlas_samp;

layout(location = 0) in vec2 v_uv;
layout(location = 1) in vec4 v_color;
layout(location = 0) out vec4 out_color;

void main() {
  vec4 texel = texture(sampler2D(atlas_tex, atlas_samp), v_uv);
  out_color = v_color * texel;
}
