
layout(location = 0) out vec4 albedoData;
layout(location = 1) out vec3 colortex7Out;
layout(location = 2) out vec4 colortex3Out;
layout(location = 3) out vec4 colortex4Out;

/* DRAWBUFFERS:6734 */

// Translucent entities (the player and other models in Minecraft 26+) are drawn after the deferred passes,
// so this program lights them itself and writes the result into the scene color (colortex4).

#if defined IS_OVERWORLD
	flat in vec3 directIlluminance;
	flat in vec3 skyIlluminance;
	flat in vec3 blocklightColor;

	flat in vec4 skySHR;
	flat in vec4 skySHG;
	flat in vec4 skySHB;

	uniform sampler2DShadow shadowtex1;
	uniform sampler2D shadowtex0;
	uniform sampler2D shadowcolor0;
	uniform sampler2D shadowcolor1;
#elif defined IS_NETHER
	const float shadowDistanceRenderMul = 0.0;
	uniform sampler2D shadowtex0;
#endif

#include "/lib/Head/Common.inc"
#include "/lib/Head/Uniforms.inc"

#if defined IS_OVERWORLD
	#include "/lib/Atmosphere/Atmosphere.glsl"
#endif

#if defined IS_END
	#ifdef DARK_END
		bool darkEnd = bossBattle == 2 || bossBattle == 3;
	#else
		const bool darkEnd = false;
	#endif
#endif

#include "/lib/Head/Mask.inc"
#include "/lib/Head/Material.inc"

#include "/lib/Head/Functions.inc"

#if defined IS_OVERWORLD
	#include "/lib/Lighting/SunLighting.glsl"
#elif defined IS_NETHER
	#include "/lib/Atmosphere/Fogs.glsl"
#endif

uniform sampler2D tex;
#ifdef MC_NORMAL_MAP
	uniform sampler2D normals;
#endif
#ifdef MC_SPECULAR_MAP
	uniform sampler2D specular;
#endif

uniform vec4 entityColor;

in vec4 tint;
in vec2 texcoord;
in vec4 viewPos;

in vec2 lightmap;

in vec3 flatNormal; // Dont't use flat in

flat in int materialIDs;

#include "/lib/Surface/ManualTBN.glsl"
#include "/lib/Lighting/EntityLighting.glsl"

void main() {
	vec4 texColor = texture(tex, texcoord);
	vec4 albedo = texColor * tint;

	// 0 = vanilla (texture alpha x vertex alpha), 1 = texture alpha only, 2 = cutout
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

	if (albedo.a < 0.1) { discard; return; }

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

	normalData = normalize(tbnMatrix * normalData);

	albedoData = albedo;

	colortex7Out.xy = lightmap + (bayer4(gl_FragCoord.xy) - 0.5) * rcp(255.0);
	colortex7Out.z = float(materialIDs + 0.1) * rcp(255.0);

	colortex3Out.xy = EncodeNormal(normalData);
	colortex3Out.z = PackUnorm2x8(specularData.rg);
	colortex3Out.w = PackUnorm2x8(specularData.ba);

	// forward lighting, blended over the scene color
	colortex4Out = vec4(EntityLighting(albedo.rgb, lightmap, viewPos.xyz, normalData, specularData, materialIDs), albedo.a);
}
