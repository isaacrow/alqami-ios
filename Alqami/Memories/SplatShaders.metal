#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
using namespace metal;

// Gaussian splats for Memories.
//
// Every splat is four vertices that all sit at the splat's centre.
//   uv0   the corner, -1...1 (interpolated across the splat: the disc's shape)
//   uv1.x the splat's number: its colour is texel number uv1.x of the custom texture (1024 texels a row,
//         alpha = opacity)
//   uv1.y radius in tenths of a millimetre (the whole part) plus when it arrives (the fraction, 0...0.6)
// custom_parameter: x = arrival progress (0...1), yzw = where the splats fly out from (the phone), in model space.

[[visible]]
void splatGeometry(realitykit::geometry_parameters params)
{
    float2 corner = params.geometry().uv0();
    float packed = params.geometry().uv1().y;
    float delay = fract(packed);
    float radius = floor(packed) * 0.0001;
    float4 custom = params.uniforms().custom_parameter();
    float3 center = params.geometry().model_position();

    // Arrival: each splat streams out of the phone to its place, the nearest first.
    float t = saturate((custom.x - delay) / 0.4);
    t = t * t * (3.0 - 2.0 * t);
    float3 place = mix(custom.yzw, center, t);
    // A little swirl on the way, like the scene pouring out.
    float swirl = (1.0 - t) * 0.35 * length(center - custom.yzw);
    place += float3(sin(delay * 40.0), cos(delay * 31.0), 0.0) * swirl * 0.15;
    radius *= mix(0.25, 1.0, t);

    // Face the camera: the view's right and up, brought back into the model's space.
    float4x4 modelToView = params.uniforms().model_to_view();
    float3x3 m = float3x3(modelToView[0].xyz, modelToView[1].xyz, modelToView[2].xyz);
    float scale = max(length(m[0]), 1e-6);
    float3 offset = transpose(m) * float3(corner.x, corner.y, 0.0) * (radius / scale);

    params.geometry().set_model_position_offset(place - center + offset);
}

static float splatHash(float2 p)
{
    return fract(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453);
}

[[visible]]
void splatSurface(realitykit::surface_parameters params)
{
    float2 corner = params.geometry().uv0();
    float r2 = dot(corner, corner);
    if (r2 > 1.0) {
        discard_fragment();
        return;
    }
    // Its colour, by number.
    auto atlas = params.textures().custom();
    float width = float(atlas.get_width());
    float height = float(atlas.get_height());
    float index = floor(params.geometry().uv1().x + 0.5);
    float x = fmod(index, width);
    float y = floor(index / width);
    constexpr sampler nearest(filter::nearest, address::clamp_to_edge);
    half4 color = atlas.sample(nearest, float2((x + 0.5) / width, (y + 0.5) / height));

    // Solid in the middle; only a thin rim is dithered, so the scene reads as a solid surface, not a flicker.
    float rim = smoothstep(0.6, 1.0, r2);
    float keep = (1.0 - rim) * float(color.a);
    float noise = splatHash(corner * 23.0 + float2(index * 0.0137, index * 0.0071));
    if (keep < noise) {
        discard_fragment();
        return;
    }
    // Unlit: written as both base and emissive colour, whichever the unlit model shows.
    params.surface().set_base_color(color.rgb);
    params.surface().set_emissive_color(color.rgb);
}
