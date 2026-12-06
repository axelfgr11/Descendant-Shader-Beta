#version 450 compatibility

out vec3 albedoData;

/* DRAWBUFFERS:0 */

#define RAIN_PARTICLE_INTENSITY 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0 2.5 3.0 4.0 5.0]

uniform sampler2D tex;

in vec2 texcoord;
in float tint;


void main() {
    float albedoAlpha = clamp(texture(tex, texcoord * vec2(4.0, 2.0)).a * RAIN_PARTICLE_INTENSITY, 0.0, 1.0);

    if (albedoAlpha < 0.1) discard;

	albedoData = vec3(0.0, 0.0, albedoAlpha * tint);
}
