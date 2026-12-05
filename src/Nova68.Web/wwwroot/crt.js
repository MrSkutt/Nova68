// The picture tube effect in WebGL: the machine's picture drawn as on a television or a
// monitor of the time. The same shader as AMOS Like Basic's SCREEN CRT (and the same looks
// as the machine window's Cmd+T), drawn into a canvas about as large as it is shown.

export const LOOKS = [
  { name: 'Standard', scanlines: 0.55, curvature: 0.50, mask: 0.50, vignette: 0.50, brightness: 1.22, softness: 1.00 },
  { name: 'Subtle', scanlines: 0.25, curvature: 0.15, mask: 0.20, vignette: 0.25, brightness: 1.08, softness: 0.60 },
  { name: 'Arcade monitor', scanlines: 0.75, curvature: 0.30, mask: 0.70, vignette: 0.40, brightness: 1.35, softness: 0.70 },
  { name: 'Old TV', scanlines: 0.60, curvature: 0.90, mask: 0.60, vignette: 0.90, brightness: 1.28, softness: 1.00 },
  { name: 'Sharp and flat', scanlines: 0.45, curvature: 0.00, mask: 0.00, vignette: 0.00, brightness: 1.12, softness: 0.00 },
];

const VERTEX = `
attribute vec2 pos;
varying vec2 v;
void main() {
  v = vec2(pos.x * 0.5 + 0.5, 0.5 - pos.y * 0.5);
  gl_Position = vec4(pos, 0.0, 1.0);
}`;

const FRAGMENT = `
precision highp float;
uniform sampler2D image;
uniform vec2 res;           // the machine's picture
uniform float scanlines, curvature, mask, vignette, brightness, softness;
uniform float pixelScale;   // screen pixels per machine pixel
varying vec2 v;

void main() {
  // the curved glass: the picture pulled out towards the edges
  vec2 c = v * 2.0 - 1.0;
  float k = curvature * 0.12;
  c *= 1.0 + k * vec2(c.y * c.y, c.x * c.x);
  vec2 uv = c * 0.5 + 0.5;
  if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
    gl_FragColor = vec4(0.0, 0.0, 0.0, 1.0);
    return;
  }
  vec2 sp = uv * res;
  // sharp: the middle of the pixel; soft: between pixels (the texture is filtered)
  vec4 col = mix(texture2D(image, (floor(sp) + 0.5) / res), texture2D(image, sp / res), softness);
  // scanlines, brightest in the middle of each row; they fade when a row is under a pixel
  float fy = fract(sp.y) - 0.5;
  float fine = smoothstep(0.7, 1.1, pixelScale);
  float line = 1.0 - scanlines * fine * 0.9 * (fy * fy * 4.0);
  // the phosphor's red, green and blue stripes, a screen pixel each
  float m = mod(floor(gl_FragCoord.x), 3.0);
  float d = 1.0 - mask * fine * 0.36;
  vec3 stripes = m < 1.0 ? vec3(1.0, d, d) : (m < 2.0 ? vec3(d, 1.0, d) : vec3(d, d, 1.0));
  float vig = pow(clamp(16.0 * uv.x * uv.y * (1.0 - uv.x) * (1.0 - uv.y), 0.0, 1.0), vignette * 0.36);
  gl_FragColor = vec4(clamp(col.rgb * line * stripes * vig * brightness, 0.0, 1.0), 1.0);
}`;

export class CrtView {
  constructor(canvas) {
    this.canvas = canvas;
    const gl = canvas.getContext('webgl', { alpha: false, antialias: false });
    if (!gl) throw new Error('WebGL is not available');
    this.gl = gl;
    const shader = (type, source) => {
      const s = gl.createShader(type);
      gl.shaderSource(s, source);
      gl.compileShader(s);
      if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s));
      return s;
    };
    const program = gl.createProgram();
    gl.attachShader(program, shader(gl.VERTEX_SHADER, VERTEX));
    gl.attachShader(program, shader(gl.FRAGMENT_SHADER, FRAGMENT));
    gl.linkProgram(program);
    if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program));
    gl.useProgram(program);
    this.u = name => gl.getUniformLocation(program, name);

    // one triangle over the whole canvas
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
    const pos = gl.getAttribLocation(program, 'pos');
    gl.enableVertexAttribArray(pos);
    gl.vertexAttribPointer(pos, 2, gl.FLOAT, false, 0, 0);

    this.texture = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, this.texture);
    for (const [p, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR],
                          [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]])
      gl.texParameteri(gl.TEXTURE_2D, p, v);
    this.size = [0, 0];
  }

  /// The picture (RGBA bytes, width × height) with the look, as large as the canvas is shown
  draw(rgba, width, height, look) {
    const gl = this.gl;
    // the canvas's own pixels: a whole number of times the picture, about as many as on the screen
    const shownH = this.canvas.getBoundingClientRect().height * (window.devicePixelRatio || 1);
    const scale = Math.max(2, Math.min(Math.round(shownH / height), Math.floor(2160 / height)));
    if (this.canvas.width !== width * scale || this.canvas.height !== height * scale) {
      this.canvas.width = width * scale;
      this.canvas.height = height * scale;
    }
    gl.viewport(0, 0, this.canvas.width, this.canvas.height);
    if (this.size[0] !== width || this.size[1] !== height) {
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, width, height, 0, gl.RGBA, gl.UNSIGNED_BYTE, rgba);
      this.size = [width, height];
    } else {
      gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, width, height, gl.RGBA, gl.UNSIGNED_BYTE, rgba);
    }
    gl.uniform2f(this.u('res'), width, height);
    for (const key of ['scanlines', 'curvature', 'mask', 'vignette', 'brightness', 'softness'])
      gl.uniform1f(this.u(key), look[key]);
    gl.uniform1f(this.u('pixelScale'), scale);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
  }
}
