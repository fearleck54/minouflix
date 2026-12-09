#include <flutter/runtime_effect.glsl>

// Verre liquide : le fond est réfracté sur les bords (effet de loupe), légèrement dispersé en couleurs, adouci, avec un liseré lumineux.
uniform vec2 uSize;
uniform float uRadius;
uniform float uStrength;
uniform sampler2D uTexture;
out vec4 fragColor;

float sdBox(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

vec3 tap(vec2 p) {
  return texture(uTexture, clamp(p, vec2(1.0), uSize - vec2(1.0)) / uSize).rgb;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 c = uSize * 0.5;
  vec2 q = p - c;
  float d = sdBox(q, c, uRadius);
  vec2 e = vec2(1.5, 0.0);
  vec2 n = normalize(vec2(sdBox(q + e.xy, c, uRadius) - sdBox(q - e.xy, c, uRadius), sdBox(q + e.yx, c, uRadius) - sdBox(q - e.yx, c, uRadius)) + 1e-5);
  float depth = clamp(-d / uRadius, 0.0, 1.0);
  float lens = pow(1.0 - depth, 2.6) * uStrength;
  vec2 off = -n * lens;
  vec3 col;
  col.r = tap(p + off * 1.08).r;
  col.g = tap(p + off).g;
  col.b = tap(p + off * 0.92).b;
  vec3 soft = (tap(p + off + vec2(4.0, 0.0)) + tap(p + off - vec2(4.0, 0.0)) + tap(p + off + vec2(0.0, 4.0)) + tap(p + off - vec2(0.0, 4.0))) * 0.25;
  col = mix(col, soft, 0.6);
  col = col * 0.92 + vec3(0.05);
  float rim = smoothstep(0.0, 1.5, -d) * (1.0 - smoothstep(1.5, 5.0, -d));
  float light = 0.5 + 0.5 * dot(n, normalize(vec2(-0.55, -0.85)));
  col += rim * (0.10 + 0.40 * light);
  fragColor = vec4(col, 1.0);
}
