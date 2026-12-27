#version 460 core
// One piece of glass over the sea. Like a real lens it bends the picture at its rim, blurs it behind the words,
// and catches the light on its edge. The app gives the shape, this program works out the colour of every point.
#include <flutter/runtime_effect.glsl>
precision highp float;

uniform vec2 uAt;       // left top corner of the piece on the screen
uniform vec2 uSize;     // its width and height
uniform vec2 uScreen;   // width and height of the screen
uniform vec2 uFit;      // which part of the picture fills the screen
uniform float uZoom;
uniform float uRadius;  // round corners
uniform float uFrost;   // 0 = clear, 1 = fully blurred
uniform float uBend;    // how much the rim bends the picture
uniform float uVeil;    // 1 = the whole screen is soft, behind lists
uniform float uNight;   // 1 = dark look
uniform float uPress;   // 1 = a finger is on it
uniform float uPoint;   // size of one screen dot
uniform vec4 uTint;     // colour of the glass, and how strong it is
uniform sampler2D uSea;
uniform sampler2D uSoft;

out vec4 colour;

const vec3 GREY = vec3(.25, .65, .10);

// How far a point is from the edge of the piece. Less than 0 = inside.
float far(vec2 p) {
  vec2 b = uSize * .5, q = abs(p - b) - b + uRadius, m = max(q, 0.);
  float k = uRadius < min(b.x, b.y) - 1. ? 2.7 : 2.;  // softer corners than a plain quarter circle; a full lens stays round
  return min(max(q.x, q.y), 0.) + pow(pow(m.x, k) + pow(m.y, k), 1. / k) - uRadius;
}

vec3 behind(vec2 p, float frost) {
  vec2 at = clamp(((p + uAt) / uScreen - .5) * uFit / uZoom + .5, 0., 1.);
  vec3 c = mix(texture(uSea, at).rgb, texture(uSoft, at).rgb, max(frost, uVeil));
  return uNight > .5 ? c * (1. - .5 * uVeil) : mix(c, vec3(.90, .94, .965), .45 * uVeil);
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  float d = far(p), inside = smoothstep(uPoint * .75, -uPoint * .75, d);
  if (inside <= 0.) { colour = vec4(0.); return; }

  vec2 g = normalize(vec2(far(p + vec2(.7, 0.)) - far(p - vec2(.7, 0.)), far(p + vec2(0., .7)) - far(p - vec2(0., .7))) + 1e-5);
  float rim = min(min(uSize.x, uSize.y) * .5, 34.), k = 1. - clamp(-d / rim, 0., 1.);
  float bend = uBend * k * k * k;                                  // steep at the edge, flat in the middle
  float frost = uFrost * mix(.35, 1., smoothstep(0., 14., -d));    // clearer at the rim, blurred where the words are
  vec2 q = p - g * bend;
  // Red, green and blue bend a little differently, as in real glass.
  vec3 v = vec3(behind(q - g * bend * .08, frost).r, behind(q, frost).g, behind(q + g * bend * .08, frost).b);
  v = mix(vec3(dot(v, GREY)), v, 1.12);
  float core = smoothstep(0., 12., -d);
  v = mix(v, uTint.rgb, uTint.a * mix(.5, 1., core));

  // Dark glass gets darker where the sun is behind it, so white words are easy to read everywhere.
  float light = dot(v, GREY);
  if (uNight > .5 && uTint.r < .5 && light > .20) v *= mix(1., (.20 + (light - .20) * .2) / light, core);

  float lit = dot(g, normalize(vec2(-.55, -.83)));                  // the light comes from the top left
  lit = pow(abs(lit), 2.6) * (lit > 0. ? 1. : .62);
  v += smoothstep(2.1, .5, -d) * (.14 + .86 * lit) * mix(.62, .80, uNight);   // the thin bright edge
  v += exp(d * .16) * (.035 + .20 * lit) * mix(.45, 1., uNight);              // and its soft echo inside
  v += uPress * mix(-.10, .14, uNight);
  colour = vec4(clamp(v, 0., 1.), 1.) * inside;
}
