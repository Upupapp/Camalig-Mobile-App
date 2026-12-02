// The opening film's sea (lib/screens/splash/opening_film.dart), ported from
// the owner's "Camalig Opening Animation" prototype (2026-12-01): perspective
// swells, glints, the drop's ripples and the wave's swell, all procedural.
// Coordinates are the film's 360 x 760 design space: uScale and uOffset map
// the screen onto it, as the film's cover fit does.
#version 460 core

#include <flutter/runtime_effect.glsl>

uniform float uT;
uniform float uA;
uniform float uHor;
uniform float uSwX;
uniform float uSwA;
uniform float uGlow;
uniform float uRip;
uniform float uScale;
uniform vec2 uOffset;

out vec4 fragColor;

const vec3 NAVY = vec3(.047, .231, .180);   // Deep Forest #0C3B2E
const vec3 OCEAN = vec3(.090, .333, .255);  // navy700 #175541, the lake
const vec3 CLOUD = vec3(.933, .961, .937); // Mint #EEF5EF
const vec3 BLUE = vec3(.427, .592, .451);   // Sage #6D9773

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3. - 2. * f);
  return mix(mix(hash(i), hash(i + vec2(1., 0.)), f.x), mix(hash(i + vec2(0., 1.)), hash(i + vec2(1., 1.)), f.x), f.y);
}

float hgt(vec2 g, float px, float fade) {
  float t = uT, h = 0.;
  h += sin(dot(g, vec2(.92, .38)) * 2.6 + t * 1.1) * .05;
  h += sin(dot(g, vec2(-.55, .83)) * 3.7 + t * 1.45) * .03;
  h += sin(dot(g, vec2(.2, .98)) * 6.2 - t * 1.9) * .012;
  h += (noise(g * 1.6 + vec2(t * .3, t * .18)) - .5) * .05;
  h *= fade;
  float age = t - uRip;
  if (age > 0. && age < 3.6) {
    float r = length(g - vec2(0., 18.750)), x = r - 7.5 * age;
    h += sin(7. * x) * exp(-pow(x / (1.1 + 1.4 * age), 2.)) * exp(-age * .85) * .2 * smoothstep(0., .4, r);
  }
  h += uSwA * .12 * exp(-pow((px - uSwX + 90.) / 120., 2.)) * sin(g.y * 3. - t * 6.);
  return h;
}

void main() {
  vec2 p = (FlutterFragCoord().xy - uOffset) / uScale;
  float gd = length(vec2(p.x - 180., p.y - 760.)) / 540.;
  vec3 bg = mix(NAVY, OCEAN, (1. - smoothstep(0., 1., gd)) * uGlow);
  float H = uHor, dy = p.y - H;
  // A faint light haze sitting on the horizon.
  bg += CLOUD * .05 * exp(-abs(dy) / 26.) * max(0., 1. - abs(p.x - 180.) / 240.) * uA;
  vec3 col = bg;
  if (dy > 0. && uA > 0.) {
    float z = 900. / max(dy, .8);
    vec2 g = vec2((p.x - 180.) * z / 300., z);
    float fade = exp(-z * .012), e = .03;
    float h0 = hgt(g, p.x, fade);
    vec3 n = normalize(vec3(-(hgt(g + vec2(e, 0.), p.x, fade) - h0) / e, 1., -(hgt(g + vec2(0., e), p.x, fade) - h0) / e));
    vec3 v = normalize(vec3(g.x, -1., g.y));
    vec3 r = reflect(v, n);
    float fr = .04 + .96 * pow(1. - max(dot(-v, n), 0.), 5.);
    vec3 sky = mix(OCEAN * 1.05, NAVY * .75, clamp(r.y * 2., 0., 1.));
    vec3 L = normalize(vec3(0., .32, 1.));
    float sd = max(dot(r, L), 0.);
    float spec = pow(sd, 420.) * 1.1 + pow(sd, 40.) * .07;
    vec3 deep = mix(vec3(.02, .12, .09), BLUE * .3, clamp(h0 * 5. + .3, 0., 1.));
    vec3 w = mix(deep, sky, fr) + CLOUD * spec;
    w += CLOUD * exp(-dy / 1.4) * .18 * max(0., 1. - abs(p.x - 180.) / 210.);
    col = mix(bg, w, uA * smoothstep(0., 4., dy));
  }
  fragColor = vec4(col, 1.);
}
