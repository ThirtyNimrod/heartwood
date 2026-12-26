#include <flutter/runtime_effect.glsl>

// Destination rect in logical canvas pixels: (x, y, width, height)
uniform vec4 uRect;
// Wind ripple params: (timeSec, ampUV, freq, phase)
uniform vec4 uWind;
// 6-stop botanical LUT ramp in sRGB [0..1]:
// c0=INK, c1=leafDeep, c2=leafDark, c3=leafBase, c4=leafSun, c5=leafRim
uniform vec3 uC0;
uniform vec3 uC1;
uniform vec3 uC2;
uniform vec3 uC3;
uniform vec3 uC4;
uniform vec3 uC5;
// Extra controls: (opacity, isLutFlag[1=LUT,0=colorTint], nightDim[0..1], unused)
uniform vec4 uFlags;

uniform sampler2D uSprite;

out vec4 fragColor;

vec3 sampleLut(float lum) {
  float t = clamp(lum, 0.0, 1.0) * 5.0;
  float f = fract(t);
  if (t < 1.0) return mix(uC0, uC1, f);
  if (t < 2.0) return mix(uC1, uC2, f);
  if (t < 3.0) return mix(uC2, uC3, f);
  if (t < 4.0) return mix(uC3, uC4, f);
  return mix(uC4, uC5, f);
}

void main() {
  vec2 uv = (FlutterFragCoord().xy - uRect.xy) / max(uRect.zw, vec2(1.0));

  // Subtle GPU UV leaf-tip wind ripple (0 KB extra assets; stronger near outer tips)
  if (uWind.y > 0.0001) {
    float tipWeight = 1.0 - uv.y * 0.45;
    uv.x += sin(uWind.x * uWind.z + uv.y * 5.5 + uWind.w) * uWind.y * tipWeight;
  }

  vec4 outColor = vec4(0.0);
  vec2 clampedUv = clamp(uv, vec2(0.0), vec2(1.0));
  vec4 tex = texture(uSprite, clampedUv);
  bool inBounds = uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0;

  if (inBounds && tex.a >= 0.004) {
    // Unpremultiply straight sRGB color before LUT mapping to avoid edge halos
    vec3 straight = clamp(tex.rgb / max(tex.a, 0.004), 0.0, 1.0);
    vec3 outRgb;
    if (uFlags.y > 0.5) {
      outRgb = sampleLut(straight.r);
    } else {
      // Full-color accent sprite (blossom, fig, callus scar, bamboo shoot) with optional night shade
      vec3 nightTint = vec3(0.118, 0.153, 0.200); // #1E2733
      outRgb = mix(straight, nightTint, uFlags.z * 0.42);
    }
    float a = tex.a * uFlags.x;
    outColor = vec4(outRgb * a, a);
  }

  fragColor = outColor;
}
