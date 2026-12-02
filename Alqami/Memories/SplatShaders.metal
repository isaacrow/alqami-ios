#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
using namespace metal;

// Gaussian splats for Memories.
//
// Every splat is four vertices that all sit at the splat's centre. uv0 is the corner (-1...1), uv1.x the splat's
// radius in metres and uv1.y when it arrives (0...0.6), and the vertex colour its colour and opacity.
// custom_parameter: x = arrival progress (0...1), yzw = where the splats fly out from (the phone), in model space.

[[visible]]
void splatGeometry(realitykit::geometry_parameters params)
{
    float2 corner = params.geometry().uv0();
    float2 info = params.geometry().uv1();
    float4 custom = params.uniforms().custom_parameter();
    float3 center = params.geometry().model_position();

    // Arrival: each splat streams out of the phone to its place, the nearest first.
    float t = saturate((custom.x - info.y) / 0.4);
    t = t * t * (3.0 - 2.0 * t);
    float3 place = mix(custom.yzw, center, t);
    // A little swirl on the way, like the scene pouring out.
    float swirl = (1.0 - t) * 0.35 * length(center - custom.yzw);
    place += float3(sin(info.y * 40.0), cos(info.y * 31.0), 0.0) * swirl * 0.15;
    float radius = info.x * mix(0.25, 1.0, t);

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
    float4 color = float4(params.geometry().color());
    // A Gaussian falloff drawn by dithering: no sorting needed, and the edges crumble softly like the reels.
    float keep = exp(-2.4 * r2) * color.a;
    float noise = splatHash(corner * 23.0 + params.geometry().uv1().yy * 517.0);
    if (keep < noise * 0.92 + 0.04) {
        discard_fragment();
        return;
    }
    params.surface().set_base_color(half3(color.rgb));
}
