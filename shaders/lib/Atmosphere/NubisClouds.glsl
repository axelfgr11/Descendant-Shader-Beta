// Needs colortex8 (CloudShape_128.bin) and colortex9 (CloudDetail_32.bin) as 3D textures, see shaders.properties
// Include after Atmosphere.glsl and VolumetricClouds.glsl

#ifndef NUBIS_CLOUDS_GLSL
#define NUBIS_CLOUDS_GLSL

uniform sampler3D colortex8;
uniform sampler3D colortex9;

#define NUBIS_SUN_SCALE (90.0 * NUBIS_BRIGHTNESS)
#define NUBIS_SKY_SCALE (1.4 * NUBIS_BRIGHTNESS)

#define NUBIS_WIND_SCALE 0.2
#define NUBIS_EXTINCTION 0.05

//------------------------------------------------------------------------------------------------//

float nubisScale = mix(NUBIS_CLEAR_SCALE, NUBIS_RAIN_SCALE, wetness);
vec3 nubisWind = vec3(2e-3, 2e-4, 1e-3) * (worldTimeCounter * NUBIS_SPEED * NUBIS_WIND_SCALE);

float NubisLayerHeight(in vec3 pos, in CloudProperties cloudProperties) {
	float y = length(pos + vec3(0.0, planetRadius, 0.0)) - planetRadius;
	return (y - cloudProperties.altitude) * rcp(cloudProperties.thickness);
}

float NubisDensity(in vec3 pos, in float h, in float thickness, in float coverageAmount, in bool sampleDetail) {
	float weather = textureLod(colortex8, vec3(pos.x * 8.5e-5, NUBIS_COVERAGE_NOISE_OFFSET, pos.z * 8.5e-5) + nubisWind, 0.0).g;
	float coverage = saturate((weather - (1.0 - 1.5 * coverageAmount)) / 0.35);
	if (coverage <= 0.0) return 0.0;

	vec3 shapePos = vec3(pos.x + 25.0 * h, h * thickness, pos.z - 10.0 * h);
	vec4 shape = textureLod(colortex8, shapePos * (NUBIS_BASE_NOISE_SCALE * nubisScale) + nubisWind * 10.0, 0.0);

	float worleyFBM = dot(shape.gba, vec3(0.625, 0.25, 0.125));
	float density = remap(worleyFBM - 1.0, 1.0, shape.r);

	density *= smoothstep(0.0, 0.12, h) * oneMinus(smoothstep(0.35, 1.0, h));
	density = saturate((density - oneMinus(coverage)) / max(coverage, 1e-4)) * coverage;

	if (sampleDetail && density > 1e-4) {
		vec3 detailNoise = textureLod(colortex9, shapePos * (NUBIS_DETAILED_NOISE_SCALE * nubisScale) + nubisWind * 40.0, 0.0).rgb;
		float detailFBM = dot(detailNoise, vec3(0.625, 0.25, 0.125));
		float erosion = mix(detailFBM, 1.0 - detailFBM, saturate(h * 5.0)) * (0.35 * NUBIS_DETAILED_NOISE_STRENGTH);

		density = saturate((density - erosion) / max(oneMinus(erosion), 1e-4));
	}

	return density;
}

#ifndef NUBIS_NO_MARCH // cloud shadow only needs the density
float NubisLightDepth(in vec3 pos, in CloudProperties cloudProperties, in float coverageAmount, in float jitter) {
	float depth = 0.0;
	float len = 30.0;

	for (int i = 0; i < NUBIS_LIGHTING_STEPS; i++, len *= 1.6) {
		vec3 lightStep = worldLightVector * len;
		vec3 samplePos = pos + lightStep * jitter;

		float h = NubisLayerHeight(samplePos, cloudProperties);
		if (h > 0.0 && h < 1.0) {
			depth += NubisDensity(samplePos, h, cloudProperties.thickness, coverageAmount, i < 3) * len;
		}

		pos += lightStep;
	}

	return depth;
}

// Multiple scattering octaves, weights already applied
vec3 NubisPhases(in float cosTheta) {
	vec3 phases;
	phases.x = mix(HenyeyGreensteinPhase(cosTheta, 0.6),  HenyeyGreensteinPhase(cosTheta, -0.3),   0.25);
	phases.y = mix(HenyeyGreensteinPhase(cosTheta, 0.3),  HenyeyGreensteinPhase(cosTheta, -0.15),  0.25) * 0.5;
	phases.z = mix(HenyeyGreensteinPhase(cosTheta, 0.15), HenyeyGreensteinPhase(cosTheta, -0.075), 0.25) * 0.25;
	return phases;
}

void NubisCumulus(
	in CloudProperties cloudProperties, in vec3 worldDir,
	in float startLength, in float endLength, in float dither, in float qualityScale,
	out float scatteringSun, out float scatteringSky, out float transmittance, out vec3 hitPos
) {
	float coverageAmount = min(cloudProperties.coverage, 1.5);

	float stepCount = mix(28.0, 14.0, saturate(abs(worldDir.y) * 1.5));
	stepCount = clamp(floor(stepCount * NUBIS_QUALITY * qualityScale), 4.0, 256.0);
	uint raySteps = uint(stepCount);

	float rayLength = clamp(endLength - startLength, 0.0, 2e4) * rcp(stepCount);
	vec3 rayStep = worldDir * rayLength;
	vec3 rayPos = worldDir * (startLength + rayLength * dither) + cameraPosition;

	float sigma = cloudProperties.density * NUBIS_EXTINCTION;
	float sigmaStep = sigma * rayLength;
	float powderAmount = saturate(NUBIS_OUTSCATTER_FACTOR * 0.35);
	vec3 phases = NubisPhases(dot(worldDir, worldLightVector)) * oneMinus(wetness * 0.6);

	scatteringSun = 0.0;
	scatteringSky = 0.0;
	transmittance = 1.0;

	vec3 hitAccum = vec3(0.0);
	float hitWeight = 0.0;

	for (uint i = 0u; i < raySteps; ++i, rayPos += rayStep) {
		if (transmittance < minTransmittance) break;

		float h = NubisLayerHeight(rayPos, cloudProperties);
		if (h <= 0.0 || h >= 1.0) continue;

		float density = NubisDensity(rayPos, h, cloudProperties.thickness, coverageAmount, true);
		if (density < 2e-3) continue;

		float jitter = hash2(fract(rayPos)).x * 0.4 + 0.3;
		float lightDepth = NubisLightDepth(rayPos, cloudProperties, coverageAmount, jitter);

		float lightTransmittance = expf(-lightDepth * sigma * 0.25);
		float sunEnergy = phases.x * pow4(lightTransmittance) + phases.y * sqr(lightTransmittance) + phases.z * lightTransmittance;
		sunEnergy *= mix(1.0, saturate(oneMinus(expf(-density * 6.0)) * 2.0), powderAmount);

		float skyEnergy = (NUBIS_BOTTOM_BRIGHTNESS + oneMinus(NUBIS_BOTTOM_BRIGHTNESS) * sqrt(h)) * oneMinus(0.6 * density) * 0.7;

		float stepTransmittance = expf(-density * sigmaStep);
		float cloudSample = transmittance * oneMinus(stepTransmittance);

		scatteringSun += sunEnergy * cloudSample;
		scatteringSky += skyEnergy * cloudSample;

		hitAccum += rayPos * transmittance;
		hitWeight += transmittance;

		transmittance *= stepTransmittance;
	}

	hitPos = hitWeight > 0.0 ? hitAccum / hitWeight : rayPos;
}
#endif

//------------------------------------------------------------------------------------------------//

#ifdef BLOCKY_CLOUDS

vec3 blockyWind = vec3(1.0, 0.0, 0.45) * (worldTimeCounter * 2.5 * BLOCKY_CLOUD_SPEED);

float BlockyNoise(in vec2 p) {
	vec2 i = floor(p);
	vec2 f = curve(fract(p));

	float a = hash2(i.xyx).x;
	float b = hash2((i + vec2(1.0, 0.0)).xyx).x;
	float c = hash2((i + vec2(0.0, 1.0)).xyx).x;
	float d = hash2((i + 1.0).xyx).x;

	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float BlockyField(in vec2 pos) {
	const float scale = 1.0 / (BLOCKY_CLOUD_SIZE * 5.0);
	pos *= scale;

	return BlockyNoise(pos) * 0.6 + BlockyNoise(pos * 2.7 + 13.7) * 0.3 + BlockyNoise(pos * 7.1 + 41.3) * 0.1;
}

#ifndef NUBIS_NO_MARCH
void BlockyClouds(
	in CloudProperties cloudProperties, in vec3 worldDir, in float dither, in float qualityScale,
	out float scatteringSun, out float scatteringSky, out float transmittance, out vec3 hitPos
) {
	scatteringSun = 0.0;
	scatteringSky = 0.0;
	transmittance = 1.0;
	hitPos = cameraPosition + worldDir * 1000.0;

	vec3 rayOrigin = cameraPosition + blockyWind;
	vec3 safeDir = mix(worldDir, vec3(1e-5), vec3(lessThan(abs(worldDir), vec3(1e-5))));

	float ty0 = (cloudProperties.altitude - rayOrigin.y) / safeDir.y;
	float ty1 = (cloudProperties.maxAltitude - rayOrigin.y) / safeDir.y;
	float tNear = max(min(ty0, ty1), 0.0);
	float tFar = min(max(ty0, ty1), 5e4);
	if (tFar <= tNear || tNear > 4e4) return;

	float threshold = 0.8 - 0.65 * cloudProperties.coverage;
	int maxSteps = int(72.0 * qualityScale);

	float t = tNear;
	for (int i = 0; i < maxSteps; ++i) {
		if (t >= tFar) break;

		float size = BLOCKY_CLOUD_SIZE * exp2(floor(log2(max(t / (BLOCKY_CLOUD_SIZE * 24.0), 1.0))));

		vec3 p = rayOrigin + worldDir * (t + 1e-3 * size);
		vec2 cell = floor(p.xz / size);
		vec3 boxMin = vec3(cell.x * size, cloudProperties.altitude, cell.y * size);
		vec3 boxMax = vec3(boxMin.x + size, cloudProperties.maxAltitude, boxMin.z + size);

		vec3 t1 = (boxMin - rayOrigin) / safeDir;
		vec3 t2 = (boxMax - rayOrigin) / safeDir;
		vec3 tMin = min(t1, t2);
		float tEnter = maxOf(tMin);
		float tExit = minOf(max(t1, t2));

		if (BlockyField((cell + 0.5) * size) > threshold) {
			float tHit = max(tEnter, tNear);
			vec3 hit = rayOrigin + worldDir * tHit;

			vec3 normal = -sign(safeDir) * step(tMin.yzx, tMin.xyz) * step(tMin.zxy, tMin.xyz);
			if (dotSelf(normal) < 0.5) normal = vec3(0.0, 1.0, 0.0);

			vec3 center = (boxMin + boxMax) * 0.5;
			vec3 halfSize = (boxMax - boxMin) * 0.5;
			vec3 offset = hit - center;
			vec3 side = sign(offset);

			float radius = max(BLOCKY_CLOUD_ROUNDNESS * min(halfSize.x, halfSize.y), 1e-3);
			vec3 edge = oneMinus(saturate((halfSize - abs(offset)) / radius));

			if (BlockyField(vec2(center.x + side.x * size, center.z)) > threshold) edge.x = 0.0;
			if (BlockyField(vec2(center.x, center.z + side.z * size)) > threshold) edge.z = 0.0;
			edge *= edge * oneMinus(abs(normal));

			vec3 bent = normalize(normal + edge * side * 1.4);
			float alpha = cloudProperties.density * oneMinus(0.4 * maxOf(edge));

			float wrap = saturate(dot(bent, worldLightVector) * 0.7 + 0.3);
			float sunEnergy = 0.1 * wrap * (0.6 + 4.0 * HenyeyGreensteinPhase(dot(worldDir, worldLightVector), 0.6));
			float skyEnergy = 0.14 * (0.35 + 0.65 * (bent.y * 0.5 + 0.5));

			scatteringSun = sunEnergy * alpha;
			scatteringSky = skyEnergy * alpha;
			transmittance = 1.0 - alpha;
			hitPos = hit - blockyWind;
			return;
		}

		t = max(tExit, t) + 1e-3 * size;
	}
}
#endif

#endif

//------------------------------------------------------------------------------------------------//

float NubisCloudTransmittance(in vec3 worldPos, in CloudProperties cloudProperties) {
	if (worldLightVector.y < 0.02) return 1.0;

	float tBottom = (cloudProperties.altitude - worldPos.y) / worldLightVector.y;
	float tTop = (cloudProperties.maxAltitude - worldPos.y) / worldLightVector.y;
	if (tTop <= 0.0) return 1.0;
	tBottom = max(tBottom, 0.0);

	#ifdef BLOCKY_CLOUDS
		vec3 midPos = worldPos + worldLightVector * ((tBottom + tTop) * 0.5);
		float threshold = 0.8 - 0.65 * cloudProperties.coverage;
		float solid = step(threshold, BlockyField((floor((midPos.xz + blockyWind.xz) / BLOCKY_CLOUD_SIZE) + 0.5) * BLOCKY_CLOUD_SIZE));

		return mix(1.0, oneMinus(cloudProperties.density), solid);
	#else
		float coverageAmount = min(cloudProperties.coverage, 1.5);

		float opticalDepth = 0.0;
		for (int i = 0; i < 4; i++) {
			vec3 samplePos = worldPos + worldLightVector * mix(tBottom, tTop, (float(i) + 0.5) * 0.25);
			float h = saturate((samplePos.y - cloudProperties.altitude) * rcp(cloudProperties.thickness));
			opticalDepth += NubisDensity(samplePos, h, cloudProperties.thickness, coverageAmount, false);
		}

		return expf(-opticalDepth * (tTop - tBottom) * 0.25 * cloudProperties.density * NUBIS_EXTINCTION);
	#endif
}

#endif
