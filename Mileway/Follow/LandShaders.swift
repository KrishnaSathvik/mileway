/// The land and the road in the driving view. Built when the view opens.
enum LandShaders {
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct Frame {
        float4x4 view, projection;
        float4 eye;          // place of the camera
        float4 sky, ink, paper, road, edge, paint;
        float4 fog;          // where the haze starts and ends, line spacing in feet, how much ink on flat land
        float4 extra;        // night, unused
    };
    struct Tile {
        float4 place;        // corner x, corner z, size, lowered by
        float4 feet;         // feet for one unit of height at the north and south edge, is far, unused
        float4 grid;         // corner in small squares, squares across
    };
    struct LandOut { float4 position [[position]]; float2 uv; float feet; float away; float2 square; };

    vertex LandOut landVertex(uint id [[vertex_id]], constant float *heights [[buffer(0)]], constant Tile &t [[buffer(1)]], constant Frame &f [[buffer(2)]], constant uint &across [[buffer(3)]]) {
        uint n = across + 1;
        float2 uv = float2(id % n, id / n) / float(across);
        float h = heights[id];
        float4 world = float4(t.place.x + uv.x * t.place.z, h - t.place.w, t.place.y + uv.y * t.place.z, 1);
        float4 e = f.view * world;
        LandOut o;
        o.position = f.projection * e;
        o.uv = uv;
        o.feet = h * mix(t.feet.x, t.feet.y, uv.y);
        o.away = length(e.xyz);
        o.square = t.grid.xy + uv * t.grid.z;
        return o;
    }

    static float lines(float v, float wide, float from, float to) {
        float w = fwidth(v);
        float l = 1 - smoothstep(0.0, wide, abs(fract(v - 0.5) - 0.5) / max(w, 1e-5));
        return l * (1 - smoothstep(from, to, w));
    }

    fragment float4 landFragment(LandOut in [[stage_in]], constant Tile &t [[buffer(1)]], constant Frame &f [[buffer(2)]], constant uchar *covered [[buffer(3)]], texture2d<float> shade [[texture(0)]]) {
        if (t.feet.z > 0.5) {
            // The far land steps aside wherever the near land is ready.
            int2 s = int2(floor(in.square));
            if (s.x >= 0 && s.x < 32 && s.y >= 0 && s.y < 32 && covered[s.y * 32 + s.x] != 0) discard_fragment();
        }
        constexpr sampler smp(filter::linear, mip_filter::linear, address::clamp_to_edge, max_anisotropy(8));
        float i = shade.sample(smp, in.uv).r;
        float fine = in.feet / f.fog.z;
        float l = lines(fine, 1.35, 0.12, 0.42), l5 = lines(fine / 5, 1.5, 0.10, 0.36);
        float3 c = f.extra.x > 0.5 ? mix(f.paper.rgb, f.ink.rgb, 0.10 + (0.62 - i) * 0.30) : mix(f.paper.rgb, f.ink.rgb, i);
        c = mix(c, f.ink.rgb, max(l * 0.20, l5 * 0.42));
        c = mix(c, f.sky.rgb, smoothstep(f.fog.x, f.fog.y, in.away) * 0.96);
        return float4(c, 1);
    }

    struct RoadPoint { packed_float3 at; packed_float2 side; float along; };
    struct RoadOut { float4 position [[position]]; float across; float along; float away; };
    struct Ribbon { float width, nearer, dashed, unused; float4 color; float4 shift; };

    vertex RoadOut roadVertex(uint id [[vertex_id]], constant RoadPoint *points [[buffer(0)]], constant Ribbon &r [[buffer(1)]], constant Frame &f [[buffer(2)]]) {
        RoadPoint p = points[id / 2];
        float s = (id % 2 == 0) ? -1.0 : 1.0;
        float3 at = float3(p.at) + r.shift.xyz;
        float d = distance(at, f.eye.xyz), k = f.eye.w;
        float w = r.width * (125 * k + d * 0.0056);
        float2 side = float2(p.side) * w * s;
        float4 e = f.view * float4(at.x + side.x, at.y, at.z + side.y, 1);
        float4 a = f.projection * e, b = f.projection * float4(e.xyz * (1 - r.nearer), 1);
        RoadOut o;
        // Drawn where it is, but tested as if a little closer, so that small bumps don't cover it.
        o.position = float4(a.xy, b.z / b.w * a.w, a.w);
        o.across = s;
        o.along = p.along / k;
        o.away = d;
        return o;
    }

    fragment float4 roadFragment(RoadOut in [[stage_in]], constant Ribbon &r [[buffer(1)]], constant Frame &f [[buffer(2)]]) {
        if (r.dashed > 0.5 && (fmod(in.along, 900.0) > 430.0 || in.away > 16000.0 * f.eye.w)) discard_fragment();
        return float4(mix(r.color.rgb, f.sky.rgb, smoothstep(f.fog.x, f.fog.y, in.away) * 0.9), 1);
    }
    """
}
