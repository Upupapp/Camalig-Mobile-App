// The opening film's wave (lib/screens/splash/opening_film.dart), ported from
// the owner's "Camalig Opening Animation" prototype (2026-12-01): four layers of
// see-through sea water, lit on the crest, foaming at the head. Premultiplied
// alpha, drawn over the film. Coordinates as in opening_sea.frag.
#version 460 core

#include <flutter/runtime_effect.glsl>

uniform float uT;
uniform float uTip;
uniform float uSub;
uniform float uA;
uniform float uScale;
uniform vec2 uOffset;

out vec4 fragColor;

const vec3 CLOUD = vec3(.933, .961, .937);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3. - 2. * f);
  return mix(mix(hash(i), hash(i + vec2(1., 0.)), f.x), mix(hash(i + vec2(0., 1.)), hash(i + vec2(1., 1.)), f.x), f.y);
}

vec4 layer(vec2 p, float amp, float th, float ph, float dy, float la) {
  float d = (uTip - p.x) / 560.;
  if (d < 0. || d > 1.) return vec4(0.);
  float y = mix(mix(330. + dy, 482., pow(d, .8)), 486., uSub) + amp * (1. - d * .3) * (1. - uSub) * sin(p.x / 70. - uT * 5.5 + ph);
  float w = th * pow(1. - d, .45) * sqrt(clamp((uTip - p.x) / 70., 0., 1.)) * (1. - uSub * .85);
  if (w < .5) return vec4(0.);
  float n = (p.y - (y - w * .5)) / w;
  if (n < 0. || n > 1.) return vec4(0.);
  float edge = smoothstep(0., .07, n) * smoothstep(1., .9, n);
  float hi = smoothstep(.3, 0., n), lo = smoothstep(.55, 1., n);
  float nn = noise(vec2((p.x + uT * 170.) * .035, n * 5. + sin(p.x * .02 - uT * 3.))) * .7 + noise(vec2((p.x + uT * 240.) * .09, n * 11.)) * .3;
  vec3 water = mix(vec3(.05, .25, .18), vec3(.55, .75, .58), nn * .85 + (1. - n) * .25);
  float caus = pow(abs(sin(p.x * .045 - uT * 8. + n * 4. + sin(p.x * .013 + n * 5. + uT * 2.6) * 2.6)), 18.) * smoothstep(.9, .2, n);
  float foam = 0.;
  float head = uTip - p.x;
  if (head < 60.) {
    float h = hash(floor(p * vec2(.5, .7)) + floor(uT * 24.));
    foam = step(.62, h) * smoothstep(60., 8., head) * smoothstep(.45, 0., n);
  }
  vec3 col = mix(water, CLOUD, clamp(hi * .85 + caus * .5 + foam, 0., 1.));
  float a = (.34 + .6 * hi + .25 * lo + caus * .22 + foam * .7) * edge * smoothstep(1., .25, d) * la;
  return vec4(col * a, a);
}

void main() {
  vec2 p = (FlutterFragCoord().xy - uOffset) / uScale;
  vec4 c = layer(p, 14., 170., .9, 10., .45);
  vec4 l = layer(p, 12., 46., 1.7, -58., .55);
  c = l + c * (1. - l.a);
  l = layer(p, 10., 40., 3.1, 56., .5);
  c = l + c * (1. - l.a);
  l = layer(p, 16., 104., 0., 0., .9);
  c = l + c * (1. - l.a);
  fragColor = c * uA;
}
