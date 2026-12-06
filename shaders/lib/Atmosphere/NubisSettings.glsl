// NUBIS Clouds - user settings (shown in the "NUBIS Clouds" menu).
// Defaults tuned for the Descendant cumulus clouds (see NubisClouds.glsl).

//----// GENERAL //-------------------------------------------------------------------------------//

// Multiplier for the number of ray-march steps (1.0 = 14 to 28 steps).
// Higher = smoother but heavier.
#define NUBIS_QUALITY 1.0 // [0.4 0.6 0.8 1.0 1.2 1.4 1.6 1.8 2.0 2.5 3.0 4.0 5.0 7.0 10.0]

// Overall cloud brightness. Default 3.0 (1.0 looked too dark in game).
#define NUBIS_BRIGHTNESS 3.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0 2.5 3.0 4.0 5.0]

#define NUBIS_SPEED 1.0 // [0.0 0.01 0.02 0.03 0.05 0.1 0.25 0.5 0.75 1.0 1.5 2.0 3.0 5.0 10.0]

//----// CLEAR WEATHER //-------------------------------------------------------------------------//

#define NUBIS_CLEAR_ALTITUDE 500.0 // [100.0 200.0 300.0 350.0 400.0 450.0 500.0 550.0 600.0 650.0 700.0 750.0 800.0 900.0 1000.0 1200.0 1500.0 2000.0 3000.0 4000.0 5000.0]

#define NUBIS_CLEAR_THICKNESS 500.0 // [100.0 200.0 300.0 400.0 500.0 600.0 800.0 1000.0 1200.0 1500.0 2000.0 2500.0 3000.0 4000.0 5000.0]

#define NUBIS_CLEAR_COVERY 0.28 // [0.1 0.12 0.14 0.16 0.18 0.2 0.22 0.24 0.26 0.28 0.3 0.32 0.34 0.36 0.38 0.4 0.45 0.5 0.55 0.6 0.65 0.7 0.75 0.8 0.85 0.9 0.95 1.0 1.1 1.2 1.3 1.4 1.5]

#define NUBIS_CLEAR_DENSITY 1.0 // [0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.4 1.6 1.8 2.0 2.5 3.0 4.0 5.0]

#define NUBIS_CLEAR_SUNLIGHTING 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.4 1.6 1.8 2.0 2.5 3.0 4.0 5.0 6.0 7.0 8.0 10.0]

#define NUBIS_CLEAR_SKYLIGHTING 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.4 1.6 1.8 2.0 2.5 3.0 4.0 5.0 6.0 7.0 8.0 10.0]

#define NUBIS_CLEAR_SCALE 1.0 // [0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.5 2.0 3.0 5.0]

//----// RAINY WEATHER //-------------------------------------------------------------------------//

#define NUBIS_RAIN_ALTITUDE 500.0 // [100.0 200.0 300.0 350.0 400.0 450.0 500.0 550.0 600.0 650.0 700.0 750.0 800.0 900.0 1000.0 1200.0 1500.0 2000.0 3000.0 4000.0 5000.0]

#define NUBIS_RAIN_THICKNESS 800.0 // [100.0 200.0 300.0 400.0 500.0 600.0 800.0 1000.0 1200.0 1500.0 2000.0 2500.0 3000.0 4000.0 5000.0]

#define NUBIS_RAIN_COVERY 0.96 // [0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 0.96 1.0 1.1 1.2 1.3 1.4 1.5]

#define NUBIS_RAIN_DENSITY 1.0 // [0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.4 1.6 1.8 2.0 2.5 3.0 4.0 5.0]

#define NUBIS_RAIN_SUNLIGHTING 0.4 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.4 1.6 1.8 2.0 2.5 3.0 4.0 5.0]

#define NUBIS_RAIN_SKYLIGHTING 0.8 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.4 1.6 1.8 2.0 2.5 3.0 4.0 5.0]

#define NUBIS_RAIN_SCALE 1.0 // [0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.5 2.0 3.0 5.0]

//----// SHAPE & LOOK //--------------------------------------------------------------------------//

#define NUBIS_BASE_NOISE_SCALE 0.0007 // [0.0001 0.0002 0.0003 0.0004 0.0005 0.0006 0.0007 0.0008 0.0009 0.001 0.0011 0.0012 0.0014 0.0016 0.0018 0.002 0.0025 0.003]

#define NUBIS_DETAILED_NOISE_SCALE 0.007 // [0.001 0.002 0.003 0.004 0.005 0.006 0.007 0.008 0.009 0.01 0.011 0.012 0.013 0.014 0.015 0.016 0.018 0.02 0.025 0.03]

#define NUBIS_DETAILED_NOISE_STRENGTH 1.0 // [0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0 2.5 3.0 3.5 4.0]

#define NUBIS_COVERAGE_NOISE_OFFSET 0.68 // [0.0 0.02 0.04 0.06 0.08 0.1 0.12 0.14 0.16 0.18 0.2 0.22 0.24 0.26 0.28 0.3 0.35 0.4 0.45 0.5 0.55 0.6 0.65 0.68 0.7 0.75 0.8 0.85 0.9 0.95]

#define NUBIS_BOTTOM_BRIGHTNESS 0.15 // [0.01 0.02 0.03 0.05 0.07 0.1 0.15 0.2 0.3 0.5 0.7 1.0]

#define NUBIS_OUTSCATTER_FACTOR 1.3 // [0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0]

// Number of samples towards the sun for each cloud sample. Lower = faster, flatter lighting.
#define NUBIS_LIGHTING_STEPS 5 // [2 3 4 5]

//----// BLOCKY CLOUDS //-------------------------------------------------------------------------//
// Soft, rounded Minecraft-style cloud blocks. Replaces the NUBIS cumulus while enabled
// ("Volumetric Clouds" must stay on).
//#define BLOCKY_CLOUDS

#define BLOCKY_CLOUD_ALTITUDE 192.0 // [100.0 128.0 150.0 180.0 192.0 220.0 250.0 300.0 400.0 500.0]
#define BLOCKY_CLOUD_THICKNESS 8.0 // [4.0 6.0 8.0 10.0 12.0 16.0 20.0 24.0]
#define BLOCKY_CLOUD_SIZE 16.0 // [8.0 12.0 16.0 20.0 24.0 32.0 48.0 64.0]
#define BLOCKY_CLOUD_COVERAGE 0.45 // [0.2 0.25 0.3 0.35 0.4 0.45 0.5 0.55 0.6 0.7]
#define BLOCKY_CLOUD_OPACITY 0.9 // [0.5 0.6 0.7 0.8 0.9 1.0]
#define BLOCKY_CLOUD_ROUNDNESS 0.6 // [0.0 0.2 0.4 0.6 0.8 1.0]
#define BLOCKY_CLOUD_SPEED 1.0 // [0.0 0.25 0.5 1.0 2.0 3.0]

//----// CONFIG PRESETS //------------------------------------------------------------------------//
#if VIBE >= 3
	#if VIBE == 3 // Ray Tracing: natural fair-weather cumulus
		# undef NUBIS_CLEAR_COVERY
		# define NUBIS_CLEAR_COVERY 0.34
		# undef NUBIS_CLEAR_THICKNESS
		# define NUBIS_CLEAR_THICKNESS 700.0
	#elif VIBE == 4 // Warm Soft: big soft puffy clouds with bright tops
		# undef NUBIS_CLEAR_COVERY
		# define NUBIS_CLEAR_COVERY 0.44
		# undef NUBIS_CLEAR_THICKNESS
		# define NUBIS_CLEAR_THICKNESS 900.0
		# undef NUBIS_CLEAR_ALTITUDE
		# define NUBIS_CLEAR_ALTITUDE 600.0
		# undef NUBIS_CLEAR_DENSITY
		# define NUBIS_CLEAR_DENSITY 0.8
		# undef NUBIS_BASE_NOISE_SCALE
		# define NUBIS_BASE_NOISE_SCALE 0.00055
		# undef NUBIS_DETAILED_NOISE_STRENGTH
		# define NUBIS_DETAILED_NOISE_STRENGTH 0.75
		# undef NUBIS_BOTTOM_BRIGHTNESS
		# define NUBIS_BOTTOM_BRIGHTNESS 0.3
	#elif VIBE == 5 // Blossom: light airy clouds
		# undef NUBIS_CLEAR_COVERY
		# define NUBIS_CLEAR_COVERY 0.3
		# undef NUBIS_BRIGHTNESS
		# define NUBIS_BRIGHTNESS 3.6
	#elif VIBE == 6 // Horror: dark heavy overcast
		# undef NUBIS_CLEAR_COVERY
		# define NUBIS_CLEAR_COVERY 0.95
		# undef NUBIS_RAIN_COVERY
		# define NUBIS_RAIN_COVERY 1.3
		# undef NUBIS_CLEAR_THICKNESS
		# define NUBIS_CLEAR_THICKNESS 1100.0
		# undef NUBIS_CLEAR_ALTITUDE
		# define NUBIS_CLEAR_ALTITUDE 400.0
		# undef NUBIS_CLEAR_DENSITY
		# define NUBIS_CLEAR_DENSITY 1.6
		# undef NUBIS_BRIGHTNESS
		# define NUBIS_BRIGHTNESS 1.1
	#endif
#endif
