// The monitors round the machine's picture (VID_FRAME, SCREEN FRAME, the Monitor button), as the
// desktop app draws them (src/Nova68.Host/MonitorFrame.cs, from AMOS Like Basic), here with a 2D
// canvas: drawn in the page's own pixels, so as sharp in a big window as in a small one. Two
// layers, under and over the picture, which the page puts on either side of it.

// The monitors that come with Nova 68: VID_FRAME 2 is the first
export const MONITORS = ['C64', 'Atari', 'TV', 'VGA'];

const STYLES = {
  C64: { l: 10, r: 10, t: 9, b: 19, bezel: 5, tube: 1.6, glassRound: 3.5, bodyRound: 3,
    top: '#D9CBB2', bottom: '#A8977C', bezelColour: '#8C7B63', details: drawC64 },
  Atari: { l: 9, r: 9, t: 8, b: 17, bezel: 4.5, tube: 1.6, glassRound: 5, bodyRound: 2.5,
    top: '#D8D5CE', bottom: '#AEAAA2', bezelColour: '#48484B', details: drawAtari },
  TV: { l: 7, r: 38, t: 7, b: 9, bezel: 3, tube: 1.6, glassRound: 8, bodyRound: 2,
    top: '#6B4528', bottom: '#3A2414', bezelColour: '#1C1C1D', details: drawTv, wood: true },
  VGA: { l: 7, r: 7, t: 7, b: 15, bezel: 3.5, tube: 1.2, glassRound: 2, bodyRound: 2,
    top: '#EAE5D7', bottom: '#CBC4B1', bezelColour: '#D3CCBA', details: drawVga },
};

const TUBE = '#0B0B0C';
const rgba = (r, g, b, a) => `rgba(${r},${g},${b},${a / 255})`;
const rect = (left, top, right, bottom) => ({ left, top, right, bottom,
  get width() { return this.right - this.left; }, get height() { return this.bottom - this.top; },
  get midX() { return (this.left + this.right) / 2; }, get midY() { return (this.top + this.bottom) / 2; } });
const grow = (r, by) => rect(r.left - by, r.top - by, r.right + by, r.bottom + by);

/**
 * The monitor `name` for a box of width × height pixels and a picture of the shape aspect
 * (width / height), drawn into the two canvases' contexts (as large as the box) → the glass,
 * where the picture goes: { left, top, width, height } in the box's pixels.
 */
export function drawMonitor(under, over, width, height, aspect, name) {
  const s = STYLES[name];
  const p = layout(s, width, height, aspect);
  under.clearRect(0, 0, width, height);
  over.clearRect(0, 0, width, height);
  drawUnder(under, s, p, width, height);
  // the glass's rounded corners, which the square picture under them would show
  const gr = s.glassRound * p.g;
  const corners = new Path2D();
  corners.rect(p.glass.left, p.glass.top, p.glass.width, p.glass.height);
  corners.roundRect(p.glass.left, p.glass.top, p.glass.width, p.glass.height, gr);
  over.fillStyle = TUBE;
  over.fill(corners, 'evenodd');
  drawOver(over, s, p);
  return { left: p.glass.left, top: p.glass.top, width: p.glass.width, height: p.glass.height };
}

// The monitor as big as fits, its glass 100 high and 100 × aspect wide (in g, a hundredth of its height)
function layout(s, width, height, aspect) {
  const gw = 100 * aspect;
  const g = Math.min(width / (gw + s.l + s.r), height / (100 + s.t + s.b)) * 0.96;
  const bw = (gw + s.l + s.r) * g, bh = (100 + s.t + s.b) * g;
  const body = rect(width / 2 - bw / 2, height / 2 - bh / 2, width / 2 + bw / 2, height / 2 + bh / 2);
  const glass = rect(body.left + s.l * g, body.top + s.t * g, body.right - s.r * g, body.bottom - s.b * g);
  return { body, glass, tube: grow(glass, s.tube * g), bezel: grow(glass, s.bezel * g), g };
}

function roundRect(c, r, radius) {
  c.beginPath();
  c.roundRect(r.left, r.top, r.width, r.height, Math.max(0, radius));
}

// A shape's soft shadow (Skia's blur with sigma), drawn far off and its shadow put back
function blurred(c, sigma, colour, offsetX, offsetY, draw) {
  c.save();
  c.shadowColor = colour;
  c.shadowBlur = sigma * 2;
  c.shadowOffsetX = 100000 + offsetX;
  c.shadowOffsetY = offsetY;
  c.translate(-100000, 0);
  draw();
  c.restore();
}

function drawUnder(c, s, p, width, height) {
  const g = p.g;
  // A dark wall, and the monitor's shadow on it
  const wall = c.createRadialGradient(width / 2, height / 2, 0, width / 2, height / 2, Math.max(width, height) * 0.75);
  wall.addColorStop(0, '#2A2A2F');
  wall.addColorStop(1, '#0A0A0C');
  c.fillStyle = wall;
  c.fillRect(0, 0, width, height);
  blurred(c, 2.5 * g, rgba(0, 0, 0, 170), 0, 1.5 * g, () => {
    roundRect(c, p.body, s.bodyRound * g);
    c.fillStyle = '#000';
    c.fill();
  });

  // The case, lit from above
  const br = s.bodyRound * g;
  const body = c.createLinearGradient(0, p.body.top, 0, p.body.bottom);
  body.addColorStop(0, s.top);
  body.addColorStop(1, s.bottom);
  roundRect(c, p.body, br);
  c.fillStyle = body;
  c.fill();
  if (s.wood) drawWoodGrain(c, p.body, g);
  const edge = c.createLinearGradient(0, p.body.top, 0, p.body.bottom);
  edge.addColorStop(0, rgba(255, 255, 255, 110));
  edge.addColorStop(0.5, rgba(255, 255, 255, 0));
  edge.addColorStop(1, rgba(0, 0, 0, 90));
  roundRect(c, grow(p.body, -0.2 * g), br);
  c.lineWidth = Math.max(1, 0.35 * g);
  c.strokeStyle = edge;
  c.stroke();

  // The bezel, set into the case
  const bezelRound = (s.glassRound + s.bezel) * g * 0.8;
  roundRect(c, p.bezel, bezelRound);
  c.fillStyle = s.bezelColour;
  c.fill();
  bevel(c, p.bezel, bezelRound, 0.7 * g, true);

  // The tube's black edge round the glass
  roundRect(c, p.tube, (s.glassRound + s.tube) * g);
  c.fillStyle = TUBE;
  c.fill();

  s.details(c, p);
}

function drawOver(c, s, p) {
  const g = p.g, gr = s.glassRound * g;
  // A sharp black edge where the glass meets the tube, over the picture's soft edge
  roundRect(c, p.glass, gr);
  c.lineWidth = Math.max(1.5, 0.6 * g);
  c.strokeStyle = TUBE;
  c.stroke();

  // The glass: darker towards its edges, and a faint light on it
  c.save();
  roundRect(c, p.glass, gr);
  c.clip();
  blurred(c, 1.6 * g, rgba(0, 0, 0, 120), 0, 0, () => {
    roundRect(c, p.glass, gr);
    c.lineWidth = 3 * g;
    c.strokeStyle = '#000';
    c.stroke();
  });
  const cx = p.glass.left + p.glass.width * 0.28, cy = p.glass.top + p.glass.height * 0.12;
  const shine = c.createRadialGradient(cx, cy, 0, cx, cy, p.glass.width * 0.55);
  shine.addColorStop(0, rgba(255, 255, 255, 26));
  shine.addColorStop(1, rgba(255, 255, 255, 0));
  c.fillStyle = shine;
  c.fillRect(p.glass.left, p.glass.top, p.glass.width, p.glass.height);
  c.restore();
}

// ----- The monitors' own parts -----

function drawC64(c, p) {
  const g = p.g;
  // A panel along the bottom with a speaker, the power switch and its light
  const panel = rect(p.bezel.left, p.bezel.bottom + 3.5 * g, p.bezel.right, p.body.bottom - 3.5 * g);
  if (panel.height < 3 * g) return;
  fill(c, panel, 1.2 * g, '#9C8B72');
  bevel(c, panel, 1.2 * g, 0.5 * g, true);
  slits(c, rect(panel.left + 4 * g, panel.top + 2 * g, panel.left + 30 * g, panel.bottom - 2 * g), 0.9 * g, 2.2 * g, true);
  label(c, 'COLOR MONITOR', panel.midX, panel.midY, 3.2 * g, '#5A4C3B');
  const button = rect(panel.right - 14 * g, panel.midY - 2.2 * g, panel.right - 6 * g, panel.midY + 2.2 * g);
  fill(c, button, 0.8 * g, '#C9BCA5');
  bevel(c, button, 0.8 * g, 0.4 * g, false);
  led(c, panel.right - 19 * g, panel.midY, 1.1 * g, [0xFF, 0x30, 0x20]);
}

function drawAtari(c, p) {
  const g = p.g;
  const top = p.bezel.bottom + 3 * g, bottom = p.body.bottom - 3 * g;
  if (bottom - top < 3 * g) return;
  // Two knobs to the left, the speaker's slots to the right and the power light in between
  const y = (top + bottom) / 2;
  knob(c, p.bezel.left + 5 * g, y, 2.6 * g, [0x5A, 0x5A, 0x5E]);
  knob(c, p.bezel.left + 12 * g, y, 2.6 * g, [0x5A, 0x5A, 0x5E]);
  led(c, p.bezel.left + 19 * g, y, 0.9 * g, [0xFF, 0x40, 0x30]);
  label(c, 'COLOR MONITOR', p.body.midX, y, 3 * g, '#6E6B66');
  slits(c, rect(p.bezel.right - 34 * g, top + 0.5 * g, p.bezel.right, bottom - 0.5 * g), 0.9 * g, 2 * g, false);
}

function drawTv(c, p) {
  const g = p.g;
  // A chrome trim round the screen
  const trim = c.createLinearGradient(0, p.bezel.top, 0, p.bezel.bottom);
  trim.addColorStop(0, '#F0F0F0');
  trim.addColorStop(0.5, '#808084');
  trim.addColorStop(1, '#D0D0D4');
  roundRect(c, p.bezel, 10 * g * 0.8);
  c.lineWidth = 0.9 * g;
  c.strokeStyle = trim;
  c.stroke();

  // The control panel at the right: a channel dial, a volume knob and the speaker
  const panel = rect(p.bezel.right + 4 * g, p.bezel.top, p.body.right - 4 * g, p.bezel.bottom);
  if (panel.width < 8 * g) return;
  const metal = c.createLinearGradient(panel.left, 0, panel.right, 0);
  metal.addColorStop(0, '#8E8E92');
  metal.addColorStop(0.5, '#C4C4C8');
  metal.addColorStop(1, '#88888C');
  roundRect(c, panel, 1.5 * g);
  c.fillStyle = metal;
  c.fill();
  bevel(c, panel, 1.5 * g, 0.5 * g, true);
  const r = Math.min(panel.width * 0.32, 11 * g);
  dial(c, panel.midX, panel.top + r + 4 * g, r);
  knob(c, panel.midX, panel.top + 2 * r + 8 * g + r * 0.55, r * 0.55, [0x2A, 0x2A, 0x2C]);
  const grilleTop = panel.top + 2 * r + 12 * g + r * 1.1;
  if (panel.bottom - 4 * g > grilleTop + 4 * g) {
    const grille = rect(panel.left + 3 * g, grilleTop, panel.right - 3 * g, panel.bottom - 4 * g);
    fill(c, grille, g, '#2B2B2D');
    slits(c, grow(grille, -1.2 * g), 0.7 * g, 1.6 * g, false, '#111112');
  }
}

function drawVga(c, p) {
  const g = p.g;
  const top = p.bezel.bottom + 3 * g, bottom = p.body.bottom - 3 * g;
  if (bottom - top < 3 * g) return;
  const y = (top + bottom) / 2;
  // A badge to the left, the buttons for the picture, the light and the power button to the right
  const badge = rect(p.bezel.left + 2 * g, y - 2.2 * g, p.bezel.left + 20 * g, y + 2.2 * g);
  fill(c, badge, 0.6 * g, '#55545A');
  label(c, 'VGA', badge.midX, badge.midY, 3 * g, '#E8E4D8');
  const x = p.bezel.right - 24 * g;
  for (let i = 0; i < 4; i++) {
    const b = rect(x - i * 6 * g, y - 1.2 * g, x - i * 6 * g + 4.2 * g, y + 1.2 * g);
    fill(c, b, 0.5 * g, '#D9D2C1');
    bevel(c, b, 0.5 * g, 0.3 * g, false);
  }
  led(c, p.bezel.right - 13 * g, y, 0.8 * g, [0x40, 0xFF, 0x50]);
  const power = rect(p.bezel.right - 9 * g, y - 2.2 * g, p.bezel.right - g, y + 2.2 * g);
  fill(c, power, 0.8 * g, '#D9D2C1');
  bevel(c, power, 0.8 * g, 0.4 * g, false);
}

// ----- Drawing help -----

function fill(c, r, round, colour) {
  roundRect(c, r, round);
  c.fillStyle = colour;
  c.fill();
}

// A dark and a light edge: sunk into the case (dark at the top), or standing out of it
function bevel(c, r, round, width, sunk) {
  const dark = rgba(0, 0, 0, 120), light = rgba(255, 255, 255, 110);
  const shade = c.createLinearGradient(0, r.top, 0, r.bottom);
  shade.addColorStop(0, sunk ? dark : light);
  shade.addColorStop(1, sunk ? light : dark);
  roundRect(c, grow(r, -width / 2), round);
  c.lineWidth = Math.max(1, width);
  c.strokeStyle = shade;
  c.stroke();
}

function slits(c, r, width, step, vertical, colour) {
  if (r.width <= 0 || r.height <= 0) return;
  c.save();
  c.lineCap = 'round';
  const line = (x0, y0, x1, y1, w, style) => {
    c.beginPath();
    c.moveTo(x0, y0);
    c.lineTo(x1, y1);
    c.lineWidth = w;
    c.strokeStyle = style;
    c.stroke();
  };
  const dark = colour ?? rgba(0, 0, 0, 105), lit = rgba(255, 255, 255, colour ? 25 : 70);
  if (vertical)
    for (let x = r.left + width; x < r.right - width / 2; x += step) {
      line(x, r.top + width, x, r.bottom - width, width, dark);
      line(x + width * 0.75, r.top + width, x + width * 0.75, r.bottom - width, width * 0.5, lit);
    }
  else
    for (let y = r.top + width; y < r.bottom - width / 2; y += step) {
      line(r.left + width, y, r.right - width, y, width, dark);
      line(r.left + width, y + width * 0.75, r.right - width, y + width * 0.75, width * 0.5, lit);
    }
  c.restore();
}

function circle(c, x, y, r) {
  c.beginPath();
  c.arc(x, y, Math.max(0, r), 0, Math.PI * 2);
}

function led(c, x, y, r, [red, green, blue]) {
  const glow = c.createRadialGradient(x, y, 0, x, y, r * 3);
  glow.addColorStop(0, rgba(red, green, blue, 110));
  glow.addColorStop(1, rgba(red, green, blue, 0));
  circle(c, x, y, r * 3);
  c.fillStyle = glow;
  c.fill();
  const light = c.createRadialGradient(x - r * 0.3, y - r * 0.3, 0, x - r * 0.3, y - r * 0.3, r);
  light.addColorStop(0, '#fff');
  light.addColorStop(0.5, rgba(red, green, blue, 255));
  light.addColorStop(1, rgba(red, green, blue, 255));
  circle(c, x, y, r);
  c.fillStyle = light;
  c.fill();
}

const lighter = ([r, g, b], by) => `rgb(${[r, g, b].map(v => Math.min(255, Math.max(0, v + by))).join(',')})`;

function knob(c, x, y, r, colour) {
  blurred(c, r * 0.15, rgba(0, 0, 0, 90), 0, 0, () => {
    circle(c, x + r * 0.08, y + r * 0.15, r);
    c.fillStyle = '#000';
    c.fill();
  });
  const shade = c.createLinearGradient(x, y - r, x, y + r);
  shade.addColorStop(0, lighter(colour, 60));
  shade.addColorStop(0.5, lighter(colour, 0));
  shade.addColorStop(1, lighter(colour, -30));
  circle(c, x, y, r);
  c.fillStyle = shade;
  c.fill();
  c.save();
  c.lineCap = 'round';
  c.lineWidth = Math.max(1, r * 0.12);
  c.strokeStyle = rgba(255, 255, 255, 150);
  c.beginPath();
  c.moveTo(x, y - r * 0.85);
  c.lineTo(x, y - r * 0.45);
  c.stroke();
  c.restore();
}

function dial(c, x, y, r) {
  circle(c, x, y, r);
  c.fillStyle = '#222224';
  c.fill();
  c.lineWidth = Math.max(1, r * 0.04);
  c.strokeStyle = '#E0E0E0';
  for (let i = 0; i < 12; i++) {
    const a = i * Math.PI / 6, sx = Math.sin(a), cy = -Math.cos(a);
    c.beginPath();
    c.moveTo(x + sx * r * 0.82, y + cy * r * 0.82);
    c.lineTo(x + sx * r * 0.95, y + cy * r * 0.95);
    c.stroke();
  }
  knob(c, x, y, r * 0.66, [0x3A, 0x3A, 0x3D]);
}

function label(c, text, x, y, size, colour) {
  c.save();
  c.font = `bold ${size}px Helvetica, Arial, sans-serif`;
  c.textAlign = 'center';
  c.textBaseline = 'alphabetic';
  c.fillStyle = rgba(255, 255, 255, 70);
  c.fillText(text, x, y + size * 0.36 + size * 0.06);
  c.fillStyle = colour;
  c.fillText(text, x, y + size * 0.36);
  c.restore();
}

// Wood: streaks along the case, always the same (a seeded random, as the app's)
function drawWoodGrain(c, body, g) {
  let seed = 1984;
  const random = () => {
    seed = (seed + 0x6D2B79F5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  c.save();
  c.beginPath();
  c.rect(body.left, body.top, body.width, body.height);
  c.clip();
  const lines = Math.min(400, Math.max(10, Math.floor(body.height / (0.9 * g))));
  for (let i = 0; i < lines; i++) {
    const y = body.top + random() * body.height;
    const wave = (random() * 1.5 + 0.3) * g;
    const dark = random() < 0.65;
    c.lineWidth = (random() * 0.5 + 0.15) * g;
    c.strokeStyle = dark ? rgba(0x20, 0x10, 0x05, 25 + Math.floor(random() * 45))
                         : rgba(0xC0, 0x8A, 0x55, 10 + Math.floor(random() * 25));
    const phase = random() * 6;
    c.beginPath();
    c.moveTo(body.left, y);
    for (let x = body.left; x <= body.right + 10 * g; x += 10 * g)
      c.lineTo(x, y + wave * Math.sin(phase + x / (37 * g)));
    c.stroke();
  }
  c.restore();
}
