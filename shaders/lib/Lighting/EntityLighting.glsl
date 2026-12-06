// Forward lighting for translucent entities (gbuffers_entities_translucent).
// In Minecraft 26+ the player and other models are drawn after the deferred passes, so they must light themselves.
// The overworld version follows world0/deferred5.fsh (no screen space shadows, SSAO or GI).

#if defined IS_OVERWORLD

vec3 EntityLighting(in vec3 albedoRaw, in vec2 lightmapIn, in vec3 viewPosition, in vec3 normal, in vec4 specTexIn, in int materialID) {
	vec3 sceneData = vec3(0.0);

	vec3 albedo = SRGBtoLinear(albedoRaw);

	vec3 worldPos = mat3(gbufferModelViewInverse) * viewPosition;
	vec3 worldDir = normalize(worldPos);

	bool isGrass = materialID == 6 || materialID == 27 || materialID == 28 || materialID == 33;

	vec2 mcLightmap = lightmapIn;
	mcLightmap.g = isEyeInWater == 1 ? 0.75 : cube(mcLightmap.g);

	vec3 worldNormal = mat3(gbufferModelViewInverse) * normal;

	vec4 specTex = specTexIn;
	Material material = GetMaterialData(specTex);

	float rawNdotL = dot(worldNormal, worldLightVector);

	// Grass points up
	if (isGrass) worldNormal = vec3(0.0, 1.0, 0.0);

	float opaqueDepth = -viewPosition.z;
	float LdotV = dot(worldLightVector, -worldDir);

	float NdotV = saturate(dot(worldNormal, -worldDir));
	float NdotL = dot(worldNormal, worldLightVector);
	float halfwayNorm = inversesqrt(2.0 * LdotV + 2.0);
	float NdotH = (NdotL + NdotV) * halfwayNorm;
	float LdotH = LdotV * halfwayNorm + halfwayNorm;

	worldPos += gbufferModelViewInverse[3].xyz;

	// Clouds shadow
	float cloudShadow = mix(1.0, 0.03, wetness);

	// Sunlight
	vec3 waterTint = isEyeInWater == 1 ? vec3(0.6, 0.9, 1.2) / max(3.0, opaqueDepth * 0.1 * WATER_FOG_DENSITY) : vec3(1.0);
	vec3 sunlightMult = 64.0 * waterTint * SUNLIGHT_INTENSITY * directIlluminance * cloudShadow;
	vec3 diffuse = vec3(1.0);

	#ifdef TAA_ENABLED
		float dither = BlueNoiseTemporal();
	#else
		float dither = InterleavedGradientNoise(gl_FragCoord.xy);
	#endif

	float distortFactor;
	vec3 normalOffset = worldNormal * (dotSelf(worldPos) * 4e-5 + 2e-2) * (2.0 - saturate(NdotL));

	vec3 shadowProjPos = WorldPosToShadowProjPosBias(worldPos + normalOffset, distortFactor);

	float distanceFade = saturate(pow16(rcp(shadowDistance * shadowDistance) * dotSelf(worldPos)));

	vec2 blockerSearch = BlockerSearch(shadowProjPos, dither);

	if (materialID == 35 || materialID == 36) specTex.ba += 0.2;

	#if TEXTURE_FORMAT == 0 && defined MC_SPECULAR_MAP
		float hasSSScattering = step(64.5 / 255.0, specTex.b);
		float sssAmount = oneMinus(distanceFade) * remap(64.0 / 255.0, 1.0, specTex.b * hasSSScattering) * SUBSERFACE_SCATTERING_STRENTGH;
	#else
		float sssAmount = oneMinus(distanceFade) * remap(64.0 / 255.0, 1.0, specTex.a) * SUBSERFACE_SCATTERING_STRENTGH;
	#endif
	if (sssAmount > 1e-4) {
		vec3 subsurfaceScattering = CalculateSubsurfaceScattering(albedo, sssAmount, blockerSearch.y, LdotV);
		subsurfaceScattering *= eyeSkylightFix;
		sunlightMult *= 1.0 - sssAmount * 0.5;
		sceneData += subsurfaceScattering * sunlightMult;
	}

	vec3 shadow = vec3(0.0);
	vec3 specular = vec3(0.0);
	if (NdotL > 1e-3) {
		float penumbraScale = max(blockerSearch.x / distortFactor, 2.0 / realShadowMapRes);
		if (distanceFade < 1.0) shadow = PercentageCloserFilter(shadowProjPos, dither, penumbraScale);
		shadow = mix(shadow, vec3(1.0), distanceFade);

		if (maxOf(shadow) > 1e-6) {
			diffuse *= DiffuseHammon(LdotV, NdotV, NdotL, NdotH, material.roughness, albedo);

			specular = SpecularBRDF(LdotH, NdotV, rawNdotL, NdotH, sqr(material.roughness), material.f0) * mix(vec3(1.0), albedo, material.isMetal);
			specular *= SPECULAR_HIGHLIGHT_BRIGHTNESS + wetnessCustom;

			shadow *= saturate(mcLightmap.g * 1e6);
			shadow *= sunlightMult;
		}
	}

	// Skylight
	if (mcLightmap.g > 1e-5) {
		vec3 skylight = FromSH(skySHR, skySHG, skySHB, worldNormal);
		skylight *= worldNormal.y * 2.0 + 3.0;

		vec3 skySunLight = (worldNormal.y * 0.24 + 0.4) * directIlluminance;

		skylight = mix(skylight, skySunLight, wetness * 0.7);

		// lightning
		skylight = skylight * (0.8 - wetness * 0.2) + lightningColor * 1.2;

		sceneData += skylight * mcLightmap.g * SKYLIGHT_INTENSITY;
	}

	// Basic light
	sceneData += BASIC_BRIGHTNESS + nightVision * 0.1;

	float ao = 1.0;

	float bounce = CalculateFakeBouncedLight(worldNormal);
	sceneData += bounce * sqr(mcLightmap.g) * sunlightMult;

	// Block light
	#include "/lib/Lighting/BlockLighting.glsl"

	sceneData += shadow * diffuse;
	sceneData *= albedo;

	if (isEyeInWater == 0) material.isMetal *= 0.2 * smoothstep(0.3, 0.8, mcLightmap.g) + 0.8;
	sceneData *= oneMinus(material.isMetal);
	sceneData += shadow * specular;

	return clamp16F(sceneData);
}

#elif defined IS_NETHER

vec3 NetherLightingColor() {
	vec3 color = BiomeNetherWastesSmooth   * vec3(0.99, 0.34, 0.1) * 0.9;
	color +=	 BiomeWarpedForestSmooth   * vec3(0.79, 0.82, 1.0) * 0.5;
	color +=	 BiomeCrimsonForestSmooth  * vec3(1.0, 0.80, 0.57);
	color +=	 BiomeSoulSandValleySmooth * vec3(0.6, 0.77, 1.0)  * 0.35;
	color +=	 BiomeBasaltDeltasSmooth   * vec3(1.0, 0.78, 0.62) * 2.0;
	return color;
}

vec3 EntityLighting(in vec3 albedoRaw, in vec2 lightmapIn, in vec3 viewPosition, in vec3 normal, in vec4 specTexIn, in int materialID) {
	vec3 sceneData = vec3(0.0);

	vec3 blocklightColor = Blackbody(float(TORCHLIGHT_COLOR_TEMPERATURE));
	vec3 albedo = SRGBtoLinear(albedoRaw);

	vec3 worldPos = mat3(gbufferModelViewInverse) * viewPosition;
	vec3 worldDir = normalize(worldPos);
	worldPos += gbufferModelViewInverse[3].xyz;

	vec2 mcLightmap = lightmapIn;
	mcLightmap.g = cube(mcLightmap.g);

	vec3 worldNormal = mat3(gbufferModelViewInverse) * normal;

	Material material = GetMaterialData(specTexIn);

	if (materialID == 6 || materialID == 27 || materialID == 28 || materialID == 33) worldNormal = vec3(0.0, 1.0, 0.0);

	float NdotV = saturate(dot(worldNormal, -worldDir));
	float metalMask = oneMinus(material.isMetal * 0.9);

	// Basic light
	sceneData = NetherLightingColor() * metalMask * (worldNormal.y + 3.0) * (BASIC_BRIGHTNESS_NETHER + nightVision * 0.2);

	float ao = 1.0;

	// Block light
	#include "/lib/Lighting/BlockLighting.glsl"

	sceneData *= albedo;

	return clamp16F(sceneData);
}

#else // The End

vec3 EntityLighting(in vec3 albedoRaw, in vec2 lightmapIn, in vec3 viewPosition, in vec3 normal, in vec4 specTexIn, in int materialID) {
	vec3 sceneData = vec3(0.0);

	vec3 blocklightColor = Blackbody(float(TORCHLIGHT_COLOR_TEMPERATURE));
	vec3 albedo = SRGBtoLinear(albedoRaw);

	vec3 worldPos = mat3(gbufferModelViewInverse) * viewPosition;
	vec3 worldDir = normalize(worldPos);
	worldPos += gbufferModelViewInverse[3].xyz;

	vec2 mcLightmap = lightmapIn;
	mcLightmap.g = cube(mcLightmap.g);

	vec3 worldNormal = mat3(gbufferModelViewInverse) * normal;

	Material material = GetMaterialData(specTexIn);

	if (materialID == 6 || materialID == 27 || materialID == 28 || materialID == 33) worldNormal = vec3(0.0, 1.0, 0.0);

	float NdotV = saturate(dot(worldNormal, -worldDir));
	float NdotL = max0(dot(worldNormal, worldLightVector));

	// Sun (no shadows for translucent entities in the End)
	vec3 sunlightMult = darkEnd ? vec3(0.04, 0.03, 0.06) : vec3(3.0, 2.7, 2.0);

	// Basic light
	sceneData = vec3(BASIC_BRIGHTNESS_END + nightVision * 0.1) * (darkEnd ? vec3(0.2, 0.15, 0.3) : vec3(1.0));
	sceneData += sunlightMult * NdotL * 0.5;

	float ao = 1.0;

	// Block light
	#include "/lib/Lighting/BlockLighting.glsl"

	sceneData *= albedo;
	sceneData *= oneMinus(material.isMetal * 0.8);

	return clamp16F(sceneData);
}

#endif
