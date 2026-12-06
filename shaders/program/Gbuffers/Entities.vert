
uniform int entityId;
uniform vec2 taaOffset;

//#if MC_VERSION < 11500
//	layout(location = 12) in vec4 at_tangent;
//#else
//	layout(location = 13) in vec4 at_tangent;
//#endif

out vec4 tint;
out vec2 texcoord;
out vec4 viewPos;

out vec2 lightmap;

//flat out mat3 tbnMatrix;

out vec3 flatNormal;

flat out int materialIDs;

#include "/Settings.glsl"

// Only for gbuffers_entities_translucent in the overworld: the same sun / sky data deferred5.vsh computes.
#if defined ENTITY_TRANSLUCENT_LIGHTING
	flat out vec3 directIlluminance;
	flat out vec3 skyIlluminance;
	flat out vec3 blocklightColor;
	flat out vec4 skySHR;
	flat out vec4 skySHG;
	flat out vec4 skySHB;

	#include "/lib/Head/Common.inc"

	uniform sampler2D colortex5;

	uniform float eyeAltitude;
	uniform float nightVision;
	uniform float wetness;
	uniform float isLightningFlashing;

	uniform vec3 worldSunVector;
	uniform vec3 worldLightVector;

	uniform int moonPhase;

	uniform vec2 screenPixelSize;

	#include "/lib/Atmosphere/Atmosphere.glsl"
#endif

void main() {
	tint = gl_Color;
	texcoord = gl_MultiTexCoord0.xy;

	lightmap = clamp(gl_MultiTexCoord1.xy * (1.0 / 240.0), 0.0, 1.0);

	flatNormal = normalize(gl_NormalMatrix * gl_Normal);
    //tbnMatrix[2] = normalize(gl_NormalMatrix * gl_Normal);
	//#ifdef MC_NORMAL_MAP
	//	tbnMatrix[0] = normalize(gl_NormalMatrix * at_tangent.xyz);
	//	tbnMatrix[1] = cross(tbnMatrix[0], tbnMatrix[2]) * sign(at_tangent.w);
	//#endif

	viewPos = gl_ModelViewMatrix * gl_Vertex;
	gl_Position = gl_ProjectionMatrix * viewPos;

	#ifdef TAA_ENABLED
		gl_Position.xy += taaOffset * gl_Position.w;
	#endif

	materialIDs = max(entityId - 10000, 0);

	#if defined ENTITY_TRANSLUCENT_LIGHTING
		// same data as world0/deferred5.vsh
		directIlluminance = texelFetch(colortex5, ivec2(skyCaptureRes.x, 0), 0).rgb;
		skyIlluminance = texelFetch(colortex5, ivec2(skyCaptureRes.x, 1), 0).rgb;

		skySHR = vec4(0.0);
		skySHG = vec4(0.0);
		skySHB = vec4(0.0);

		for (uint i = 0u; i < 5u; ++i) {
			float latitude = float(i) * 0.62831853;
			float cosLatitude = cos(latitude), sinLatitude = sin(latitude);
			for (uint j = 0u; j < 5u; ++j) {
				float longitude = float(j) * 1.25663706;
				vec3 rayDir = vec3(cosLatitude * cos(longitude), sinLatitude, cosLatitude * sin(longitude));

				vec3 skyCol = texture(colortex5, ProjectSky(rayDir)).rgb;

				skySHR += ToSH(skyCol.r, rayDir);
				skySHG += ToSH(skyCol.g, rayDir);
				skySHB += ToSH(skyCol.b, rayDir);
			}
		}

		skySHR /= 25.0;
		skySHG /= 25.0;
		skySHB /= 25.0;

		blocklightColor = Blackbody(float(TORCHLIGHT_COLOR_TEMPERATURE));
	#endif
}