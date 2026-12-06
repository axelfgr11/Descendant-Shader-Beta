#version 450 compatibility

// Wave simulation step 1: advances the field, moves it with the player, adds the push of the player and of boats.
// Wave equation: https://www.shadertoy.com/view/wdtyDH (used with the author's permission).

#define WATER_SIM_WRITE
#define WATER_SIM_STEP
#include "/lib/Water/WaterSim.glsl"

layout (local_size_x = 32, local_size_y = 32, local_size_z = 1) in;
#if WATER_SIM_SCALE == 0 && WATER_SIM_DISTANCE == 1
	const ivec3 workGroups = ivec3(16, 16, 1);
#elif WATER_SIM_SCALE == 0 && WATER_SIM_DISTANCE == 2
	const ivec3 workGroups = ivec3(32, 32, 1);
#elif WATER_SIM_SCALE == 0 && WATER_SIM_DISTANCE == 3
	const ivec3 workGroups = ivec3(48, 48, 1);
#elif WATER_SIM_SCALE == 0 && WATER_SIM_DISTANCE == 4
	const ivec3 workGroups = ivec3(64, 64, 1);
#elif WATER_SIM_SCALE == 1 && WATER_SIM_DISTANCE == 1
	const ivec3 workGroups = ivec3(32, 32, 1);
#elif WATER_SIM_SCALE == 1 && WATER_SIM_DISTANCE == 2
	const ivec3 workGroups = ivec3(64, 64, 1);
#elif WATER_SIM_SCALE == 1 && WATER_SIM_DISTANCE == 3
	const ivec3 workGroups = ivec3(96, 96, 1);
#elif WATER_SIM_SCALE == 1 && WATER_SIM_DISTANCE == 4
	const ivec3 workGroups = ivec3(128, 128, 1);
#elif WATER_SIM_SCALE == 2 && WATER_SIM_DISTANCE == 1
	const ivec3 workGroups = ivec3(64, 64, 1);
#elif WATER_SIM_SCALE == 2 && WATER_SIM_DISTANCE == 2
	const ivec3 workGroups = ivec3(128, 128, 1);
#elif WATER_SIM_SCALE == 2 && WATER_SIM_DISTANCE == 3
	const ivec3 workGroups = ivec3(192, 192, 1);
#elif WATER_SIM_SCALE == 2 && WATER_SIM_DISTANCE == 4
	const ivec3 workGroups = ivec3(256, 256, 1);
#endif

const ivec2 resolution = ivec2(WATER_SIM_RES);

uniform float frameTimeCounter;

layout (rg16f) uniform image2D waveSim;
layout (rgba16f) uniform readonly image2D waveSim2;
layout (r16f) uniform image2D waterSimInject;

float LoadHeight(in ivec2 texel) {
	texel = clamp(texel, ivec2(WATER_SIM_STRIDE), resolution - ivec2(WATER_SIM_STRIDE));
	return imageLoad(waveSim2, texel).r;
}

void main() {
	#ifdef WATER_SIM
	if (abs(frameTimeCounter - simCenter.w) > WATER_SIM_FRAMETIME && (simFlags.x == 0 || simCounter.w > 0.5)) {
		ivec2 texel = ivec2(gl_GlobalInvocationID.xy);
		float dist = length(vec2(texel) - 0.5 * vec2(resolution));
		if (dist >= float(resolution.x)) return;

		// the grid follows the player
		ivec2 source = clamp(texel - simMove.xy, ivec2(1), resolution - ivec2(1));
		vec2 state = imageLoad(waveSim2, source).rg;

		float neighbours = LoadHeight(source + ivec2(WATER_SIM_STRIDE, 0)) + LoadHeight(source - ivec2(WATER_SIM_STRIDE, 0))
						 + LoadHeight(source + ivec2(0, WATER_SIM_STRIDE)) + LoadHeight(source - ivec2(0, WATER_SIM_STRIDE));
		float edgeFade = 1.0 - smoothstep(0.25 * resolution.x, 0.49 * resolution.x, dist);

		state = WaveStep(state, neighbours, edgeFade);

		// the player pushes the water
		if (simCounter.w > 0.5) {
			float radius = simCounter.z;
			state.x += 1.0 - smoothstep(0.7 * radius, radius, dist);
		}

		// boats (written by the entity pass)
		float inject = imageLoad(waterSimInject, texel).r;
		if (inject > 0.0) {
			state.x += inject * 0.5;
			imageStore(waterSimInject, texel, vec4(0.0));
		}

		if (abs(state.x) > 0.0) simFlags.y = 0;

		imageStore(waveSim, texel, vec4(state, 0.0, 0.0));
	}
	#endif
}
