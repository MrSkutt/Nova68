// Little Hours on the Mac's graphics card. Compiled when the app starts.
//
// light      what the village gives back of the sun, the sky and its lamps just now, in the size it was seen in
// village    that and the sky, by the camera; then what lives and moves, over it by how far away it is:
// people     round shapes seen by rays; their shadows, smoke, snow
// finish     the glow of what is bright, the depth of a small model, and what an eye makes of it all
#include <metal_stdlib>
using namespace metal;

struct U {
    float4 view;                // which part of the 640 × 360 is seen: x, y, wide, high
    float4 size;                // pixels wide, high; seconds; the season's day (0 – 2)
    float4 sun;                 // where the light comes from; how cloudy
    float4 sunlight;            // … what it gives; which of its times
    float4 air;                 // what the sky gives; how dark it is (0 – 1)
    float4 top;                 // the sky's top; how much it snows
    float4 foot;                // … and foot; how much light the air itself holds
    float4 moon;                // where, how old (0.5 full), how clear
    float4 bake;                // the village's picture: left, top, pixels for each of the 640; how many shines
    float4 focus;               // how far away it is sharp, how unsharp the rest is, how much glow, how large the snow is
    float4 lit[8];              // the 32 lights: how much each is on
    float4 north;               // how much there is of the northern lights
};
struct Shine { float4 at, way; };                                               // where, which light; way, how much (reach apart)
struct Shape { float4 a, b, c; };
struct Body { float4 at, turn; uint4 from; float4 light; };                      // where, how tall; which way, how large a ball it is in, -, -; its shapes: from, how many; a lantern's light

constant float3 eye = float3(0, -700, 232), ahead = float3(0, 0.990766, -0.135581), up = float3(0, 0.135581, 0.990766);
constexpr sampler smooth_(filter::linear, address::clamp_to_edge), smoothMip(filter::linear, mip_filter::linear, address::clamp_to_edge);

float3 ray(float2 s) { return normalize(ahead * 640 + float3(s.x - 320, 0, 0) - up * (s.y - 180)); }
float3 see(float3 p) { float3 q = p - eye; float d = dot(q, ahead); return float3(320 + q.x * 640 / d, 180 - dot(q, up) * 640 / d, d); }
float hash(float2 p) { float3 q = fract(float3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float hash3(float3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float noise(float2 p) { float2 i = floor(p), f = p - i; f = f * f * (3 - 2 * f); return mix(mix(hash(i), hash(i + float2(1, 0)), f.x), mix(hash(i + float2(0, 1)), hash(i + 1), f.x), f.y); }
float noise3(float3 p) { float3 i = floor(p), f = p - i; f = f * f * (3 - 2 * f); return mix(mix(mix(hash3(i), hash3(i + float3(1, 0, 0)), f.x), mix(hash3(i + float3(0, 1, 0)), hash3(i + float3(1, 1, 0)), f.x), f.y), mix(mix(hash3(i + float3(0, 0, 1)), hash3(i + float3(1, 0, 1)), f.x), mix(hash3(i + float3(0, 1, 1)), hash3(i + 1), f.x), f.y), f.z); }
float fbm(float2 p) { float s = 0, a = 0.5; for (int k = 0; k < 5; k++) { s += a * noise(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }
float on(constant U& u, uint light) { return u.lit[light >> 2][light & 3]; }
constant float3 warm = float3(1.0, 0.64, 0.30);

struct Full { float4 at [[position]]; float2 uv; };
vertex Full full(uint k [[vertex_id]]) { float2 p = float2((k << 1) & 2, k & 2); return { float4(p * float2(2, -2) + float2(-1, 1), 0, 1), p }; }

// ── The light on the village ──
fragment float4 light(Full in [[stage_in]], constant U& u [[buffer(0)]], texture2d<float> c0 [[texture(0)]], texture2d<float> c1 [[texture(1)]], texture2d<float> c2 [[texture(2)]], texture2d<float> facing [[texture(3)]], texture2d<uint> lamps [[texture(4)]], texture2d<float> sky [[texture(5)]], array<texture2d<float>, 8> suns [[texture(6)]], texture2d<uint> more [[texture(14)]])
{
    uint2 o = uint2(in.at.xy); float4 a = c0.read(o), b = c1.read(o), c = c2.read(o), f = facing.read(o); float cover = a.a; if (cover < 0.002) return 0;
    float3 colour = u.size.w < 1 ? mix(a.rgb, b.rgb, u.size.w) : mix(b.rgb, c.rgb, u.size.w - 1), n = f.xyz * 2 - 1; uint glow = uint(b.a * 255 + 0.5); float far = f.w * 3276.75;
    float2 s = (float2(o) + 0.5) / u.bake.z + u.bake.xy; float3 d = ray(s), p = eye + d * (far / dot(d, ahead));
    // snow is not quite even, and there is some light in it
    float white = smoothstep(0.62, 0.80, min(colour.r, min(colour.g, colour.b))) * step(far, 2990.0); if (white > 0 && glow == 0) { float2 e = float2(0.6, 0); float2 q = p.xy * 0.55 + p.z * 0.3; float h = noise(q) + 0.5 * noise(q * 2.7), hx = noise(q + e) + 0.5 * noise((q + e) * 2.7), hy = noise(q + e.yx) + 0.5 * noise((q + e.yx) * 2.7); n = normalize(n - float3(hx - h, hy - h, 0) * 0.16 * white); }
    float t = clamp(u.sunlight.w, 0.0, 30.98); uint k = uint(t); float seen = mix(suns[k >> 2].read(o)[k & 3], suns[(k + 1) >> 2].read(o)[(k + 1) & 3], fract(t)), facingSun = dot(n, u.sun.xyz); float direct = max(0.0, mix(facingSun, facingSun * 0.86 + 0.14, white)) * seen;
    float open = far > 2990 ? 1 : sky.read(o).r * 1.275; float3 air = u.air.rgb * open; air *= mix(float3(1), float3(0.94, 1.0, 1.09), white);
    float3 sum = u.sunlight.rgb * direct + air; uint4 l = lamps.read(o); float3 lamp = 0; if (l.x) lamp += exp2((float(l.y) - 160) / 22) * on(u, l.x); if (l.z) lamp += exp2((float(l.w) - 160) / 22) * on(u, l.z); l = more.read(o); if (l.x) lamp += exp2((float(l.y) - 160) / 22) * on(u, l.x); if (l.z) lamp += exp2((float(l.w) - 160) / 22) * on(u, l.z);
    float much = lamp.x; lamp = warm * (1.28 * (1 - exp(-much * 1.5)) + 0.35 * max(0.0, much - 1.0)); sum += lamp;
    // small crystals, each lit when the light falls just so
    if (white > 0.5 && far < 1500) { float2 cell = floor(p.xy * 2.2); float r = hash(cell + 7); if (r > 0.93) { float3 m = normalize(float3(hash(cell), hash(cell + 31), hash(cell + 57)) * 2 - 1 + float3(0, 0, 1.3)); float g = pow(max(0.0, dot(m, normalize(u.sun.xyz - d))), 60.0) * direct * 5 + pow(max(0.0, sin(r * 900 + u.size.z * 0.7)), 24.0) * much * 1.1; sum += g * (glow == 0) * (seen * u.sunlight.rgb + warm * much); } }
    float3 out = colour * sum; if (glow) { float lit = on(u, glow); float3 inside = colour * mix(glow == uint(u.north.y) ? sum * 0.8 : float3(0.10, 0.12, 0.15) + u.air.rgb * 0.35, float3(2.35, 1.95, 1.35), lit); out = inside; }
    // what is far away has more air before it
    float haze = 1 - exp(-max(0.0, far - 700) * (0.00022 + 0.0009 * u.top.w + 0.0004 * u.sun.w)); if (far > 2990) haze = max(haze, 0.42); out = mix(out, mix(u.foot.rgb, u.air.rgb * 1.15, 0.45), haze * 0.62);
    return float4(out * cover, cover);
}

// ── The village by the camera, and the sky over it ──
float4 crisp(texture2d<float> t, float2 uv)
{
    // (Catmull-Rom in five looks: a picture made larger that keeps its edges)
    float2 size = float2(t.get_width(), t.get_height()), q = uv * size, i = floor(q - 0.5) + 0.5, f = q - i, w0 = f * (-0.5 + f * (1 - 0.5 * f)), w1 = 1 + f * f * (-2.5 + 1.5 * f), w2 = f * (0.5 + f * (2 - 1.5 * f)), w3 = f * f * (-0.5 + 0.5 * f), w12 = w1 + w2; float2 a = (i - 1) / size, b = (i + w2 / w12) / size, c = (i + 2) / size;
    float4 s = t.sample(smooth_, float2(b.x, a.y)) * (w12.x * w0.y) + t.sample(smooth_, float2(a.x, b.y)) * (w0.x * w12.y) + t.sample(smooth_, b) * (w12.x * w12.y) + t.sample(smooth_, float2(c.x, b.y)) * (w3.x * w12.y) + t.sample(smooth_, float2(b.x, c.y)) * (w12.x * w3.y); return max(s / (w12.x * w0.y + w0.x * w12.y + w12.x * w12.y + w3.x * w12.y + w12.x * w3.y), 0.0);
}
float3 heaven(float2 s, constant U& u)
{
    float t = clamp((s.y + 6) / 56, 0.0, 1.0); float3 c = mix(u.top.rgb, u.foot.rgb, t * t * (1.6 - 0.6 * t)); float dark = u.air.w * (1 - u.sun.w);
    // stars, each in its own time
    if (dark > 0.02) { for (int k = 0; k < 2; k++) { float2 g = s * (k ? 0.34 : 0.19) + k * 50, i = floor(g); float r = hash(i + 3); if (r < 0.62) continue; float2 q = i + 0.2 + 0.6 * float2(hash(i + 11), hash(i + 23)); float size = 0.012 + 0.055 * pow(hash(i + 41), 5.0), l = length(g - q) / (k ? 0.34 : 0.19); float v = exp(-l * l / (size * size * 34)) * (0.65 + 0.35 * sin(u.size.z * (0.7 + 2 * r) + r * 80)); c += v * dark * mix(float3(0.7, 0.8, 1.0), float3(1.0, 0.86, 0.7), hash(i + 5)) * 0.9 * smoothstep(52.0, 26.0, s.y); } }
    if (u.moon.w > 0.01) {
        float2 q = (s - u.moon.xy) / 6.2; float r = length(q); float halo = exp(-r * 0.42) * 0.16 + exp(-r * 0.11) * 0.05; float full = 0.5 - 0.5 * cos(u.moon.z * 6.2831853); c += float3(0.86, 0.90, 1.0) * halo * u.moon.w * (0.25 + 0.75 * full);
        if (r < 1.05) { float z = sqrt(max(0.0, 1 - r * r)); float3 n = float3(q.x, -q.y, z); float a = u.moon.z * 6.2831853; float lit = smoothstep(-0.04, 0.16, dot(n, float3(sin(a), 0, -cos(a)))); float seas = 0.80 + 0.34 * fbm(q * 2.3 + 4); c = mix(c, float3(1.0, 0.97, 0.88) * (1.5 * seas * lit + 0.02) + c * 0.4, smoothstep(1.03, 0.97, r) * u.moon.w); }
    }
    // the northern lights: curtains, folded and moving, green at their foot and red high up
    if (u.north.x > 0.01) { float t = u.size.z; float3 sum = 0; for (int k = 0; k < 3; k++) { float x = s.x * (0.0042 + 0.0011 * k) + k * 3.7 + t * (0.006 - 0.004 * k), fold = fbm(float2(x * 1.6, t * 0.018 + k * 9)), foot = 40 - 9.0 * k + 13 * sin(x * 2.3 + fold * 3.4 + t * 0.03), h = (foot - s.y) / (24 + 22 * fold); if (h < -0.2) continue; float rays = 0.45 + 0.55 * noise(float2(s.x * 0.10 + fold * 26 + sin(t * 0.05 + k) * 4, t * 0.10 + k * 5)), v = smoothstep(-0.12, 0.06, h) * exp(-max(0.0, h) * 1.7) * rays * smoothstep(0.30, 0.62, fbm(float2(x * 1.1 + 20, t * 0.012 + k * 3))); sum += v * mix(float3(0.10, 0.80, 0.44), float3(0.52, 0.18, 0.66), smoothstep(0.15, 1.3, h)); } c += sum * u.north.x * 0.55; }
    // clouds: thin when there are few of them
    float2 w = float2(s.x * 0.010, s.y * 0.045 + 3) + float2(u.size.z * 0.0022, 0); float v = fbm(w + 0.6 * fbm(w * 1.7 + u.size.z * 0.0011)); float much = smoothstep(0.72 - 0.52 * u.sun.w, 0.98 - 0.42 * u.sun.w, v) * 0.85; float3 cloud = mix(u.air.rgb * 1.5, u.foot.rgb * 1.05, 0.5) + u.sunlight.rgb * 0.22; return mix(c, cloud, much * (0.35 + 0.65 * u.sun.w));
}
struct Seen { float4 colour [[color(0)]]; float far [[color(1)]]; };
fragment Seen village(Full in [[stage_in]], constant U& u [[buffer(0)]], constant Shine* posts [[buffer(1)]], texture2d<float> lit [[texture(0)]], texture2d<float> facing [[texture(1)]], texture2d<float> colour [[texture(2)]])
{
    float2 s = u.view.xy + in.uv * u.view.zw, uv = (s - u.bake.xy) * u.bake.z / float2(lit.get_width(), lit.get_height()); float4 c = crisp(lit, uv); float far = facing.read(uint2(clamp(uv, 0.0, 0.99999) * float2(facing.get_width(), facing.get_height()))).w * 3276.75; float3 out = c.rgb; if (c.a < 0.999) out += heaven(s, u) * (1 - c.a);
    // the light each lamp leaves in the air before what one sees
    float3 d = ray(s); float len = far / dot(d, ahead);
    // the ice: what is behind it is seen in it, less where there is snow on it
    float3 p = eye + d * len; if (abs(p.z + 6) < 1.2 && far < 900) { float2 whole = float2(facing.get_width(), facing.get_height()); float4 f = facing.sample(smooth_, uv); float3 a = colour.sample(smooth_, uv).rgb; float ice = smoothstep(0.985, 0.998, f.z * 2 - 1) * smoothstep(0.86, 0.66, a.r) * smoothstep(0.02, 0.10, a.b - a.r); if (ice > 0.01) {
        float3 n = normalize(float3((fbm(p.xy * 0.22) - 0.5) * 0.020, (fbm(p.xy * 0.22 + 40) - 0.5) * 0.030, 1)), r = reflect(d, n); float t = 3, last = 0; float3 seen = mix(u.foot.rgb, u.top.rgb, clamp(r.z * 3.2, 0.0, 1.0)) + float3(0.03, 0.26, 0.14) * u.north.x; for (int k = 0; k < 44; k++) { float3 q = see(p + r * t); float2 w = (q.xy - u.bake.xy) * u.bake.z / whole; if (any(w < 0) || any(w > 1)) break; float wall = facing.read(uint2(min(w, 0.9999) * whole)).w * 3276.75; if (wall < q.z - 1 && wall > q.z - 26) { float lo = last, hi = t; for (int j = 0; j < 5; j++) { float m = (lo + hi) * 0.5; q = see(p + r * m); w = (q.xy - u.bake.xy) * u.bake.z / whole; (facing.read(uint2(clamp(w, 0.0, 0.9999) * whole)).w * 3276.75 < q.z - 0.5 ? hi : lo) = m; } float4 g = lit.sample(smooth_, w); seen = g.rgb + seen * (1 - g.a); break; } last = t; t = t * 1.09 + 1.5; }
        float much = ice * (0.16 + 0.55 * pow(1 - max(0.0, -d.z), 5.0)); out = mix(out, seen, much); } }
    float air = 0; int many = int(u.bake.w); for (int k = 0; k < many; k++) { float v = on(u, uint(posts[k].at.w)); if (v < 0.01) continue; float3 q = posts[k].at.xyz - eye; float b = dot(q, d), h = sqrt(max(1.0, dot(q, q) - b * b)); if (h > 240) continue; air += v * posts[k].way.w * (atan((len - b) / h) + atan(b / h)) / h * smoothstep(240.0, 90.0, h); } out += warm * air * u.foot.w;
    return { float4(out, 1), far };
}

// ── Who lives there ──
float shape(float3 p, constant Shape& s)
{
    float3 a = s.a.xyz, b = s.b.xyz, q = p - a; switch (int(s.a.w)) {
    case 0: { float3 v = b - a; return length(q - v * clamp(dot(q, v) / dot(v, v), 0.0, 1.0)) - s.b.w; }
    case 1: { float3 r = q / b; float k = length(r), g = length(r / b); return g < 1e-5 ? -min(b.x, min(b.y, b.z)) : k * (k - 1) / g; }
    case 2: { float t = clamp(q.z / b.z, 0.0, 1.0); return max(length(q.xy) - mix(b.x, b.y, t) + 0.3, abs(q.z - b.z * 0.5) - b.z * 0.5 + 0.3) * 0.9 - 0.27; }
    case 3: { float3 e = abs(q) - b + s.b.w; return length(max(e, 0.0)) + min(max(e.x, max(e.y, e.z)), 0.0) - s.b.w; }
    case 4: { float2 e = float2(length(q.xy) - b.x, abs(q.z) - b.y) + 0.2; return length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - 0.2; }
    case 5: return max(length(q) - b.x, b.y - p.z);
    case 6: return length(float2(length(q.xy) - b.x, q.z)) - b.y;
    case 7: { float3 h = q - float3(-0.5, 0, 0.5); return max(length(h) - 3.55, q.x - 0.9 + max(0.0, 1.6 - q.z) * 0.5); }
    case 8: { float3 r = (q - float3(-0.6, 0, 0.1)) / float3(4.1, 4.1, 4.3); return max((length(r) - 1) * 4.0, q.x - 1.4); }
    case 9: { float2 e = b.z > 0.5 ? float2(length(q.xz) - b.x, abs(q.y) - b.y) : float2(length(q.yz) - b.x, abs(q.x) - b.y); return length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - 0.1; }
    case 10: { float2 e = float2(length(q.yz) - b.x, abs(q.x) - b.y); return length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - 0.1; }
    } return 1e5;
}
float all(float3 p, constant Shape* s, uint n) { float d = 1e5; for (uint k = 0; k < n; k++) { float e = shape(p, s[k]), h = max(0.35 - abs(d - e), 0.0) / 0.35; d = min(d, e) - h * h * 0.35 * 0.25; } return d; }
struct Quad { float4 at [[position]]; float2 s; uint who [[flat]]; float sunny [[flat]]; };
vertex Quad person(uint k [[vertex_id]], uint who [[instance_id]], constant U& u [[buffer(0)]], constant Body* bodies [[buffer(1)]], texture2d<float> facing [[texture(0)]], array<texture2d<float>, 8> suns [[texture(1)]])
{
    constant Body& b = bodies[who]; float3 q = see(b.at.xyz + float3(0, 0, b.turn.z)); float r = b.turn.y * 640 / q.z * 1.06; float2 c = float2(k & 1, k >> 1) * 2 - 1, s = q.xy + c * r; float2 n = (s - u.view.xy) / u.view.zw;
    // does the sun reach the ground where they stand?
    float3 f = see(b.at.xyz); float2 o = (f.xy - u.bake.xy) * u.bake.z; float t = clamp(u.sunlight.w, 0.0, 30.98); uint j = uint(t); float sum = 0, much = 0.001; for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) { uint2 i = uint2(clamp(o + float2(x, y) * u.bake.z * 0.9, 0.0, float2(facing.get_width() - 1, facing.get_height() - 1))); if (abs(facing.read(i).w * 3276.75 - f.z) > 25) continue; sum += mix(suns[j >> 2].read(i)[j & 3], suns[(j + 1) >> 2].read(i)[(j + 1) & 3], fract(t)); much++; }
    return { float4(n * float2(2, -2) + float2(-1, 1), 0, 1), s, who, sum / much };
}
fragment Seen people(Quad in [[stage_in]], constant U& u [[buffer(0)]], constant Body* bodies [[buffer(1)]], constant Shape* shapes [[buffer(2)]], constant Shine* shines [[buffer(3)]], constant uint& many [[buffer(4)]], texture2d<float> facing [[texture(0)]])
{
    constant Body& b = bodies[in.who]; constant Shape* s = shapes + b.from.x; uint n = b.from.y; float tall = b.at.w, ca = cos(b.turn.x), sa = sin(b.turn.x); float3 d = ray(in.s), o = eye - b.at.xyz; float3 ld = float3(d.x * ca + d.y * sa, -d.x * sa + d.y * ca, d.z), lo = float3(o.x * ca + o.y * sa, -o.x * sa + o.y * ca, o.z) / tall;
    float3 middle = float3(0, 0, b.turn.z / tall); float R = b.turn.y / tall, m = dot(middle - lo, ld), h = length(lo + ld * m - middle); if (h > R) discard_fragment(); float half_ = sqrt(R * R - h * h), t = m - half_, end = m + half_, pixel = u.view.w / u.size.y * m / 640, near_ = 1e5, at = t; bool hit = false;
    for (int k = 0; k < 56 && t < end; k++) { float e = all(lo + ld * t, s, n); if (e < near_) { near_ = e; at = t; } if (e < pixel * 0.25) { hit = true; break; } t += max(e * 0.92, 0.02); }
    float cover = hit ? 1 : clamp(1 - near_ / pixel, 0.0, 1.0); if (cover < 0.02) discard_fragment(); if (hit) at = t;
    // behind something?
    float far = at * tall * dot(d, ahead); float2 uv = (in.s - u.bake.xy) * u.bake.z; float wall = facing.read(uint2(clamp(uv, 0.0, float2(facing.get_width() - 1, facing.get_height() - 1)))).w * 3276.75; cover *= smoothstep(-4.0, -1.5, wall - far); if (cover < 0.02) discard_fragment();
    float3 p = lo + ld * at; const float e = 0.05; float3 g = normalize(float3(1, -1, -1) * all(p + float3(e, -e, -e), s, n) + float3(-1, -1, 1) * all(p + float3(-e, -e, e), s, n) + float3(-1, 1, -1) * all(p + float3(-e, e, -e), s, n) + float3(1, 1, 1) * all(p + e, s, n)); float3 N = float3(g.x * ca - g.y * sa, g.x * sa + g.y * ca, g.z);
    float best = 1e5; float4 c = 0; for (uint k = 0; k < n; k++) { float v = shape(p, s[k]); if (v < best) { best = v; c = s[k].c; } } float3 colour = c.rgb; float close = clamp(all(p + g * 1.2, s, n) / 1.2, 0.0, 1.0) * 0.6 + 0.4, low = 0.55 + 0.45 * smoothstep(0.0, 6.0, p.z);
    colour *= 0.94 + 0.12 * noise3(p * 3.1); float3 w = b.at.xyz + (d * at * tall + o); float3 sum = u.sunlight.rgb * in.sunny * max(0.0, dot(N, u.sun.xyz) * 0.85 + 0.15) * mix(close, 1.0, 0.5) + u.air.rgb * (0.62 + 0.38 * N.z) * close * low + u.air.rgb * float3(0.42, 0.44, 0.48) * max(0.0, -N.z * 0.6 + 0.4);
    float lamp = 0; for (uint k = 0; k < many; k++) { float v = on(u, uint(shines[k].at.w)); if (v < 0.01) continue; float3 q = shines[k].at.xyz - w; float l2 = dot(q, q); if (l2 > 34000) continue; float l = sqrt(l2); if (dot(shines[k].way.xyz, shines[k].way.xyz) > 0.1 && dot(-q, shines[k].way.xyz) < 0) continue; lamp += v * shines[k].way.w * (max(0.0, dot(N, q / l) * 0.8 + 0.2)) / (l2 + 90) * smoothstep(185.0, 90.0, l); } if (b.light.w > 0) { float3 q = b.light.xyz - w; float l2 = dot(q, q); lamp += b.light.w * max(0.0, dot(N, normalize(q)) * 0.6 + 0.4) / (l2 + 12); }
    sum += warm * 1.28 * (1 - exp(-lamp * 1.5)) * close; float rim = pow(1 - max(0.0, dot(N, -d)), 3.0); sum += u.air.rgb * rim * 0.55; float3 out = colour * sum; if (c.a > 0.5) { float dark = smoothstep(0.0, 0.6, u.air.w); out = colour * (c.a > 1.5 ? mix(1.0, 6.0, dark) : mix(0.5, 3.0, dark)); }
    float haze = 1 - exp(-max(0.0, far - 700) * (0.00022 + 0.0009 * u.top.w + 0.0004 * u.sun.w)); out = mix(out, mix(u.foot.rgb, u.air.rgb * 1.15, 0.45), haze * 0.62); return { float4(out * cover, cover), far };
}
// Their shadows: on the ground round their feet, and away from what lights them most
float shade(float3 p, float3 l, float high, float wide, float spread, bool car)
{
    if (l.z < 0.03) return 0; if (car) { float2 q = p.xy + l.xy * min(20.0, 6 / l.z); return smoothstep(9.5, 4.0, abs(q.y)) * smoothstep(33.0, 28.0, abs(q.x)); }
    float t = clamp(dot(float3(0, 0, high * 0.5) - p, l), 0.0, 70.0), near_ = 1e5; for (int k = 0; k < 7; k++) { float3 q = p + l * (t * (0.16 + 0.26 * k)); near_ = min(near_, length(q - float3(0, 0, clamp(q.z, 1.0, high))) - wide * (0.92 + spread * k)); } return smoothstep(1.4, -1.0, near_);
}
fragment float4 shadow(Quad in [[stage_in]], constant U& u [[buffer(0)]], constant Body* bodies [[buffer(1)]], constant Shine* shines [[buffer(3)]], constant uint& many [[buffer(4)]], texture2d<float> facing [[texture(0)]])
{
    constant Body& b = bodies[in.who]; float2 uv = (in.s - u.bake.xy) * u.bake.z; float far = facing.read(uint2(clamp(uv, 0.0, float2(facing.get_width() - 1, facing.get_height() - 1)))).w * 3276.75; float3 d = ray(in.s), p = eye + d * (far / dot(d, ahead)) - b.at.xyz; if (abs(p.z) > 9) discard_fragment(); bool car = b.from.z > 0; float high = b.turn.z * 1.6, wide = 2.9 * b.at.w; if (b.from.z == 0 && high < 14) wide = 2.2;
    float sunny = max(max(u.sunlight.r, u.sunlight.g), u.sunlight.b) * in.sunny, air = dot(u.air.rgb, float3(0.33)), lamp = 0, most = 0; float3 best = float3(0, 0, 1); for (uint k = 0; k < many; k++) { float v = on(u, uint(shines[k].at.w)); if (v < 0.01) continue; float3 q = shines[k].at.xyz - b.at.xyz; float l2 = dot(q, q); if (l2 > 34000) continue; if (dot(shines[k].way.xyz, shines[k].way.xyz) > 0.1 && dot(-q, shines[k].way.xyz) < 0) continue; float e = v * shines[k].way.w / (l2 + 90) * smoothstep(185.0, 90.0, sqrt(l2)); lamp += e; if (e > most) { most = e; best = normalize(q); } }
    float r = length(p.xy) / wide, close = car ? smoothstep(12.0, 5.0, abs(p.y)) * smoothstep(34.0, 28.0, abs(p.x)) * 0.6 : exp(-r * r * 0.7) * 0.55; lamp = 1.2 * (1 - exp(-lamp * 1.5)); float whole = sunny + air + lamp + 0.001, dark = close * 0.8; if (sunny > 0.01) dark += shade(p, u.sun.xyz, high, wide, 0.0, car) * sunny / whole; if (most > 0.02) dark += shade(p, best, high, wide, 0.09, car) * lamp / whole * 0.8; return float4(0, 0, 0, clamp(dark, 0.0, 0.85));
}

// ── Smoke, bulbs and snow ──
struct Puff { float4 at, look; };                                               // where, how large; how much there is, how old, which one, what: 0 smoke, 1 a small lamp
struct Dot { float4 at [[position]]; float2 q; float4 look [[flat]]; float far [[flat]]; float2 s; float3 lit [[flat]]; };
float3 lampsAt(float3 w, constant U& u, constant Shine* shines, uint many) { float lamp = 0; for (uint k = 0; k < many; k++) { float v = on(u, uint(shines[k].at.w)); if (v < 0.01) continue; float3 q = shines[k].at.xyz - w; float l2 = dot(q, q); if (l2 > 20000) continue; lamp += v * shines[k].way.w / (l2 + 90) * smoothstep(140.0, 60.0, sqrt(l2)); } return warm * lamp; }
vertex Dot puff(uint k [[vertex_id]], uint who [[instance_id]], constant U& u [[buffer(0)]], constant Puff* puffs [[buffer(1)]], constant Shine* shines [[buffer(3)]], constant uint& many [[buffer(4)]])
{
    constant Puff& b = puffs[who]; float3 q = see(b.at.xyz); float r = b.at.w * 640 / q.z; float2 c = float2(k & 1, k >> 1) * 2 - 1, s = q.xy + c * r; return { float4((s - u.view.xy) / u.view.zw * float2(2, -2) + float2(-1, 1), 0, 1), c, b.look, q.z, s, lampsAt(b.at.xyz, u, shines, many) };
}
fragment float4 puffs(Dot in [[stage_in]], constant U& u [[buffer(0)]], texture2d<float> facing [[texture(0)]])
{
    float2 uv = (in.s - u.bake.xy) * u.bake.z; float wall = facing.read(uint2(clamp(uv, 0.0, float2(facing.get_width() - 1, facing.get_height() - 1)))).w * 3276.75; float r = length(in.q); if (r > 1) discard_fragment();
    if (in.look.w > 0.5) { if (wall < in.far - 14) discard_fragment(); float g = exp(-r * r * 9) * 5 + exp(-r * r * 60) * 14; float3 all_[5] = { float3(1.0, 0.30, 0.24), float3(1.0, 0.72, 0.26), float3(0.36, 0.95, 0.42), float3(0.40, 0.62, 1.0), float3(1.0, 0.50, 0.74) }; return float4(all_[int(in.look.z)] * g * in.look.x, 0); }
    float n = fbm(in.q * 1.3 + float2(in.look.z * 7.7, in.look.y * 1.6)) * 0.9 + 0.15, a = smoothstep(1.0, 0.1, r + (0.5 - n) * 0.9) * in.look.x * smoothstep(-6.0, 6.0, wall - in.far); float3 c = u.air.rgb * 1.25 + u.sunlight.rgb * 0.35 * (0.6 + 0.4 * -in.q.x) + in.lit * 0.5; return float4(c * a, a);
}
vertex Dot flake(uint k [[vertex_id]], uint who [[instance_id]], constant U& u [[buffer(0)]], constant Shine* shines [[buffer(3)]], constant uint& many [[buffer(4)]])
{
    float a = hash(float2(who, 1.5)), b = hash(float2(who, 7.5)), c = hash(float2(who, 13.5)), e = hash(float2(who, 29.5)), t = u.size.z; float d = 170 + 1050 * pow(c, 0.95); float wind = 5 * sin(t * 0.11) + 3 * sin(t * 0.31 + d * 0.004); float x = (a * 760 + (wind * 6 + 5.0 * sin(t * (0.5 + e) + e * 40) - 4 * t * 0.6) * 640 / d), y = (b * 460 + (13 + 7 * e) * t * 640 / d); float2 s = float2(fract(x / 760) * 760 - 60, fract(y / 460) * 460 - 50);
    float3 w = eye + ray(s) * (d / dot(ray(s), ahead)); float r = (0.20 + 0.34 * e * e) * u.focus.w * 640 / d; float blur = abs(1 / d - 1 / u.focus.x) * 640 * 0.55 * (0.35 + u.focus.y * 0.35); float pixel = u.view.z / u.size.x; float R = max(length(float2(r, blur)), pixel * 0.8); float2 q = float2(k & 1, k >> 1) * 2 - 1, p = s + q * R; float much = min(0.92, r * r / (R * R) * 1.5) * mix(1.0, 0.62, smoothstep(520.0, 200.0, d));
    return { float4((p - u.view.xy) / u.view.zw * float2(2, -2) + float2(-1, 1), 0, 1), q, float4(much, r / R, e, 0), d, s, lampsAt(w, u, shines, many) };
}
fragment float4 flakes(Dot in [[stage_in]], constant U& u [[buffer(0)]], texture2d<float> facing [[texture(0)]])
{
    float r = length(in.q); if (r > 1) discard_fragment(); float2 uv = (in.s - u.bake.xy) * u.bake.z; float wall = facing.read(uint2(clamp(uv, 0.0, float2(facing.get_width() - 1, facing.get_height() - 1)))).w * 3276.75; if (wall < in.far) discard_fragment(); float edge = mix(0.85, 0.45, clamp(in.look.y * 1.2, 0.0, 1.0)), a = in.look.x * smoothstep(1.0, 1 - edge, r); float3 c = max(u.air.rgb * 1.9 + u.sunlight.rgb * 0.8, mix(u.foot.rgb, float3(dot(u.foot.rgb, float3(0.33))), 0.4) * 0.85) + 0.02 + in.lit * 1.6; float day = clamp(dot(u.air.rgb, float3(1.1)), 0.0, 1.0); return float4(c * a * mix(0.55, 1.0, day), a * day * day);
}

// ── What the eye makes of it ──
float3 soft4(texture2d<float> t, float2 uv, float lod)
{
    float2 size = float2(t.get_width(uint(lod)), t.get_height(uint(lod))), q = uv * size - 0.5, i = floor(q), f = q - i; float2 w0 = (1 - f) * (1 - f) * (1 - f) / 6, w1 = (4 - 6 * f * f + 3 * f * f * f) / 6, w2 = (1 + 3 * f + 3 * f * f - 3 * f * f * f) / 6, w3 = f * f * f / 6, g0 = w0 + w1, g1 = w2 + w3, h0 = (i - 0.5 + w1 / g0) / size, h1 = (i + 1.5 + w3 / g1) / size;
    return t.sample(smoothMip, h0, level(lod)).rgb * g0.x * g0.y + t.sample(smoothMip, float2(h1.x, h0.y), level(lod)).rgb * g1.x * g0.y + t.sample(smoothMip, float2(h0.x, h1.y), level(lod)).rgb * g0.x * g1.y + t.sample(smoothMip, h1, level(lod)).rgb * g1.x * g1.y;
}
fragment float4 finish(Full in [[stage_in]], constant U& u [[buffer(0)]], texture2d<float> hdr [[texture(0)]], texture2d<float> far [[texture(1)]])
{
    float2 uv = in.uv, one = 1 / float2(hdr.get_width(), hdr.get_height()); float d = far.sample(smooth_, uv).r; float zoom = 640 / u.view.z;
    // as near a small model: sharp at one distance, softer before and behind it
    float most = u.size.y * 0.0085 * zoom * u.focus.y, blur = clamp(abs(1 - u.focus.x / d) - 0.10, 0.0, 1.0) * most * 2.2; float3 c = hdr.sample(smooth_, uv).rgb;
    if (blur > 0.6) { blur = min(blur, u.size.y * 0.012); float3 sum = c; float n = 1; float turn = hash(in.at.xy) * 0.6; for (int k = 1; k < 34; k++) { float r = sqrt(k / 34.0) * blur, a = k * 2.39996 + turn; float2 q = uv + float2(cos(a), sin(a)) * r * one; float e = far.sample(smooth_, q).r, its = clamp(abs(1 - u.focus.x / e) - 0.10, 0.0, 1.0) * most * 2.2; float w = e < d - 20 ? smoothstep(r - 1.5, r + 1.5, its) : 1; sum += min(hdr.sample(smooth_, q).rgb, 12.0) * w; n += w; } c = sum / n; }
    // what is bright shines over its edges
    float3 glow = 0; const float w[7] = { 0, 0.30, 0.26, 0.20, 0.15, 0.11, 0.08 }; for (int k = 1; k < 7; k++) glow += soft4(hdr, uv, float(k)) * w[k]; c = mix(c, glow, 0.055 * u.focus.z) + max(glow - 0.85, 0.0) * 0.16 * u.focus.z;
    float2 q = uv - 0.5; c *= 1 - dot(q, q) * 0.42; c = 1 - exp(-c * 1.55); float y = dot(c, float3(0.3, 0.59, 0.11)); c = mix(float3(y), c, 1.06); c += (hash(in.at.xy + fract(u.size.z) * 91) - 0.5) / 150; return float4(c, 1);
}
fragment float4 copy(Full in [[stage_in]], texture2d<float> t [[texture(0)]]) { return t.sample(smooth_, in.uv); }

// The words, as a picture of their own
struct Card { float4 at; float4 much; };
vertex Full card(uint k [[vertex_id]], constant Card& c [[buffer(0)]]) { float2 q = float2(k & 1, k >> 1), p = c.at.xy + q * c.at.zw; return { float4(p * float2(2, -2) + float2(-1, 1), 0, 1), q }; }
fragment float4 cards(Full in [[stage_in]], constant Card& c [[buffer(0)]], texture2d<float> t [[texture(0)]]) { return t.sample(smooth_, in.uv) * c.much.x; }
