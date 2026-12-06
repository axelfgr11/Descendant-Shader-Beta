// Water physics: a wave height field simulated by compute shaders (prepare .. prepare3).
// Wave equation: https://www.shadertoy.com/view/wdtyDH (used with the author's permission).
// The grid follows the player, the player (and boats) push the water.
// Works on Iris 1.7.x: "player in water" comes from nearby water pixels, boats from the entity pass.

#ifndef WATER_SIM_GLSL
#define WATER_SIM_GLSL

#define WATER_INTERACTION 0 // [0 1 2]
#define WATER_SIM_STRENGTH 1.0 // [0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0 3.0 4.0 5.0 6.0]
#define WATER_SIM_SCALE 0 // [0 1 2]
#define WATER_SIM_DISTANCE 1 // [1 2 3 4]
#define WATER_SIM_FRAMERATE 30 // [30 60]
#define WATER_SIM_DETECTION 0 // [0 1]
//#define PUDDLE_WAVE_SIM // Rain puddles on the ground react to the wave simulation (walk through them)

// WATER_SIM_DETECTION: 0 = always on while you move (no culling), 1 = smart (needs water pixels near your feet)
// WATER_INTERACTION: 0 = off, 1 = simple (small ring where you enter / leave the water), 2 = wave simulation
#if WATER_INTERACTION == 2
	#define WATER_SIM 1
#endif

// resolution of the simulation: 50% / 100% / 200% (20 / 40 / 80 texels per meter)
#if WATER_SIM_SCALE == 0
	#define WATER_SIM_TEXELS_PER_METER 20.0
	#define WATER_SIM_DELTA 0.6
	#define WATER_SIM_SIZE_SCALE 0.5
#elif WATER_SIM_SCALE == 1
	#define WATER_SIM_TEXELS_PER_METER 40.0
	#define WATER_SIM_DELTA 1.0
	#define WATER_SIM_SIZE_SCALE 1.0
#else
	#define WATER_SIM_TEXELS_PER_METER 80.0
	#define WATER_SIM_DELTA 1.4
	#define WATER_SIM_SIZE_SCALE 2.0
#endif

// grid size in texels: 512 x distance x scale (distance 1 = 25.6 m around the player)
#define WATER_SIM_RES (512 * WATER_SIM_DISTANCE * (1 << WATER_SIM_SCALE))
const float WATER_SIM_FRAMETIME = 1.0 / float(WATER_SIM_FRAMERATE);

#ifdef WATER_SIM
#ifdef WATER_SIM_WRITE
layout(std430, binding = 5) buffer WaterSimSSBO {
#else
layout(std430, binding = 5) readonly buffer WaterSimSSBO {
#endif
	vec4 simCenter;   // xyz: world position of the sim center, w: time of the last sim step
	vec4 simPrev;     // xyz: player position of the previous frame
	vec4 simCounter;  // xy: fractional movement (texels), z: push radius (texels), w: player on water (0/1)
	ivec4 simMove;    // xy: whole-texel movement of this step
	ivec4 simFlags;   // x: nothing is happening (skip the sim), y: check flag
};
#endif

#ifdef WATER_SIM_STEP
// neighbour taps are 2 texels apart at 30 FPS, which keeps the wave speed when the step runs every other frame
#if WATER_SIM_FRAMERATE == 30
	const int WATER_SIM_STRIDE = 2;
#else
	const int WATER_SIM_STRIDE = 1;
#endif

// one step of the damped wave equation, state = (height, velocity), neighbours = sum of the four neighbouring heights
vec2 WaveStep(in vec2 state, in float neighbours, in float edgeFade) {
	float height = state.x;
	float velocity = state.y;

	velocity += WATER_SIM_DELTA * 0.25 * (neighbours - 4.0 * height);
	height += WATER_SIM_DELTA * velocity;

	velocity -= 0.0014 * WATER_SIM_DELTA * height;
	velocity *= (1.0 - 0.006 * WATER_SIM_DELTA) * edgeFade;
	height *= 0.985 * edgeFade;

	return vec2(height, velocity);
}
#endif

#endif
