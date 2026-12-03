#ifndef LIB_LIGHT_GLOBAL_ILLUMINATION
#define LIB_LIGHT_GLOBAL_ILLUMINATION

// Ambient bounce light. A sparse lattice of probes around the player stores how much light arrives
// from the sun and nearby point lights (see SceneUtil::GlobalIlluminationGrid). Every shaded surface
// blends between the probes around it and adds the result to its ambient term, which lifts shadowed
// areas with the colour of whatever is lighting them. This is a single cheap approximation of one
// indirect bounce: it does not trace rays, so it cannot tell that a wall stands between a probe and a
// light.
//
// The probes live in a single-row texture, giProbeTex, with one texel per probe holding its rgb
// irradiance as three bytes scaled by GI_TEXEL_SCALE. A texture fetch is used instead of a uniform
// array because the legacy shader profile cannot index an array with a value computed at runtime,
// while every profile can sample a texture at a computed position. The lattice is indexed the same
// way the grid was built:
// index = x + y * giGridSize.x + z * giGridSize.x * giGridSize.y.
// giOrigin is the world-space position of probe (0, 0, 0).

// Must match GlobalIlluminationManager::sTextureScale.
#define GI_TEXEL_SCALE 64.0

uniform sampler2D giProbeTex;
uniform mat4 giViewToWorld;
uniform vec3 giOrigin;
uniform vec3 giGridSize;
uniform vec3 giCellSize;

// Reads one texel from the centre of its cell, so neighbouring probes never blend together. The
// texture is filtered with nearest-neighbour, so this always returns exactly one probe.
// The count is turned into a float before dividing: some drivers reject a float divided by an
// integer literal.
vec3 giProbe(float index)
{
    float probeCount = @giProbeCount;
    return texture2D(giProbeTex, vec2((index + 0.5) / probeCount, 0.5)).rgb * GI_TEXEL_SCALE;
}

vec3 sampleGlobalIllumination(vec3 viewPos)
{
    vec3 worldPos = (giViewToWorld * vec4(viewPos, 1.0)).xyz;
    vec3 gridPos = (worldPos - giOrigin) / giCellSize;
    vec3 lastCell = giGridSize - 1.0;

    // Clamp so that a surface outside the lattice takes the light of its nearest probe instead of
    // reading past the edge of the texture, and never blend beyond the last cell of an axis.
    vec3 cell = clamp(floor(gridPos), vec3(0.0), lastCell);
    vec3 weight = min(clamp(gridPos - cell, vec3(0.0), vec3(1.0)), lastCell - cell);

    float xStride = 1.0;
    float yStride = giGridSize.x;
    float zStride = giGridSize.x * giGridSize.y;
    float base = cell.x * xStride + cell.y * yStride + cell.z * zStride;

    vec3 c00 = giProbe(base) * (1.0 - weight.x) + giProbe(base + xStride) * weight.x;
    vec3 c10 = giProbe(base + yStride) * (1.0 - weight.x) + giProbe(base + xStride + yStride) * weight.x;
    vec3 c01 = giProbe(base + zStride) * (1.0 - weight.x) + giProbe(base + xStride + zStride) * weight.x;
    vec3 c11 = giProbe(base + yStride + zStride) * (1.0 - weight.x)
        + giProbe(base + xStride + yStride + zStride) * weight.x;
    vec3 c0 = c00 * (1.0 - weight.y) + c10 * weight.y;
    vec3 c1 = c01 * (1.0 - weight.y) + c11 * weight.y;
    return c0 * (1.0 - weight.z) + c1 * weight.z;
}

#endif
