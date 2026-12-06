#version 450 compatibility

// Per-frame bookkeeping for the water simulation (movement of the grid, push strength, wake-up flags).

#define WATER_SIM_WRITE
#include "/lib/Water/WaterSim.glsl"

layout (local_size_x = 1, local_size_y = 1, local_size_z = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);

// texel 0: a water pixel was drawn right next to the player, texel 1: a boat was drawn
layout (r32ui) uniform uimage2D waterSimFlag;

uniform vec3 cameraPosition;
uniform vec3 relativeEyePosition;
uniform float frameTimeCounter;
uniform float frameTime;
uniform int isEyeInWater;

void main() {
	#ifdef WATER_SIM
	if (abs(frameTimeCounter - simCenter.w) > WATER_SIM_FRAMETIME) {
		#if WATER_SIM_DETECTION == 1
			// the flag is set by the shadow and water passes; keep it for a moment so short dropouts do not stop the waves
			bool seenNow = imageLoad(waterSimFlag, ivec2(0, 0)).r != 0u || isEyeInWater == 1;
			if (seenNow) simPrev.w = frameTimeCounter;
			bool nearWater = seenNow || abs(frameTimeCounter - simPrev.w) < 1.0; // abs(): frameTimeCounter wraps every hour
		#else
			// no culling: the water is pushed whenever you move (or swim), wherever the camera looks
			bool nearWater = true;
		#endif
		bool boat = imageLoad(waterSimFlag, ivec2(1, 0)).r != 0u;
		imageStore(waterSimFlag, ivec2(0, 0), uvec4(0u));
		imageStore(waterSimFlag, ivec2(1, 0), uvec4(0u));

		// "nothing is happening" is decided from the previous step; a boat wakes the simulation up
		simFlags.x = (simFlags.y != 0 && !boat) ? 1 : 0;
		simFlags.y = 1;

		vec3 playerPos = cameraPosition - relativeEyePosition;

		// keep the grid centered on the player
		vec2 movement = playerPos.xz - simCenter.xz;
		simCounter.xy += -WATER_SIM_TEXELS_PER_METER * movement;
		simMove.xy = ivec2(0);
		ivec2 whole = ivec2(trunc(simCounter.xy));
		if (any(notEqual(whole, ivec2(0)))) {
			simMove.xy = whole;
			simCounter.xy -= vec2(whole);
		}

		vec3 velocity = (playerPos - simPrev.xyz) / max(frameTime, 1e-3);
		velocity.y *= 1.2;
		float speed = length(velocity);
		simCounter.z = (10.0 + 10.0 * smoothstep(0.1, 13.0, speed)) * WATER_SIM_SIZE_SCALE;
		#if WATER_SIM_DETECTION == 0
			simCounter.w = (speed > 0.3 || isEyeInWater == 1) ? 1.0 : 0.0;
		#else
			simCounter.w = nearWater ? 1.0 : 0.0;
		#endif
	}
	#endif
}
