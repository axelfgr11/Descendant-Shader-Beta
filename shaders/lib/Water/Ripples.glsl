// Rain ripples: Zavie / Ctrl-Alt-Test, https://www.shadertoy.com/view/ldfyzl (used with the author's permission)

#ifndef WATER_RIPPLES_GLSL
#define WATER_RIPPLES_GLSL

#define WATER_RIPPLE_RAIN
#define WATER_RIPPLE_STRENGTH 1.5 // [0.5 1.0 1.5 2.0 2.5 3.0 4.0 5.0]
#define RIPPLE_INTENSITY 0.85 // [0.5 0.6 0.7 0.8 0.85 0.9 1.0 1.2 1.5]
#define WATER_WAVE_STYLE 1 // [0 1]
#define WATER_WAVE_ECLIPSE_STRENGTH 1.0 // [0.5 1.0 1.5 2.0 3.0 4.0 6.0 8.0]

//------------------------------------------------------------------------------------------------//

vec2 RainRipples(in vec2 pos) {
	const float waveFrequency = 21.0;
	const float eps = 1e-2;

	vec2 uv = pos * (5.0 * RIPPLE_INTENSITY);
	vec2 cell0 = floor(uv);
	float time = 0.9 * frameTimeCounter;

	vec2 circles = vec2(0.0);

	for (int j = -1; j <= 1; ++j) {
		for (int i = -1; i <= 1; ++i) {
			vec2 cell = cell0 + vec2(i, j);

			vec3 p3 = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
			p3 += dot(p3, p3.yzx + 19.19);
			vec3 hash = fract((p3.xxy + p3.yzz) * p3.zyx);

			vec2 v = cell + hash.xy - uv;
			float t = fract(time + hash.z);
			float len = length(v);

			float d = len - 2.0 * RIPPLE_INTENSITY * t;
			if (d >= eps || d <= -0.6 - eps) continue;

			float d1 = d - eps;
			float d2 = d + eps;
			float p1 = sin(waveFrequency * d1) * smoothstep(-0.6, -0.3, d1) * oneMinus(smoothstep(-0.3, 0.0, d1));
			float p2 = sin(waveFrequency * d2) * smoothstep(-0.6, -0.3, d2) * oneMinus(smoothstep(-0.3, 0.0, d2));

			circles += v * ((p2 - p1) * sqr(oneMinus(t)) * (0.25 / eps) * rcp(max(len, 1e-4)));
		}
	}

	return circles * (1.0 / 9.0);
}

vec2 WaterRippleOffset(in vec3 worldPos, in float skyExposure, in float viewDist) {
	#ifdef WATER_RIPPLE_RAIN
		if (wetnessCustom > 1e-2 && skyExposure > 1e-3 && viewDist < 35.0) {
			float fade = wetnessCustom * skyExposure * oneMinus(smoothstep(10.0, 35.0, viewDist));
			return RainRipples(worldPos.xz) * (0.6 * fade * WATER_RIPPLE_STRENGTH);
		}
	#endif

	return vec2(0.0);
}

//------------------------------------------------------------------------------------------------//

#if WATER_INTERACTION == 1

uniform vec3 waterEnteredPosition;
uniform float waterEnteredTime;
uniform vec3 waterEnteredVelocity;
uniform vec3 waterExitedPosition;
uniform float waterExitedTime;
uniform vec3 waterExitedVelocity;

float SimpleEnterWave(in vec3 worldPos) {
	vec3 playerPos = waterExitedPosition;
	float waterTime = waterExitedTime;
	vec3 playerVelocity = waterExitedVelocity;

	if (isEyeInWater == 1) {
		playerPos = waterEnteredPosition;
		waterTime = waterEnteredTime;
		playerVelocity = waterEnteredVelocity;
	}

	const float waveSpeed = 1.9;
	const float waveWidth = 0.35;
	const float waveRange = 4.0;

	float dist = length(worldPos - playerPos);
	if (dist >= waveRange) return 0.0;

	float front = dist - (frameTimeCounter - waterTime) * waveSpeed;
	float strength = 0.45 + 0.35 * smoothstep(2.0, 20.0, length(playerVelocity));

	return strength * expf(-sqr(front / waveWidth)) * sqr(oneMinus(dist * rcp(waveRange)));
}

#endif

//------------------------------------------------------------------------------------------------//

#if WATER_WAVE_STYLE == 1

float SwellHeight(in vec2 pos, in float time) {
	float height = texture(noisetex, pos * (1.0 / 37.0) + vec2(0.9, 0.4) * time).b;
	height += 0.6 * texture(noisetex, pos * (1.0 / 17.0) + vec2(-0.5, 0.8) * time).b;
	height += 0.35 * texture(noisetex, pos * (1.0 / 7.0) + vec2(0.3, -1.2) * time).b;
	return height;
}

vec3 EclipseWaveNormal(in vec2 pos, in float viewDist) {
	float time = frameTimeCounter * 0.035 * WATER_WAVE_SPEED;
	float stepSize = 0.4 + min(viewDist * (1.0 / 256.0), 2.5);

	float h0 = SwellHeight(pos, time);
	float hx = SwellHeight(pos + vec2(stepSize, 0.0), time);
	float hz = SwellHeight(pos + vec2(0.0, stepSize), time);

	vec2 slope = vec2(hx - h0, hz - h0) * (0.235 * WATER_WAVE_ECLIPSE_STRENGTH / stepSize);
	return normalize(vec3(slope * WATER_WAVE_HEIGHT, 1.0));
}

#endif

#endif
