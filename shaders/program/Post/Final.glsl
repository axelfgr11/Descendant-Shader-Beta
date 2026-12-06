
out vec3 finalData;

#include "/lib/Head/Common.inc"
#include "/lib/Head/Uniforms.inc"

#include "/lib/Head/Noise.inc"

in vec2 finalUV;

// internal render size / output size (1.0 = same size). Set at the start of main().
vec2 gSrcScale = vec2(1.0);

#define INFO 0		// [0 1]
#define EDITED_BY 0	// [0 1]
#define Version 0	// [0 1]

//----// WATERMARK //-----------------------------------------------------------------------------//
#define WATERMARK_MODE 1			// [0 1 2]
#define WATERMARK_DURATION 5		// [3 5 8 10 15 20 30 60]
#define WATERMARK_SIZE 2			// [1 2 3 4 5 6]
#define WATERMARK_OPACITY 1.0		// [0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0]
//#define WATERMARK_FLIP_Y

//----// CAMERA FX //-----------------------------------------------------------------------------//
#define CAMERA_FX 0					// [0 1 2 3 4]
#define CAMERA_FX_STRENGTH 1.0		// [0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define CAMERA_WATERDROPS 1			// [0 1]
#define CAMERA_WATERDROPS_STRENGTH 1.0	// [0.25 0.5 0.75 1.0 1.25 1.5 2.0]

//----// RESOLUTION //----------------------------------------------------------------------------//
// Maps the output to the rendered picture by its position inside the viewport instead of by pixel counts.
// Needed when a mod changes the render resolution / upscales (the picture would otherwise be drawn 1:1 in a corner).
#define RESOLUTION_FIX

//#define DEBUG_DRAWBUFFERS

//----------------------------------------------------------------------------//

#define minOf(a, b, c, d, e, f, g, h, i) min(a, min(b, min(c, min(d, min(e, min(f, min(g, min(h, i))))))))
#define maxOf(a, b, c, d, e, f, g, h, i) max(a, max(b, max(c, max(d, max(e, max(f, max(g, max(h, i))))))))

#define SampleColor(texel) texelFetch(colortex3, texel, 0).rgb

// Contrast Adaptive Sharpening (CAS)
// Reference: Lou Kramer, FidelityFX CAS, AMD Developer Day 2019,
// https://gpuopen.com/wp-content/uploads/2019/07/FidelityFX-CAS.pptx
vec3 CASFilter(in ivec2 texel) {
	#ifndef CAS_ENABLED
		return SampleColor(texel);
	#endif

	vec3 a = SampleColor(texel + ivec2(-1, -1));
	vec3 b = SampleColor(texel + ivec2( 0, -1));
	vec3 c = SampleColor(texel + ivec2( 1, -1));
	vec3 d = SampleColor(texel + ivec2(-1,  0));
	vec3 e = SampleColor(texel);
	vec3 f = SampleColor(texel + ivec2( 1,  0));
	vec3 g = SampleColor(texel + ivec2(-1,  1));
	vec3 h = SampleColor(texel + ivec2( 0,  1));
	vec3 i = SampleColor(texel + ivec2( 1,  1));

	vec3 minColor = minOf(a, b, c, d, e, f, g, h, i);
	vec3 maxColor = maxOf(a, b, c, d, e, f, g, h, i);

    vec3 sharpeningAmount = sqrt(min(1.0 - maxColor, minColor) / maxColor);
    vec3 w = sharpeningAmount * mix(-0.125, -0.2, CAS_STRENGTH);

	//float minG = minOf(a.g, b.g, c.g, d.g, e.g, f.g, g.g, h.g, i.g);
	//float maxG = maxOf(a.g, b.g, c.g, d.g, e.g, f.g, g.g, h.g, i.g);

    //float sharpeningAmount = sqrt(min(1.0 - maxG, minG) / maxG);
    //float w = sharpeningAmount * mix(-0.125, -0.2, CAS_STRENGTH);

	return ((b + d + f + h) * w + e) / (4.0 * w + 1.0);
}

//----------------------------------------------------------------------------//

//approximation from SMAA presentation from siggraph 2016
vec3 textureCatmullRomFast(in sampler2D tex, in vec2 position, in const float sharpness) {
	//vec2 screenSize = textureSize(sampler, 0);
	//vec2 screenPixelSize = 1.0 / screenSize;

	//vec2 position = screenSize * coord;
	vec2 centerPosition = floor(position - 0.5) + 0.5;
	vec2 f = position - centerPosition;
	vec2 f2 = f * f;
	vec2 f3 = f * f2;

	vec2 w0 = -sharpness        * f3 + 2.0 * sharpness         * f2 - sharpness * f;
	vec2 w1 = (2.0 - sharpness) * f3 - (3.0 - sharpness)       * f2 + 1.0;
	vec2 w2 = (sharpness - 2.0) * f3 + (3.0 - 2.0 * sharpness) * f2 + sharpness * f;
	vec2 w3 = sharpness         * f3 - sharpness               * f2;

	vec2 w12 = w1 + w2;

	vec2 tc0 = screenPixelSize * (centerPosition - 1.0);
	vec2 tc3 = screenPixelSize * (centerPosition + 2.0);
	vec2 tc12 = screenPixelSize * (centerPosition + w2 / w12);

	float l0 = w12.x * w0.y;
	float l1 = w0.x  * w12.y;
	float l2 = w12.x * w12.y;
	float l3 = w3.x  * w12.y;
	float l4 = w12.x * w3.y;

	vec3 color =  texture(tex, vec2(tc12.x, tc0.y )).rgb * l0
				+ texture(tex, vec2(tc0.x,  tc12.y)).rgb * l1
				+ texture(tex, vec2(tc12.x, tc12.y)).rgb * l2
				+ texture(tex, vec2(tc3.x,  tc12.y)).rgb * l3
				+ texture(tex, vec2(tc12.x, tc3.y )).rgb * l4;

	return color / (l0 + l1 + l2 + l3 + l4);
}


//----// WATERMARK //-----------------------------------------------------------------------------//
#if WATERMARK_MODE > 0
uniform sampler2D colortex8; // Minecraft's own font texture (minecraft:textures/font/ascii.png), bound in shaders.properties

const int WM_NAME[15] = int[15](68, 101, 115, 99, 101, 110, 100, 97, 110, 116, 32, 66, 101, 116, 97); // "Descendant Beta"
const int WM_VERSION[5] = int[5](49, 46, 51, 46, 48); // "1.3.0"
const int WM_NAME_WIDTH = 86; // advance of the name in font pixels
const int WM_VERSION_WIDTH = 22; // advance of the version in font pixels
const int WM_BOX_WIDTH = 86;
const int WM_BOX_HEIGHT = 20; // two lines of 8 font pixels with a gap of 4

// advance width in font pixels (default Minecraft font)
int WmAdvance(in int c) {
	if (c == 32) return 4;  // space
	if (c == 46) return 2;  // .
	if (c == 116) return 5; // t
	return 6;
}

// coverage of a character at a font pixel (gx to the right, gy up from the bottom of the line)
float WmGlyph(in int c, in int gx, in int gy) {
	#ifdef WATERMARK_FLIP_Y
		int row = gy;
	#else
		int row = 7 - gy;
	#endif
	// 16 x 16 cells, character code = row * 16 + column
	vec2 uv = (vec2(float((c & 15) * 8 + gx), float((c >> 4) * 8 + row)) + 0.5) / 128.0;
	return textureLod(colortex8, uv, 0.0).a;
}

float WmLine(in ivec2 q, in bool isName) {
	if (q.y < 0 || q.y > 7 || q.x < 0) return 0.0;

	int acc = 0;
	if (isName) {
		if (q.x >= WM_NAME_WIDTH) return 0.0;
		for (int i = 0; i < 15; i++) {
			int c = WM_NAME[i];
			int adv = WmAdvance(c);
			if (q.x < acc + adv) return WmGlyph(c, q.x - acc, q.y);
			acc += adv;
		}
	} else {
		if (q.x >= WM_VERSION_WIDTH) return 0.0;
		for (int i = 0; i < 5; i++) {
			int c = WM_VERSION[i];
			int adv = WmAdvance(c);
			if (q.x < acc + adv) return WmGlyph(c, q.x - acc, q.y);
			acc += adv;
		}
	}
	return 0.0;
}

// Coverage of the whole text at a font pixel (x to the right, y up from the bottom): the name on top, the version centered below it.
float WmText(in ivec2 q) {
	if (q.x < 0 || q.x >= WM_BOX_WIDTH || q.y < 0 || q.y >= WM_BOX_HEIGHT) return 0.0;
	if (q.y >= 12) return WmLine(ivec2(q.x, q.y - 12), true);
	if (q.y < 8) return WmLine(ivec2(q.x - (WM_BOX_WIDTH - WM_VERSION_WIDTH) / 2, q.y), false);
	return 0.0;
}

void DrawWatermark(inout vec3 color) {
	float fade = 1.0;
	#if WATERMARK_MODE == 1
		// Visible for WATERMARK_DURATION seconds after the shader loads, then fades out over 3 seconds.
		fade = 1.0 - saturate((frameTimeCounter - float(WATERMARK_DURATION)) / 3.0);
		if (fade <= 0.0) return;
	#endif

	vec2 res = vec2(viewWidth, viewHeight) / gSrcScale; // output resolution

	// one font pixel is a whole number of screen pixels, scaled with the resolution (like the GUI scale)
	float pixelSize = max(1.0, floor(res.y / 360.0 * float(WATERMARK_SIZE) + 0.5));
	vec2 origin = floor(vec2((res.x - float(WM_BOX_WIDTH) * pixelSize) * 0.5, (res.y - float(WM_BOX_HEIGHT) * pixelSize) * 0.5));

	ivec2 q = ivec2(floor((gl_FragCoord.xy - origin) / pixelSize));
	if (q.x < -1 || q.x > WM_BOX_WIDTH || q.y < -1 || q.y > WM_BOX_HEIGHT) return;

	float text = WmText(q);
	float shadow = WmText(q + ivec2(-1, 1)); // the shadow is drawn one pixel to the right and down

	color = mix(color, vec3(0.0), shadow * 0.75 * WATERMARK_OPACITY * fade);
	color = mix(color, vec3(1.0), text * WATERMARK_OPACITY * fade);
}
#endif



//----// CAMERA FX //-----------------------------------------------------------------------------//
#if CAMERA_FX > 0 || CAMERA_WATERDROPS > 0

float FxHash(in vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 FxFetch(in ivec2 texel) {
	return SampleColor(clamp(texel, ivec2(0), ivec2(viewWidth, viewHeight) - 1));
}

// Bilinear scene sample. pixelPos is in output pixels.
vec3 FxScene(in vec2 pixelPos) {
	vec2 p = pixelPos * gSrcScale - 0.5;
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	vec3 a = FxFetch(i);
	vec3 b = FxFetch(i + ivec2(1, 0));
	vec3 c = FxFetch(i + ivec2(0, 1));
	vec3 d = FxFetch(i + ivec2(1, 1));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

#endif

#if CAMERA_FX > 0

#if CAMERA_FX == 2
// 5x7 glyphs: 0-9 digits, 10 = ':', 11 = 'R', 12 = 'E', 13 = 'C'
const int FX_GLYPHS[98] = int[98](
	14, 17, 19, 21, 25, 17, 14,
	4, 12, 4, 4, 4, 4, 14,
	14, 17, 1, 2, 4, 8, 31,
	30, 1, 1, 14, 1, 1, 30,
	2, 6, 10, 18, 31, 2, 2,
	31, 16, 30, 1, 1, 17, 14,
	6, 8, 16, 30, 17, 17, 14,
	31, 1, 2, 4, 8, 8, 8,
	14, 17, 17, 14, 17, 17, 14,
	14, 17, 17, 15, 1, 2, 12,
	0, 4, 4, 0, 4, 4, 0,
	30, 17, 17, 30, 20, 18, 17,
	31, 16, 16, 30, 16, 16, 31,
	14, 17, 16, 16, 16, 17, 14
);

float FxChar(in vec2 fragCoord, in vec2 origin, in float gp, in int g) {
	vec2 q = floor((fragCoord - origin) / gp);
	int x = int(q.x);
	int y = 6 - int(q.y);
	if (q.x < 0.0 || q.x > 4.0 || q.y < 0.0 || q.y > 6.0) return 0.0;
	int row = FX_GLYPHS[g * 7 + y];
	return float((row >> (4 - x)) & 1);
}
#endif

vec3 CameraFX(in vec2 fragCoord, in vec2 res) {
	vec2 uv = fragCoord / res;
	float s = CAMERA_FX_STRENGTH;
	float t = mod(frameTimeCounter, 1000.0);
	vec3 color;

	#if CAMERA_FX == 1 // ---- VHS ----
		float row = floor(uv.y * 240.0);
		float jitter = (FxHash(vec2(row, floor(t * 24.0))) - 0.5) * 0.004 * s;
		float roll = fract(uv.y * 0.9 + t * 0.1);
		float band = smoothstep(0.96, 1.0, roll);
		float shiftX = jitter + band * (FxHash(vec2(row, floor(t * 12.0))) - 0.5) * 0.03 * s;
		vec2 px = vec2(res.x * (uv.x + shiftX), fragCoord.y);

		float ca = 2.5 * s;
		color.r = FxScene(px + vec2(ca, 0.0)).r;
		color.g = FxScene(px).g;
		color.b = FxScene(px - vec2(ca, 0.0)).b;
		color = mix(color, FxScene(px + vec2(-3.0 * s, 0.0)), 0.25);

		float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
		color = mix(vec3(luma), color, 0.8);
		color *= vec3(1.02, 0.98, 1.03);
		color *= 0.95 + 0.05 * sin(uv.y * 480.0 * 3.14159265);
		color += (FxHash(fragCoord + t * 60.0) - 0.5) * 0.06 * s;

		float bar = smoothstep(0.035, 0.0, uv.y);
		color = mix(color, vec3(FxHash(vec2(fragCoord.x * 0.3, row + t * 30.0))), bar * 0.55);
		color *= 1.0 - 0.5 * dot(uv - 0.5, uv - 0.5);

	#elif CAMERA_FX == 2 // ---- BODYCAM ----
		vec2 c = uv * 2.0 - 1.0;
		float r2 = dot(c, c);
		float k = 0.18 * s;
		c *= (1.0 + k * r2) / (1.0 + k * 0.5);
		vec2 wp = (c * 0.5 + 0.5) * res;

		float ca = 1.5 * s * r2;
		color.r = FxScene(wp + vec2(ca, 0.0)).r;
		color.g = FxScene(wp).g;
		color.b = FxScene(wp - vec2(ca, 0.0)).b;

		float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
		color = mix(vec3(luma), color, 0.8);
		color = max((color - 0.5) * 1.1 + 0.5, 0.0);
		color *= 1.0 - 0.6 * s * smoothstep(0.5, 1.4, length(uv * 2.0 - 1.0));
		color += (FxHash(fragCoord + t * 60.0) - 0.5) * 0.035 * s;

		// REC indicator and timecode
		float gp = max(1.0, floor(res.y / 150.0));
		vec2 origin = vec2(res.x * 0.03, res.y * 0.97 - 7.0 * gp);
		float text = FxChar(fragCoord, origin + vec2(8.0 * gp, 0.0), gp, 11);
		text += FxChar(fragCoord, origin + vec2(14.0 * gp, 0.0), gp, 12);
		text += FxChar(fragCoord, origin + vec2(20.0 * gp, 0.0), gp, 13);

		int sec = int(mod(frameTimeCounter, 3600.0));
		int mn = sec / 60;
		int sc = sec - mn * 60;
		vec2 tOrigin = vec2(res.x * 0.97 - 29.0 * gp, origin.y);
		text += FxChar(fragCoord, tOrigin, gp, mn / 10);
		text += FxChar(fragCoord, tOrigin + vec2(6.0 * gp, 0.0), gp, mn - (mn / 10) * 10);
		text += FxChar(fragCoord, tOrigin + vec2(12.0 * gp, 0.0), gp, 10);
		text += FxChar(fragCoord, tOrigin + vec2(18.0 * gp, 0.0), gp, sc / 10);
		text += FxChar(fragCoord, tOrigin + vec2(24.0 * gp, 0.0), gp, sc - (sc / 10) * 10);
		color = mix(color, vec3(1.0), saturate(text));

		float blink = step(fract(t), 0.6);
		float dot2 = step(length(fragCoord - (origin + vec2(3.0 * gp, 3.5 * gp))), 3.0 * gp);
		color = mix(color, vec3(1.0, 0.05, 0.05), dot2 * blink);

	#elif CAMERA_FX == 3 // ---- CRT ----
		vec2 c = uv * 2.0 - 1.0;
		c *= 1.0 + 0.10 * s * dot(c.yx, c.yx);
		vec2 wuv = c * 0.5 + 0.5;
		if (any(lessThan(wuv, vec2(0.0))) || any(greaterThan(wuv, vec2(1.0)))) return vec3(0.0);
		vec2 wp = wuv * res;

		float ca = 1.2 * s;
		color.r = FxScene(wp + vec2(ca, 0.0)).r;
		color.g = FxScene(wp).g;
		color.b = FxScene(wp - vec2(ca, 0.0)).b;

		color *= 1.0 - 0.15 * s * (0.5 + 0.5 * sin(wuv.y * 300.0 * 6.2831853));
		vec3 mask = vec3(0.85);
		mask[int(floor(mod(fragCoord.x, 3.0)))] = 1.0;
		color *= mask * 1.2;
		color *= 0.98 + 0.02 * sin(t * 60.0);
		color *= 1.0 - 0.5 * dot(wuv - 0.5, wuv - 0.5);
		float edge = min(min(wuv.x, 1.0 - wuv.x), min(wuv.y, 1.0 - wuv.y));
		color *= smoothstep(0.0, 0.01, edge);

	#elif CAMERA_FX == 4 // ---- RETRO PIXEL ----
		float block = max(2.0, floor(res.y / 200.0 * s));
		vec2 center = (floor(fragCoord / block) + 0.5) * block;
		color = FxScene(center);
		float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
		color = mix(vec3(luma), color, 1.15);
		color = floor(color * 24.0 + bayer4(floor(fragCoord / block))) / 24.0;
	#endif

	return max(color, 0.0);
}
#endif

//----// WATER DROPS ON THE LENS //---------------------------------------------------------------//
// Original implementation: layers of droplets that grow, slide down and fade, refracting the picture.
// They appear when it rains (and you are outside) and after you come back to the surface after swimming.
#if CAMERA_WATERDROPS > 0

uniform float dropsSwim; // 1 while swimming, fades away after surfacing (custom uniform in shaders.properties)

float DropHash(in vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

// One layer of droplets. Returns xy = lens normal (pointing away from the center of the drop), z = coverage.
vec3 DropLayer(in vec2 uv, in float aspect, in float cells, in float amount, in float seed, in float time, in float slideSpeed) {
	vec2 g = vec2(uv.x * aspect, uv.y) * cells;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;

	float h0 = DropHash(id + seed);
	if (h0 > amount) return vec3(0.0);

	float h1 = DropHash(id * 1.31 + seed + 7.0);
	float h2 = DropHash(id * 0.73 + seed + 13.0);

	// every drop grows, slides down (accelerating) and fades out, then the cell starts again
	float life = fract(time * (0.03 + 0.05 * h1) * slideSpeed + h2);
	float grow = smoothstep(0.0, 0.12, life);
	float fade = 1.0 - smoothstep(0.88, 1.0, life);
	float radius = (0.10 + 0.13 * h2) * grow * fade;

	vec2 center = vec2((h1 - 0.5) * 0.45, 0.32 - 0.64 * life * life);
	vec2 d = f - center;

	float inside = smoothstep(radius, radius * 0.6, length(d * vec2(1.0, 0.85)));

	// thin trail above the drop
	float trail = smoothstep(radius * 0.35, 0.0, abs(d.x)) * step(0.0, d.y) * smoothstep(0.55, 0.0, d.y) * grow * fade * 0.25;

	vec2 normal = d / max(radius, 1e-3) * inside;
	return vec3(normal, saturate(inside + trail));
}

vec3 ApplyWaterDrops(in vec3 color) {
	float skyExposure = smoothstep(0.2, 0.8, eyeSkylightFix);
	float amount = max(wetnessCustom * skyExposure, dropsSwim);
	if (isEyeInWater == 1) amount = 0.0;
	amount = saturate(amount) * CAMERA_WATERDROPS_STRENGTH;
	if (amount < 0.02) return color;

	vec2 res = vec2(viewWidth, viewHeight) / gSrcScale;
	vec2 uv = gl_FragCoord.xy / res;
	float aspect = res.x / res.y;
	float time = frameTimeCounter * (1.0 + dropsSwim * 1.5); // drops run off faster right after swimming

	vec3 drop = DropLayer(uv, aspect, 4.0, amount * 0.55, 1.0, time, 1.0);
	vec3 drop1 = DropLayer(uv, aspect, 7.0, amount * 0.5, 17.0, time, 1.3);
	vec3 drop2 = DropLayer(uv, aspect, 12.0, amount * 0.45, 41.0, time, 1.7);
	if (drop1.z > drop.z) drop = drop1;
	if (drop2.z > drop.z) drop = drop2;
	if (drop.z < 0.001) return color;

	// a water drop refracts like a small lens: the picture is sampled shifted by the lens normal
	vec3 refracted = FxScene(gl_FragCoord.xy - drop.xy * res.y * 0.04);
	float rim = smoothstep(0.5, 1.0, length(drop.xy));

	vec3 result = mix(color * 0.97, refracted, saturate(drop.z * 1.2));
	result += rim * 0.04 * drop.z;
	return result;
}
#endif

//----// CONFIG TINT //---------------------------------------------------------------------------//
// Extra color work of the configs (menu: Config) on top of the grading in the post pass.
#if VIBE >= 3
vec3 ConfigTint(in vec3 color) {
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
	#if VIBE == 3 // Ray Tracing: cool shadows, warm highlights, like a filmic RTX look
		color *= mix(vec3(0.97, 1.0, 1.04), vec3(1.04, 1.0, 0.96), saturate(luma * 1.2));
	#elif VIBE == 4 // Warm Soft: warm highlights, soft teal shadows
		color *= mix(vec3(0.96, 1.0, 1.03), vec3(1.05, 1.0, 0.95), saturate(luma * 1.2));
	#elif VIBE == 5 // Blossom: pink
		color *= vec3(1.08, 0.93, 1.03);
		color += vec3(0.014, 0.0, 0.011) * oneMinus(saturate(luma * 1.5));
	#elif VIBE == 6 // Horror: cold sickly green, crushed blacks
		color *= vec3(0.86, 1.0, 0.92);
		color = mix(vec3(luma * 0.8), color, 0.85);
		color = max(color - 0.012, 0.0);
	#endif
	return color;
}
#endif

//----// MAIN //----------------------------------------------------------------------------------//
void main() {
    // internal render size / output size, from the position inside the output viewport
    #ifdef RESOLUTION_FIX
        gSrcScale = max(vec2(viewWidth, viewHeight) * vec2(abs(dFdx(finalUV.x)), abs(dFdy(finalUV.y))), vec2(1e-4));
    #else
        gSrcScale = vec2(MC_RENDER_QUALITY);
    #endif

    ivec2 texel = ivec2(gl_FragCoord.xy);

	#ifdef DEBUG_DRAWBUFFERS
		finalData = texelFetch(colortex4, texel, 0).rgb;
		return;
	#endif

	#if CAMERA_FX > 0
		finalData = CameraFX(gl_FragCoord.xy, vec2(viewWidth, viewHeight) / gSrcScale);
	#else
		if (abs(gSrcScale.x - 1.0) < 1e-2 && abs(gSrcScale.y - 1.0) < 1e-2) {
			finalData = CASFilter(texel);
		}else{
			finalData = textureCatmullRomFast(colortex3, vec2(texel) * gSrcScale, 0.6);
		}
	#endif

	#if CAMERA_WATERDROPS > 0
		finalData = ApplyWaterDrops(finalData);
	#endif

	#if VIBE >= 3
		finalData = ConfigTint(finalData);
	#endif

	#if WATERMARK_MODE > 0
		DrawWatermark(finalData);
	#endif

	finalData += (bayer16(gl_FragCoord.xy) - 0.5) * rcp(255.0);
}