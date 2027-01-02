#version 460 core
// The launch scene (ACILIS-02): the logo and the wordmark on a pale blue wall
// where leaf shadows sway. The wall is a film without the logo; the logo's
// fixed data is baked in assets/launch/, and its light and shadow are worked
// out here, so it stays sharp on every screen.
// Study: design-exports/acilis-elevenlabs-2027-01-02/
#include <flutter/runtime_effect.glsl>
precision highp float;

uniform vec2 uSize;
uniform float uTime;
uniform vec2 uSun;     // azimuth, elevation
uniform float uZoom;
uniform float uBlend;  // from the film's picture to the one after it
uniform float uStart;  // 0 = the plain native launch colour
uniform float uReveal; // 0..1, the app appears behind a soft edge
uniform vec3 uCanvas;
uniform sampler2D uSurface;
uniform sampler2D uNormals;
uniform sampler2D uMaterial;
uniform sampler2D uFilm;
uniform sampler2D uFilmNext;

out vec4 fragColor;

const vec3 kLight = vec3(1.05, 1.01, 0.96);
const vec2 kFilm = vec2(9.0, 16.0);

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// The baked square: x 0..1, y 0..1.2.
bool baked(vec2 v) {
  return v.x > 0.0 && v.x < 1.0 && v.y > 0.0 && v.y < 1.2;
}
vec2 at(vec2 v) { return v / vec2(1.0, 1.2); }

float height(vec2 v) {
  return baked(v) ? texture(uNormals, at(v)).b * 0.08 : 0.0;
}

float sunlit(vec2 v, vec3 sun, float h, float jitter) {
  if (v.x < -0.5 || v.x > 1.5 || v.y < -0.5 || v.y > 1.7) return 1.0;
  float s = 1.0, from = h + 0.0012;
  vec2 d = normalize(sun.xy);
  float slope = sun.z / max(0.001, length(sun.xy));
  for (int i = 0; i < 24; i++) {
    float a = 0.46 * pow((float(i) + jitter) / 24.0, 1.6);
    float over = height(v + d * a) - from - a * slope;
    float soft = 0.135 * a + 0.0008;
    s = min(s, 1.0 - smoothstep(-soft, soft, over));
  }
  return s;
}

void main() {
  vec2 px = FlutterFragCoord().xy;

  // The app comes in from the corner the light comes from.
  const vec2 sweep = vec2(0.4226, 0.9063);
  float along = dot(px - uSize * 0.5, sweep) / dot(uSize, sweep) + 0.5;
  float alpha = uReveal <= 0.0
      ? 1.0
      : clamp((along - (uReveal * 1.22 - 0.22)) / 0.22, 0.0, 1.0);
  if (alpha <= 0.0) {
    fragColor = vec4(0.0);
    return;
  }

  // One unit is the scene's width on a tall phone; other shapes keep the
  // whole logo in view and centred. Wall and logo come closer together.
  float unit = min(uSize.x, uSize.y / 2.1667);
  vec2 middle = vec2(uSize.x * 0.5, uSize.y * 0.5 - unit * 0.08335);
  vec2 near = (px - middle) / uZoom;
  vec2 v = near / unit + 0.5;

  // The film fills the screen, whatever its shape.
  vec2 cover = kFilm * max(uSize.x / kFilm.x, uSize.y / kFilm.y);
  vec2 f = (near + middle - uSize * 0.5) / cover + 0.5;
  vec3 wall = mix(texture(uFilm, f).rgb, texture(uFilmNext, f).rgb, uBlend);

  vec3 base = wall, n = vec3(0.0, 0.0, 1.0);
  float shine = 0.0, word = 0.0, thing = 0.0, h = 0.0;
  if (baked(v)) {
    vec3 m = texture(uMaterial, at(v)).rgb, t = texture(uNormals, at(v)).rgb;
    shine = m.r;
    word = m.g;
    thing = m.b;
    h = t.b * 0.08;
    // 128/255 is the flat wall; an 8-bit half is not exactly 0.5.
    n.xy = (t.rg - 0.50196) * 2.0;
    n.z = sqrt(max(0.0, 1.0 - dot(n.xy, n.xy)));
    base = texture(uSurface, at(v)).rgb * mix(wall * 1.05, vec3(1.0), thing);
  }

  float ce = cos(uSun.y);
  vec3 sun = vec3(cos(uSun.x) * ce, sin(uSun.x) * ce, sin(uSun.y));
  float direct = sunlit(v, sun, h, hash(px));
  float facing = clamp(dot(n, sun) / max(0.16, sun.z), 0.0, 1.6);

  // The letters' shaded side keeps their own warmth instead of going black.
  vec3 own = mix(vec3(0.68, 0.64, 0.62),
                 base / max(0.01, max(base.r, max(base.g, base.b))), 0.55);
  float x = facing < 1.0 ? smoothstep(-0.25, 1.0, facing)
                         : 1.0 + (facing - 1.0) * 0.22;
  vec3 tone = mix(vec3(1.0), mix(own, vec3(1.0), x), word);
  vec3 light = mix(kLight, vec3(dot(kLight, vec3(0.3, 0.6, 0.1)) * 1.02),
                   0.62 * word);
  vec3 solid = base * mix(vec3(0.60, 0.585, 0.655),
                          light * mix(mix(1.0, facing, 0.38), 1.0, word) * tone,
                          direct);
  float gleam = max(0.0, dot(reflect(vec3(0.0, 0.0, -1.0), n), sun));
  solid += shine * direct * kLight *
           (pow(gleam, 38.0) * 0.75 + pow(gleam, 7.0) * 0.07);
  // The film is lit already: the logo only takes its sun away.
  vec3 c = mix(base * mix(vec3(0.60, 0.65, 0.74), vec3(1.0), direct), solid,
               thing);

  c = mix(uCanvas, c, uStart);
  // A little grain keeps the soft gradients from banding.
  c += (hash(px + fract(uTime) * 91.0) - 0.5) * 0.012 * uStart;
  fragColor = vec4(clamp(c, 0.0, 1.0) * alpha, alpha);
}
