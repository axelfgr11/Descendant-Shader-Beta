
layout(location = 0) out vec4 albedoData;
layout(location = 1) out vec3 colortex7Out;
layout(location = 2) out vec4 colortex3Out;

/* DRAWBUFFERS:673 */

#include "/lib/Head/Common.inc"

#define BOAT_LEAK_FIX

#include "/lib/Water/WaterSim.glsl"

#ifdef WATER_SIM
	uniform mat4 gbufferModelViewInverse;
	uniform vec3 cameraPosition;
	layout (r16f) uniform image2D waterSimInject;
	layout (r32ui) uniform uimage2D waterSimFlag;
#endif

uniform sampler2D tex;
#ifdef MC_NORMAL_MAP
    uniform sampler2D normals;
#endif
#ifdef MC_SPECULAR_MAP
    uniform sampler2D specular;
#endif

uniform float wetnessCustom;

uniform vec4 entityColor;

in vec4 tint;
in vec2 texcoord;
in vec4 viewPos;

in vec2 lightmap;

//flat in mat3 tbnMatrix;

in vec3 flatNormal; // Dont't use flat in

flat in int materialIDs;

#include "/lib/Surface/ManualTBN.glsl"

float bayer2 (vec2 a) { a = 0.5 * floor(a); return fract(1.5 * fract(a.y) + a.x); }
#define bayer4(a) (bayer2(0.5 * (a)) * 0.25 + bayer2(a))

void main() {
	vec4 texColor = texture(tex, texcoord);
	vec4 albedo = texColor * tint;

	// Minecraft 26+ can send a vertex alpha below 1 for solid models (the player looks see-through).
	// 0 = vanilla (texture alpha x vertex alpha), 1 = texture alpha only, 2 = cutout (fully opaque)
	#if ENTITY_TRANSLUCENCY == 1
		albedo.a = texColor.a;
	#elif ENTITY_TRANSLUCENCY == 2
		albedo.a = texColor.a < 0.1 ? 0.0 : 1.0;
	#endif

	#ifdef ENTITY_STATUS_COLOR
		albedo.rgb = mix(albedo.rgb, entityColor.rgb, entityColor.a);
	#endif

	if (materialIDs == 12) albedo = vec4(0.6, 0.5, 1.0, 1.0);

	#ifdef WHITE_WORLD
		albedo.rgb = vec3(1.0);
	#endif

    mat3 tbnMatrix = manualTBN(viewPos.xyz, texcoord);

	if (albedo.a < 0.1
	#ifdef BOAT_LEAK_FIX
	 	&& materialIDs != 14
	#endif
	) { discard; return; }

	#ifdef WATER_SIM
		// boats push the water: mark the cell of this fragment in the simulation grid
		if (materialIDs == 14) {
			vec3 boatPos = (gbufferModelViewInverse * viewPos).xyz + cameraPosition;
			ivec2 boatCell = ivec2((boatPos.xz - simCenter.xz) * WATER_SIM_TEXELS_PER_METER + 0.5 * float(WATER_SIM_RES));
			if (all(greaterThanEqual(boatCell, ivec2(0))) && all(lessThan(boatCell, ivec2(WATER_SIM_RES)))) {
				imageStore(waterSimInject, boatCell, vec4(1.0));
				imageStore(waterSimFlag, ivec2(1, 0), uvec4(1u));
			}
		}
	#endif

	#ifdef MC_SPECULAR_MAP
		vec4 specularData = texture(specular, texcoord);
	#else
		vec4 specularData = vec4(0.0);
	#endif

    #ifdef MC_NORMAL_MAP
        vec3 normalData = texture(normals, texcoord).rgb;
        DecodeNormalTex(normalData);
    #else
        vec3 normalData = vec3(0.0, 0.0, 1.0);
    #endif

	#if defined IS_OVERWORLD
		if (wetnessCustom > 1e-2 && materialIDs != 12) {
			float wetFact = wetnessCustom;
			wetFact *= remap(0.5, 0.9, tbnMatrix[2].y);
			wetFact *= saturate(lightmap.y * 10.0 - 9.0);

			#ifdef MC_NORMAL_MAP
				normalData = mix(normalData.xyz, vec3(0.0, 0.0, 1.0), wetFact);
			#endif

			#ifdef FORCE_WET_EFFECT
				specularData.r = mix(specularData.r, 1.0, wetFact);
				specularData.g = max(specularData.b, 0.04 * wetFact);
			#endif

			vec3 wetAlbedo = ColorSaturation(albedo.rgb, 0.75) * 0.85;
			#ifdef POROSITY
				float porosity = specularData.b > 64.5 / 255.0 ? 0.0 : remap(specularData.b, 0.0, 64.0 / 255.0) * 0.7;
				wetAlbedo *= oneMinus(porosity) / oneMinus(porosity * wetAlbedo);
			#endif
			albedo.rgb = mix(albedo.rgb, wetAlbedo, wetFact);
		}
	#endif

	#if TEXTURE_FORMAT == 0 && defined MC_SPECULAR_MAP
		if (materialIDs == 13) {
			specularData.rg = vec2(1.0, 0.04); 
			#if SUBSERFACE_SCATTERING_MODE == 1
				specularData.b = max(0.65, specularData.b);
			#elif SUBSERFACE_SCATTERING_MODE == 0
				specularData.b = 0.65;
			#endif
		}
	#elif SUBSERFACE_SCATTERING_MODE < 2
		specularData.a = 0.0;
		if (materialIDs == 13) specularData = vec4(1.0, 0.04, 0.0, 0.65); 
	#endif

	normalData = materialIDs == 819925 ? flatNormal : normalize(tbnMatrix * normalData);

	albedoData = albedo;

	colortex7Out.xy = lightmap + (bayer4(gl_FragCoord.xy) - 0.5) * rcp(255.0);
	colortex7Out.z = float(materialIDs + 0.1) * rcp(255.0);

	colortex3Out.xy = EncodeNormal(normalData);
	colortex3Out.z = PackUnorm2x8(specularData.rg);
	colortex3Out.w = PackUnorm2x8(specularData.ba);
}
