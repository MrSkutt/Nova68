// Nova 68 in the browser: the page's side. The machine (C#, WebAssembly) runs frames
// to the display's clock; the picture goes to the canvas, the sound to an AudioWorklet,
// and the keys, the mouse and the pads go in.

import { dotnet } from './_framework/dotnet.js';
import { CrtView, LOOKS } from './crt.js';
import { drawMonitor, MONITORS } from './monitor.js';
import { openDrive, keep, forget, retry, clearDrive, keepState, readState } from './drive.js';
import { readPads, describePads } from './pads.js';

const $ = id => document.getElementById(id);
const canvas = $('screen');
const ctx = canvas.getContext('2d', { alpha: false });
const machineBox = $('machine');
const startButton = $('start');
const status = $('status');

let image = ctx.createImageData(canvas.width, canvas.height);
let pixels = new Uint8Array(image.data.buffer);   // the view .NET copies into (it wants a Uint8Array)
let audio = null;          // { context, node }
let machineW = canvas.width, machineH = canvas.height;
const tube = $('tube');
let crt = null;            // the WebGL view, made the first time it is wanted
let look = null;           // the picture tube look, or null
let soundOn = true;
let running = false;
let started = false;       // the machine was started (it may have stopped since): its drive is kept
let leaving = false;       // the drive started over: nothing more kept

const focusScreen = () => (look ? tube : canvas).focus();

function say(text, error = false) {
  status.textContent = text;
  status.classList.toggle('error', error);
}

// ── Picture and sound, called from C# ────────────────────────────

function show(view, width, height) {
  if (canvas.width !== width || canvas.height !== height) {
    canvas.width = width;
    canvas.height = height;
    image = ctx.createImageData(width, height);
    pixels = new Uint8Array(image.data.buffer);
    machineBox.classList.toggle('four-three', width * 3 === height * 4);
    document.body.classList.toggle('wide', width >= 1280);   // 1280 × 720: the page as wide as the window
    machineW = width;
    machineH = height;
    layoutMonitor();                                  // (the glass: the picture's new shape)
  }
  machineW = width;
  machineH = height;
  view.copyTo(pixels);
  if (look && crt) crt.draw(pixels, width, height, look);
  else ctx.putImageData(image, 0, 0);
}

// A program that draws its own pointer (INP_HIDEPOINTER): the browser's hidden over the picture
function pointer(hidden) {
  for (const view of [canvas, tube]) view.style.cursor = hidden ? 'none' : '';
}

// ── The picture tube: the user's look (the button, the settings), or the program's wish ──

const KEYS = ['scanlines', 'curvature', 'mask', 'vignette', 'brightness', 'softness'];
const SLIDERS = [['Scanlines', 0, 100], ['Curvature', 0, 100], ['Phosphor mask', 0, 100],
                 ['Vignette', 0, 100], ['Brightness', 50, 200], ['Softness', 0, 100]];
const percentOf = l => KEYS.map(k => Math.round(l[k] * 100));
const same = (a, b) => a.every((v, i) => v === b[i]);
const lookOf = (p, name = 'your own') =>
  LOOKS.find(l => same(percentOf(l), p)) ?? Object.fromEntries([['name', name], ...KEYS.map((k, i) => [k, p[i] / 100])]);
let userOn = false, userValues = percentOf(LOOKS[0]);
let programActive = false, programLook = null;

function refreshLook() {
  look = programActive ? programLook : userOn ? lookOf(userValues) : null;
  if (look && !crt) {
    try { crt = new CrtView(tube); }
    catch (e) { look = null; say(`No picture tube effect here: ${e.message}`, true); }
  }
  canvas.hidden = !!look;
  tube.hidden = !look;
  $('crt').textContent = !look ? 'CRT off' : `CRT: ${programActive ? "the program's" : look.name}`;
  if (look && crt) crt.draw(pixels, machineW, machineH, look);
  else ctx.putImageData(image, 0, 0);
  showSettings();
}

function saveUser() {
  try { localStorage.setItem('nova68.crt', JSON.stringify({ on: userOn, values: userValues })); } catch { }
}

// The button: off → Standard → … → Sharp and flat → off (your own → Standard)
$('crt').addEventListener('click', () => {
  const at = userOn ? LOOKS.findIndex(l => same(percentOf(l), userValues)) : -1;
  const next = userOn ? at + 1 : 0;
  if (userOn && at >= 0 && next >= LOOKS.length) userOn = false;
  else { userOn = true; userValues = percentOf(LOOKS[Math.max(0, next)]); }
  programActive = false;
  saveUser();
  refreshLook();
});

// The settings: a slider for each value, the ready-made looks, and the SCREEN CRT line
const grid = $('crt-sliders');
const sliders = SLIDERS.map(([name, min, max], i) => {
  const label = document.createElement('label');
  label.textContent = name;
  const input = Object.assign(document.createElement('input'), { type: 'range', min, max, step: 1 });
  const value = document.createElement('span');
  input.addEventListener('input', () => {
    userValues = sliders.map(s => +s.input.value);
    userOn = true;
    programActive = false;
    saveUser();
    refreshLook();
  });
  label.htmlFor = input.id = 'crt-' + KEYS[i];
  grid.append(label, input, value);
  return { input, value };
});
for (const [i, l] of LOOKS.entries()) $('crt-look').add(new Option(l.name, i));
$('crt-look').add(new Option('Your own', -1));
$('crt-look').addEventListener('change', e => {
  const i = +e.target.value;
  if (i < 0) return;
  userOn = true;
  userValues = percentOf(LOOKS[i]);
  programActive = false;
  saveUser();
  refreshLook();
});
$('crt-copy').addEventListener('click', () => navigator.clipboard?.writeText($('crt-line').textContent));

function showSettings() {
  sliders.forEach((s, i) => { s.input.value = userValues[i]; s.value.textContent = userValues[i]; });
  $('crt-look').value = String(LOOKS.findIndex(l => same(percentOf(l), userValues)));
  $('crt-line').textContent = userOn ? `SCREEN CRT 1, ${userValues.join(', ')}` : 'SCREEN CRT 0';
}

// Called from C#: what the program asks for in VID_CRT (SCREEN CRT): 0 nothing, 1 off, 2 on
function programCrt(mode, values) {
  programActive = mode === 1 || mode === 2;
  programLook = mode === 2 ? lookOf([...values], "the program's") : null;
  refreshLook();
}

// ── The monitor round the picture: the user's (the button), or the program's wish (VID_FRAME) ──

const frameUnder = $('frame-under'), frameOver = $('frame-over');
let userMonitor = null;            // a name from MONITORS, or null
let programMonitor = 0;            // VID_FRAME: 0 the user's, 1 none, 2 on the first of MONITORS

function monitorName() {
  if (programMonitor === 1) return null;
  if (programMonitor >= 2) return MONITORS[programMonitor - 2] ?? null;
  return userMonitor;
}

function layoutMonitor() {
  const name = monitorName();
  machineBox.classList.toggle('framed', !!name);
  frameUnder.hidden = frameOver.hidden = !name;
  for (const view of [canvas, tube]) Object.assign(view.style, { left: '', top: '', width: '', height: '' });
  $('monitor').textContent = !name ? 'Monitor: none' : `Monitor: ${programMonitor >= 2 ? "the program's" : name}`;
  if (!name) return;
  const w = machineBox.clientWidth, h = machineBox.clientHeight, scale = window.devicePixelRatio || 1;
  const layers = [frameUnder, frameOver].map(view => {
    view.width = Math.round(w * scale);
    view.height = Math.round(h * scale);
    const c = view.getContext('2d');
    c.setTransform(scale, 0, 0, scale, 0, 0);
    return c;
  });
  const glass = drawMonitor(layers[0], layers[1], w, h, machineW / machineH, name);
  for (const view of [canvas, tube])
    Object.assign(view.style, { left: `${glass.left}px`, top: `${glass.top}px`, width: `${glass.width}px`, height: `${glass.height}px` });
  if (look && crt) crt.draw(pixels, machineW, machineH, look);
}
new ResizeObserver(() => monitorName() && layoutMonitor()).observe(machineBox);

// The button: none → C64 → Atari → TV → VGA → none
$('monitor').addEventListener('click', () => {
  const at = MONITORS.indexOf(userMonitor);
  userMonitor = at + 1 < MONITORS.length ? MONITORS[at + 1] : null;
  programMonitor = 0;
  try { localStorage.setItem('nova68.monitor', userMonitor ?? ''); } catch { }
  layoutMonitor();
  focusScreen();
});

// Called from C#: what the program asks for in VID_FRAME (SCREEN FRAME)
function programFrame(mode) {
  programMonitor = mode;
  layoutMonitor();
}

function sound(view) {
  if (!audio || !soundOn) return;
  const bytes = view.slice();                       // a copy: the view lives only during the call
  const samples = new Float32Array(bytes.buffer);
  audio.node.port.postMessage(samples, [samples.buffer]);
}

// ── The server's drive ───────────────────────────────────────────

// A server with a drive of its own (Docker, a folder mounted at /drive) lists its folders as JSON.
// The machine asks for its folders and files as it uses them, and waits for them: a request that
// waits, made here (the machine runs on the page's own thread)
async function serverDrive() {
  try {
    const r = await fetch('drive/', { headers: { Accept: 'application/json' } });
    return r.ok && (r.headers.get('content-type') ?? '').includes('json') && Array.isArray(await r.json());
  } catch { return false; }
}

// Whether the page may write there (through the relay): "yes", "password" (when it gives the one kept
// here, or asked for), or "off"
const drivePassword = () => { try { return localStorage.getItem('nova68.drive') ?? ''; } catch { return ''; } };
async function driveWrite(password = drivePassword()) {
  try {
    const r = await fetch('relay/drive', { cache: 'no-store', headers: password ? { 'X-Nova68-Drive': password } : {} });
    const answer = r.ok && (r.headers.get('content-type') ?? '').includes('json') ? await r.json() : null;
    return answer?.write === 'yes' || answer?.write === 'password' ? answer.write : 'off';
  } catch { return 'off'; }
}

// A change to the server's drive (a file written, a folder made, removed, moved …), the machine waiting:
// its status in two bytes, then the server's answer
function driveSend(method, url, view) {
  const x = new XMLHttpRequest();
  x.open(method, url, false);
  const password = drivePassword();
  if (password) x.setRequestHeader('X-Nova68-Drive', password);
  x.overrideMimeType('text/plain; charset=x-user-defined');
  try { x.send(method === 'PUT' ? view.slice() : null); } catch { return [0, 0]; }
  const text = x.responseText ?? '';
  const out = new Array(text.length + 2);
  out[0] = x.status >> 8; out[1] = x.status & 0xFF;
  for (let i = 0; i < text.length; i++) out[i + 2] = text.charCodeAt(i) & 0xFF;
  return out;
}

// Why a change there was not made, said under the machine
function driveSay(text) { say(text, true); }

// The panel's part for it: whether it is written, and the password to give
function showServerDrive(write) {
  $('server-drive').hidden = false;
  $('server-state').textContent = write === 'yes' ? 'you can write on it' : write === 'password' ? 'read only, until its password is given' : 'read only';
  $('server-unlock').hidden = write !== 'password';
  $('server-lock').hidden = !(write === 'yes' && drivePassword());
}
$('server-unlock').addEventListener('click', () => {
  $('server-wrong').hidden = true;
  $('server-password').value = '';
  $('server-ask').showModal();
});
$('server-ask').addEventListener('close', async () => {
  const password = $('server-password').value;
  if ($('server-ask').returnValue !== 'ok' || !password) { focusScreen(); return; }
  if (await driveWrite(password) !== 'yes') {
    $('server-wrong').hidden = false;
    $('server-ask').showModal();
    return;
  }
  try { localStorage.setItem('nova68.drive', password); } catch { }
  nova.ServerWritable(true, true);
  showServerDrive('yes');
  say('The Server folder can be written now: what is saved there is the server\'s, for everyone who opens the page.');
  focusScreen();
});
$('server-lock').addEventListener('click', () => {
  try { localStorage.removeItem('nova68.drive'); } catch { }
  nova.ServerWritable(false, true);
  showServerDrive('password');
});

// ── The server's relay: programs' connections ───────────────────

// A server with the relay (Docker: Nova68.Relay beside Caddy) answers relay/ with what it is
async function relayThere() {
  try {
    const r = await fetch('relay/', { cache: 'no-store' });
    return r.ok && (await r.text()).startsWith('Nova 68 relay');
  } catch { return false; }
}

function wsAddress(path) {
  const u = new URL(path, location.href);
  u.protocol = u.protocol === 'https:' ? 'wss:' : 'ws:';
  return u.href;
}

// Each connection a WebSocket to the relay: "ok" or "error N why" first, then the bytes, binary
const links = new Map();
let nextLink = 1;

function linkOpen(url) {
  const id = nextLink++;
  let ws;
  try { ws = new WebSocket(url); }
  catch { setTimeout(() => nova.LinkFailed(id, -5)); return id; }
  ws.binaryType = 'arraybuffer';
  links.set(id, ws);
  ws.onmessage = e => {
    if (typeof e.data !== 'string') nova.LinkData(id, new Uint8Array(e.data));
    else if (e.data === 'ok') nova.LinkOpened(id);
    else if (e.data.startsWith('error ')) nova.LinkFailed(id, parseInt(e.data.split(' ')[1], 10) || -5);
  };
  let there = false;
  ws.onopen = () => { there = true; };
  ws.onclose = () => {
    links.delete(id);
    if (!there && url.includes('/relay/link')) nova.LinkFailed(id, -1);   // (no such server, or it has no links)
    else nova.LinkClosed(id);
  };
  return id;
}

function linkSend(id, view) {
  const ws = links.get(id);
  if (ws?.readyState === WebSocket.OPEN) ws.send(view.slice());
}

function linkClose(id) {
  const ws = links.get(id);
  if (!ws) return;
  links.delete(id);
  ws.onmessage = ws.onclose = null;
  ws.close();               // (what was sent before goes first)
}

// A program wants to connect somewhere not yet allowed: asked, the machine going on meanwhile
const netAsk = $('net-ask');
function askNet(text) {
  $('net-text').textContent = text;
  netAsk.returnValue = '';
  netAsk.showModal();
}
netAsk.addEventListener('close', () => {
  nova.Answered(netAsk.returnValue === '' ? 2 : Number(netAsk.returnValue));   // (Esc: not)
  focusScreen();
});

// The places always allowed, kept in this browser
function keepNet(json) {
  try { localStorage.setItem('nova68.net', json); } catch { }
}

function fetchSync(url, listing) {
  const x = new XMLHttpRequest();
  x.open('GET', url, false);
  if (listing) x.setRequestHeader('Accept', 'application/json');
  x.overrideMimeType('text/plain; charset=x-user-defined');     // (its bytes as they are)
  try { x.send(); } catch { return null; }
  if (x.status !== 200) return null;
  const text = x.responseText;
  const bytes = new Uint8Array(text.length);
  for (let i = 0; i < text.length; i++) bytes[i] = text.charCodeAt(i) & 0xFF;
  return bytes;
}

// ── Start ────────────────────────────────────────────────────────

const { setModuleImports, getAssemblyExports, getConfig } = await dotnet.create();
setModuleImports('main.js', { show, audio: sound, crt: programCrt, frame: programFrame, pointer, keep, forget, fetchSync, driveSend, driveSay,
  linkOpen, linkSend, linkClose, askNet, keepNet, clipboardOut });
const nova = (await getAssemblyExports(getConfig().mainAssemblyName)).Nova68.Web.Program;
// The drive comes as .dat, a zip with every byte XOR $68: a firewall or web filter on the way (at
// work, say) can stop what is served as a zip, so it is sent as nothing in particular and turned
// back here. Such a filter may still answer for the server with a page of its own, or cut it short
async function fetchZip(url) {
  const response = await fetch(url);
  if (!response.ok) throw new Error(`${url} could not be fetched: ${response.status} ${response.statusText}`.trim());
  const bytes = new Uint8Array(await response.arrayBuffer());
  for (let i = 0; i < bytes.length; i++) bytes[i] ^= 0x68;   // back into the zip
  // A zip starts with PK 3 4 and ends with its directory's end, PK 5 6 (then at most a comment)
  let end = -1;
  for (let i = bytes.length - 22; i >= Math.max(0, bytes.length - 65557) && end < 0; i--)
    if (bytes[i] === 0x50 && bytes[i + 1] === 0x4B && bytes[i + 2] === 5 && bytes[i + 3] === 6) end = i;
  if (bytes[0] !== 0x50 || bytes[1] !== 0x4B || end < 0)
    throw new Error(`${url} came as ${bytes.length.toLocaleString('en')} bytes of ${response.headers.get('content-type') ?? 'something'}, not the drive: `
      + 'something on the way, such as a firewall or web filter at work, stopped or changed it. At home it works; '
      + 'elsewhere the network\'s owner can let it through.');
  return bytes;
}
// <meta name="nova68-game" content="wick/wick.n68">: a game on a page of its own (tools/export_web.cs, the
// editor's File → Export for the Web): its folder is all of the drive (game.dat), started as the page is
// clicked; no NovaOS, no buttons, nothing to build, no server. What it saves is kept in this browser, apart
// from other games on the same site
const game = document.querySelector('meta[name="nova68-game"]')?.content || null;
if (game) document.body.classList.add('game');
// <meta name="nova68-cover" content="cover.png">: the game's picture, shown as it waits to be clicked
const cover = game && document.querySelector('meta[name="nova68-cover"]')?.content;
if (cover) {
  startButton.classList.add('cover');
  startButton.style.backgroundImage = `url("${encodeURI(cover)}")`;
}
const EMPTY_ZIP = new Uint8Array([0x50, 0x4B, 5, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
let examples, sdk, kept, server, relay;
try {
  [examples, sdk, kept, server, relay] = await Promise.all(game
    ? [fetchZip('game.dat'), EMPTY_ZIP, openDrive(text => say(text, true), `nova68-game-${game}`), null, null]
    : [fetchZip('hd.dat'), fetchZip('sdk.dat'), openDrive(text => say(text, true)), serverDrive(), relayThere()]);
} catch (e) {
  say(e.message ?? String(e), true);                // the Start button stays off
  throw e;
}

// ?run=examples/asm/overdrive/overdrive.n68: a link straight to a program on HD
const params = new URLSearchParams(location.search);
const example = game ?? params.get('run');
// #share=…: a program in the link itself (File → Share as a Link in the editor), built and run
let sharedLink = !game && location.hash.startsWith('#share=') ? location.hash : null;

// ?crt=Old TV: a look for the picture tube; otherwise the one chosen here last time
try {
  const saved = JSON.parse(localStorage.getItem('nova68.crt') ?? 'null');
  if (saved?.values?.length === 6) { userOn = !!saved.on; userValues = saved.values; }
} catch { }
const asked = LOOKS.find(l => l.name.toLowerCase() === (params.get('crt') ?? '').toLowerCase());
if (asked) { userOn = true; userValues = percentOf(asked); }
else if (params.get('crt') === 'off') userOn = false;
refreshLook();

// ?frame=TV: a monitor round the picture; otherwise the one chosen here last time
try { userMonitor = MONITORS.find(m => m === localStorage.getItem('nova68.monitor')) ?? null; } catch { }
const framed = MONITORS.find(m => m.toLowerCase() === (params.get('frame') ?? '').toLowerCase());
if (framed) userMonitor = framed;
else if (params.get('frame') === 'none') userMonitor = null;
layoutMonitor();

startButton.disabled = false;
function startText() {
  const shared = sharedLink ? nova.SharedName(sharedLink) : '';
  $('start-text').textContent = game ? `Start ${document.title}`
    : example ? `Start ${example.split('/').pop().replace(/\.n68$/i, '')}`
    : shared ? `Start ${shared.replace(/\.(bas|s|n68)$/i, '')}` : 'Start Nova 68';
}
startText();

let starting = null;
function startMachine() {
  if (game && started && !running) return playAgain();
  starting ??= (async () => {
    startButton.hidden = true;
    const rate = await startAudio();
    nova.Unpack(examples, sdk);
    let lost = 0;
    for (const r of kept) {
      try { nova.Restore(String(r.path), String(r.kind), r.data instanceof Uint8Array ? r.data : new Uint8Array(0), Number(r.time) || 0); }
      catch (e) { lost++; console.error(e); }
    }
    if (lost > 0) say(`${lost} of what this browser kept of the drive could not be put back.`, true);
    examples = sdk = kept = null;                     // (in the drive now: not held twice)
    if (server) {
      const write = await driveWrite();
      try {
        nova.UseServer('drive/', write);
        showServerDrive(write);
      }
      catch (e) { say(`The server's drive could not be read: ${e.message ?? e}`, true); }
    }
    let allowed = '';
    try { allowed = localStorage.getItem('nova68.net') ?? ''; } catch { }
    nova.UseRelay(relay ? wsAddress('relay/') : '', allowed);   // (none: only links through a server a program names)
    nova.Start(rate);
    started = true;
    if (example && !nova.RunExample(example)) say(`There is no example ${example}: here is the list.`, true);
    running = true;
    focusScreen();
    requestAnimationFrame(tick);
    if (sharedLink && !example) setTimeout(() => runShared(sharedLink));
  })();
  return starting;
}
startButton.addEventListener('click', startMachine);

// A game that ended: its page waits to be clicked again (not the ROM's list of its files), and starts it anew
function gameOver() {
  running = false;
  startButton.classList.add('ended');
  $('start-text').textContent = `Play ${document.title} again`;
  startButton.hidden = false;
  startButton.focus();
}
function playAgain() {
  startButton.hidden = true;
  startButton.classList.remove('ended');
  nova.RunExample(game);
  running = true;
  last = 0;
  focusScreen();
  requestAnimationFrame(tick);
}

async function startAudio() {
  try {
    const context = new AudioContext({ latencyHint: 'interactive' });
    await context.audioWorklet.addModule('audio.js');
    const node = new AudioWorkletNode(context, 'nova-audio', { outputChannelCount: [2] });
    node.connect(context.destination);
    audio = { context, node };
    // Browsers let sound start only from a click or a key: not waited for, it starts at the
    // first one (opening a file may not count, and the promise would wait for ever)
    const wake = () => { if (context.state !== 'running') context.resume(); };
    wake();
    for (const kind of ['pointerdown', 'keydown']) window.addEventListener(kind, wake, true);
    return context.sampleRate;
  } catch (e) {
    say(window.isSecureContext ? 'No sound: ' + e.message
      : 'No sound: browsers play it only for pages served over HTTPS (or from localhost).', true);
    return 48000;
  }
}

// ── The clock: exactly 60 frames a second, whatever the display's rate ──

const frameMs = 1000 / 60;
let last = 0;
let owed = 0;

function tick(now) {
  if (!running) return;
  try {
    frame(now);
  } catch (e) {
    running = false;
    say(`The machine stopped: ${e.message ?? e}`, true);
    try { nova.KeepDrive(); } catch { }               // what it had changed is kept all the same
    console.error(e);
    return;
  }
  requestAnimationFrame(tick);
}


// Rewinding (its button or F8 held): back a point every other frame, the machine standing meanwhile
let rewinding = false;
let rewoundAt = 0;
function rewindFrame(now) {
  last = 0;                                               // (on from where it goes back to, nothing owed)
  if (now - rewoundAt < 2 * frameMs - 1) return;
  rewoundAt = now;
  const left = nova.RewindStep();
  say(left < 0 ? 'As far back as it goes.' : `Rewinding: ${left.toFixed(1)} s left`);
}
function rewind(on) {
  if (rewinding === on || !running) return;
  rewinding = on;
  if (!on) say('');
}

function frame(now) {
  if (!running) return;
  if (rewinding) return rewindFrame(now);
  if (last === 0 || now - last > 250) owed = frameMs;     // the first frame, or back from a hidden tab
  else owed += now - last;
  last = now;
  let frames = Math.floor(owed / frameMs);
  owed -= frames * frameMs;
  frames = Math.min(frames, 4);
  pollPads();
  if (frames > 0) {
    nova.RunFrames(frames);
    if (game && nova.Ended()) gameOver();
  }
}

// ── Keys: the browser's key codes as USB HID codes, as the machine wants them ──

const hid = { Enter: 40, Escape: 41, Backspace: 42, Tab: 43, Space: 44, Minus: 45, Equal: 46,
  BracketLeft: 47, BracketRight: 48, Backslash: 49, Semicolon: 51, Quote: 52, Backquote: 53,
  Comma: 54, Period: 55, Slash: 56, CapsLock: 57, PrintScreen: 70, ScrollLock: 71, Pause: 72,
  Insert: 73, Home: 74, PageUp: 75, Delete: 76, End: 77, PageDown: 78, ArrowRight: 79,
  ArrowLeft: 80, ArrowDown: 81, ArrowUp: 82, NumLock: 83, NumpadDivide: 84, NumpadMultiply: 85,
  NumpadSubtract: 86, NumpadAdd: 87, NumpadEnter: 88, Numpad0: 98, NumpadDecimal: 99,
  IntlBackslash: 100, ContextMenu: 101, ControlLeft: 224, ShiftLeft: 225, AltLeft: 226,
  MetaLeft: 227, ControlRight: 228, ShiftRight: 229, AltRight: 230, MetaRight: 231 };
for (let i = 0; i < 26; i++) hid['Key' + String.fromCharCode(65 + i)] = 4 + i;
for (let i = 1; i <= 9; i++) { hid['Digit' + i] = 29 + i; hid['Numpad' + i] = 88 + i; }
hid.Digit0 = 39;
for (let i = 1; i <= 12; i++) hid['F' + i] = 57 + i;

const control = { Enter: 10, NumpadEnter: 10, Backspace: 8, Tab: 9, Escape: 27 };

// Cmd with these is NovaOS's (Undo, Cut, Copy, Paste, Select All, Open, Duplicate, to the Trash);
// the browser keeps the rest of its Cmd keys
const cmdKeys = new Set(['KeyZ', 'KeyX', 'KeyC', 'KeyV', 'KeyA', 'KeyO', 'KeyD', 'Backspace']);
// … and with these it still does what it does, so that it pastes (and copies) the computer's clipboard
const clipKeys = new Set(['KeyX', 'KeyC', 'KeyV']);
const mac = /Mac|iPhone|iPad/.test(navigator.platform || navigator.userAgent);
const modifier = new Set(['Meta', 'Shift', 'Alt', 'Control']);

function forMachine(e) {
  if (!running || e.target instanceof HTMLButtonElement) return false;   // the page keeps its buttons
  if (netAsk.open) return false;                        // (and its question)
  if (modifier.has(e.key)) return true;                 // held, so that the machine knows which are, Cmd too
  if (e.metaKey) return cmdKeys.has(e.code);
  // Ctrl with a key is the browser's on Windows and Linux (but AltGr, which is Ctrl+Alt there, types);
  // on a Mac, where the browser's are Cmd's, the machine's
  return mac || altGr(e) || !(e.ctrlKey && e.key.length === 1);
}

const altGr = e => e.getModifierState?.('AltGraph') === true;

// What a key types: not with Ctrl (but AltGr), and with Alt only on a Mac, where Option types
// ($, @, [ …; with a letter its é and å, which NovaOS takes as a command); elsewhere Alt is only a command
const types = e => e.key.length === 1 && (altGr(e) || !e.ctrlKey && (mac || !e.altKey));

window.addEventListener('keydown', e => {
  clipboardWrite();                                       // (a key pressed: the page may now)
  if (e.code === 'F8' && running && !netAsk.open) {        // F8 held: rewinding
    e.preventDefault();
    rewind(true);
    return;
  }
  if (!forMachine(e)) return;
  const code = hid[e.code];
  if (code === undefined) return;
  if (e.key !== 'Meta' && !(e.metaKey && clipKeys.has(e.code))) e.preventDefault();
  if (!e.repeat) nova.KeyDown(code);
  if (e.metaKey && !modifier.has(e.key)) {
    nova.KeyUp(code);         // a Mac's browser sends no keyup for a key let go while Cmd is held
    return;
  }
  if (control[e.code]) nova.Char(control[e.code]);
  else if (types(e)) nova.Text(e.key);
});

window.addEventListener('keyup', e => {
  if (e.code === 'F8') return rewind(false);
  const code = hid[e.code];
  if (code !== undefined && running) nova.KeyUp(code);
});

// ── The computer's clipboard ──
// Cmd+V gives the page what is on it (the paste event, before the machine sees the key: it runs on
// the next frame), and the machine's programs paste that. What one copies is put there; where the
// browser will not let the page do it then (Safari: only as a key is pressed or a click made), it is
// put there at the next key or click, and until then the machine's is the newer: a paste is its own.

let clipPending = null;                                   // copied in the machine, not yet on the computer's

function clipboardOut(text) {
  clipPending = text;
  clipboardWrite();
}

function clipboardWrite() {
  if (clipPending === null || !navigator.clipboard?.writeText) return;
  const text = clipPending;
  navigator.clipboard.writeText(text).then(() => { if (clipPending === text) clipPending = null; }, () => {});
}

const typedIn = e => e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement;

document.addEventListener('paste', e => {
  if (!running || netAsk.open || typedIn(e)) return;
  e.preventDefault();
  const text = e.clipboardData?.getData('text/plain');
  if (text && clipPending === null) nova.ClipboardIn(text);
});

document.addEventListener('copy', e => {                  // (the machine's copy still waiting: now, as Cmd+C is pressed)
  if (!running || clipPending === null || typedIn(e)) return;
  e.preventDefault();
  e.clipboardData?.setData('text/plain', clipPending);
  clipPending = null;
});

window.addEventListener('focus', async () => {
  clipPending = null;                                     // (back from elsewhere: the computer's is the newer)
  // Where the page is let read it without asking (Chrome, once allowed), the computer's text at once,
  // for a Paste chosen from a menu too
  try {
    if (running && (await navigator.permissions?.query({ name: 'clipboard-read' }))?.state === 'granted')
      nova.ClipboardIn(await navigator.clipboard.readText());
  } catch { }
});

window.addEventListener('blur', () => {
  rewind(false);
  // Keys held when the page loses focus would stay down: let them all go
  if (running) for (const code of Object.values(hid)) nova.KeyUp(code);
});

// ── The mouse, in the machine's pixels ──

function mouseAt(e) {
  const r = e.currentTarget.getBoundingClientRect();
  // object-fit: contain: the picture is centred in the canvas box
  const scale = Math.min(r.width / machineW, r.height / machineH);
  const x = (e.clientX - r.left - (r.width - machineW * scale) / 2) / scale;
  const y = (e.clientY - r.top - (r.height - machineH * scale) / 2) / scale;
  nova.MouseMove(Math.floor(x), Math.floor(y));
}

for (const view of [canvas, tube]) {
  view.addEventListener('pointermove', e => running && mouseAt(e));
  view.addEventListener('pointerdown', e => {
    clipboardWrite();
    if (!running) return;
    view.focus();
    mouseAt(e);
    nova.MouseButton(e.button === 2 ? 1 : e.button === 1 ? 2 : 0, true);
  });
  view.addEventListener('pointerup', e => running && nova.MouseButton(e.button === 2 ? 1 : e.button === 1 ? 2 : 0, false));
  view.addEventListener('contextmenu', e => e.preventDefault());
  view.addEventListener('wheel', e => {
    if (!running) return;
    e.preventDefault();
    nova.Wheel(e.deltaY < 0 ? 1 : -1);
  }, { passive: false });
}

// ── Game controllers (pads.js) ──

const pollPads = () => readPads(navigator.getGamepads?.(), nova.Pad, (place, pad) =>
  say(`Controller ${place + 1}: ${pad.id.replace(/\s*\(.*$/, '') || 'a controller'}`
    + (pad.mapping === 'standard' ? '' : ' (this browser does not know its layout: some buttons may be elsewhere)')));

// What the browser shows of them, while its panel is open: a controller that does nothing in a game is either not
// there, and then it is the browser that does not see it, or its buttons are
const padsPanel = $('pads-panel');
function showPads() {
  if (!padsPanel.open) return;
  let lines;
  try { lines = navigator.getGamepads ? describePads(navigator.getGamepads()) : ['This browser has no support for controllers.']; }
  catch (e) { lines = [`The browser gives no controllers: ${e.message ?? e}`]; }
  const text = lines.length ? lines.join('\n') : 'The browser shows no controller. Press a button on it, with this page in front.';
  if ($('pads-list').textContent !== text) $('pads-list').textContent = text;
  setTimeout(showPads, 100);
}
padsPanel.addEventListener('toggle', showPads);

// ── The buttons ──

$('examples').addEventListener('click', () => { if (running) { nova.ShowExamples(); say(''); focusScreen(); } });
$('reset').addEventListener('click', e => { if (running) { nova.Reset(e.shiftKey); focusScreen(); } });
// Rewind: held (its pointer kept, wherever it goes, until it is let go)
const rewindButton = $('rewind');
rewindButton.addEventListener('pointerdown', e => { try { rewindButton.setPointerCapture(e.pointerId); } catch { } rewind(true); });
for (const kind of ['pointerup', 'pointercancel', 'lostpointercapture'])
  rewindButton.addEventListener(kind, () => { rewind(false); focusScreen(); });
rewindButton.addEventListener('contextmenu', e => e.preventDefault());
// A saved state: one for what runs (NovaOS, an example, a program opened), kept in this browser
$('save-state').addEventListener('click', async () => {
  if (!running) return;
  const name = nova.Running();
  try {
    await keepState(name, nova.SaveState());
    say(`The state is saved: Load state goes back to it (${name}).`);
  } catch (e) {
    say(`The state could not be kept in this browser: ${e?.message ?? e}`, true);
  }
  focusScreen();
});
$('load-state').addEventListener('click', async () => {
  if (!running) return;
  const name = nova.Running();
  try {
    const kept = await readState(name);
    if (!kept) say(`No state is saved yet for ${name}: Save state keeps one.`, true);
    else {
      const why = nova.LoadState(kept.data);
      last = 0;                                           // (on from it, nothing owed)
      say(why ? why : `Back to the state saved ${new Date(kept.time).toLocaleString()}.`, !!why);
    }
  } catch (e) {
    say(`The saved state could not be read: ${e?.message ?? e}`, true);
  }
  focusScreen();
});
// Full screen. A computer and an iPad have the Fullscreen API; iPhone Safari gives a web page none,
// so there the machine fills the screen by itself (pseudo-full) and a corner ✕ leaves it, since
// there is no Esc on a touch screen. The ✕ shows in the real full screen too, for a touch iPad.
const fullExit = $('full-exit');
const pseudoFull = on => { machineBox.classList.toggle('pseudo-full', on); fullExit.hidden = !on; focusScreen(); };
const inFull = () => document.fullscreenElement || machineBox.classList.contains('pseudo-full');
function enterFull() {
  if (machineBox.requestFullscreen) machineBox.requestFullscreen().then(focusScreen).catch(() => pseudoFull(true));
  else pseudoFull(true);
}
function exitFull() {
  if (document.fullscreenElement) document.exitFullscreen();   // fires fullscreenchange below
  else pseudoFull(false);
}
$('full').addEventListener('click', () => inFull() ? exitFull() : enterFull());
fullExit.addEventListener('click', exitFull);
document.addEventListener('fullscreenchange', () => { fullExit.hidden = !document.fullscreenElement; focusScreen(); });
$('sound').addEventListener('click', e => {
  soundOn = !soundOn;
  e.target.setAttribute('aria-pressed', soundOn);
  e.target.textContent = soundOn ? 'Sound on' : 'Sound off';
  focusScreen();
});
$('open').addEventListener('click', () => $('files').click());
$('files').addEventListener('change', e => { runFiles([...e.target.files]); e.target.value = ''; });

// ── The drive: kept in this browser, downloaded, or started over ──

// Kept now when the page is hidden or left (otherwise a second after a change)
const keepNow = () => { if (started && !leaving) { try { nova.KeepDrive(); } catch { } retry(); } };
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'hidden') keepNow(); });
window.addEventListener('pagehide', keepNow);

$('drive-download').addEventListener('click', async () => {
  await startMachine();
  const data = nova.DriveZip();
  const url = URL.createObjectURL(new Blob([data], { type: 'application/zip' }));
  Object.assign(document.createElement('a'), { href: url, download: 'Nova68-HD.zip' }).click();
  setTimeout(() => URL.revokeObjectURL(url), 10000);
});

$('drive-reset').addEventListener('click', async () => {
  if (!confirm('Start over with the drive Nova 68 comes with? All you changed on it in this browser is lost.')) return;
  leaving = true;
  running = false;
  try {
    await clearDrive();
  } catch (e) {
    console.error(e);                                 // (the page starts again all the same)
  } finally {
    location.reload();
  }
});

// ── Programs of one's own: opened or dropped, with the files they read ──

async function runFiles(files) {
  if (files.length === 0) return;
  try {
    await startMachine();
    const program = files.find(f => /\.n68$/i.test(f.name));
    const source = files.find(f => /\.(s|bas)$/i.test(f.name));
    if (!program && !source) {
      say(`${files.map(f => f.name).join(', ')}: not a Nova 68 program. Open a .n68, .s or .bas, with the files it reads.`, true);
      return;
    }
    let first = true;
    for (const f of files) {
      nova.AddFile(f.name, new Uint8Array(await f.arrayBuffer()), first);
      first = false;
    }
    await runAdded(program?.name ?? source.name, 'Examples goes back to the list.');
  } catch (e) {
    say(`Could not run it: ${e.message ?? e}`, true);
    console.error(e);
  }
}

// The program among the opened files run: a source built first (a .n68 beside it), its errors said
async function runAdded(name, after) {
  if (!/\.n68$/i.test(name)) {
    say(`Building ${name}…`);
    await new Promise(r => setTimeout(r));      // let the page show it
    const built = nova.Build(name);
    if (!/\.n68$/i.test(built)) {
      say(`${name} has errors:\n${built}`, true);
      return;
    }
    name = built;
  }
  nova.RunDropped(name);
  say(`Running ${name}. ${after}`);
  focusScreen();
}

// A link's program (#share=…): unpacked, kept in Shared on the drive, built and run
async function runShared(link) {
  try {
    const name = nova.OpenShared(link);
    if (name.startsWith('!')) {
      say(`The link's program could not be opened: ${name.slice(1)}.`, true);
      return;
    }
    const folder = name.replace(/\.(bas|s|n68)$/i, '');
    await runAdded(name, `It is in Shared/${folder} on the drive too; Examples goes back to NovaOS.`);
  } catch (e) {
    say(`Could not run the link's program: ${e.message ?? e}`, true);
    console.error(e);
  }
}

// Another link pasted into the address field: its program, at once if the machine runs
window.addEventListener('hashchange', () => {
  if (game || !location.hash.startsWith('#share=')) return;
  sharedLink = location.hash;
  if (started) runShared(sharedLink);
  else startText();
});

let dragDepth = 0;
window.addEventListener('dragenter', e => { e.preventDefault(); if (!game && ++dragDepth === 1) $('drop').hidden = false; });
window.addEventListener('dragleave', () => { if (--dragDepth === 0) $('drop').hidden = true; });
window.addEventListener('dragover', e => e.preventDefault());
window.addEventListener('drop', e => {
  e.preventDefault();
  dragDepth = 0;
  $('drop').hidden = true;
  if (!game) runFiles([...e.dataTransfer.files]);
});

// ?autostart: start at once (for testing; the sound waits for the first click or key)
if (params.has('autostart')) startMachine();
