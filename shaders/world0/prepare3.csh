#version 450 compatibility

// End of the water simulation frame: remember where the player was.

#define WATER_SIM_WRITE
#include "/lib/Water/WaterSim.glsl"

layout (local_size_x = 1, local_size_y = 1, local_size_z = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);

uniform vec3 cameraPosition;
uniform vec3 relativeEyePosition;
uniform float frameTimeCounter;

void main() {
	#ifdef WATER_SIM
	vec3 playerPos = cameraPosition - relativeEyePosition;
	if (abs(frameTimeCounter - simCenter.w) > WATER_SIM_FRAMETIME) {
		simCenter = vec4(playerPos, frameTimeCounter);
	}
	simPrev.xyz = playerPos;
	#endif
}
