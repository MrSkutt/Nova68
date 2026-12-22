// The browser's game controllers as the machine's four. A browser numbers them as it finds them, so the one in
// your hands may be its second or third (another device took the first place, or it was connected again), while a
// game for one player reads the machine's first. So each gets a place here when it is first used: a button
// pressed, or a stick pushed, takes the lowest one free.

// The standard mapping's buttons as the machine's (InputDevice.Pad…); the triggers (6, 7) go as how far they are pushed
const bits = [1 << 0, 1 << 1, 1 << 2, 1 << 3, 1 << 4, 1 << 5, 0, 0, 1 << 6, 1 << 7,
  1 << 8, 1 << 9, 1 << 10, 1 << 11, 1 << 12, 1 << 13, 1 << 14];

const places = [null, null, null, null];                   // who has each: its number and name in the browser

const key = p => `${p.index} ${p.id}`;
const down = b => typeof b === 'object' ? b.pressed || b.value > 0.5 : b > 0.5;
// (a device whose layout the browser does not know may have an axis that rests at its end: its buttons only)
const used = p => p.buttons.some(down) || (p.mapping === 'standard' && p.axes.slice(0, 4).some(a => Math.abs(a) > 0.6));

/** Reads the controllers (navigator.getGamepads()): give(place, connected, buttons, lx, ly, rx, ry, lt, rt) for each
 * that has a place, or has just left it; found(place, pad) when one gets its place. */
export function readPads(list, give, found) {
  const here = [...list ?? []].filter(p => p && p.connected);
  for (let i = 0; i < places.length; i++) {
    if (places[i] === null || here.some(p => key(p) === places[i])) continue;
    places[i] = null;                                     // gone
    give(i, false, 0, 0, 0, 0, 0, 0, 0);
  }
  for (const p of here) {
    let i = places.indexOf(key(p));
    if (i < 0) {
      if (!used(p)) continue;
      i = places.indexOf(null);
      if (i < 0) continue;                                // (four already)
      places[i] = key(p);
      found?.(i, p);
    }
    let buttons = 0;
    p.buttons.forEach((b, n) => { if (bits[n] && down(b)) buttons |= bits[n]; });
    const axis = n => Math.round(Math.max(-1, Math.min(1, p.axes[n] ?? 0)) * 32767);
    const trigger = n => Math.round(Math.max(0, Math.min(1, p.buttons[n]?.value ?? 0)) * 32767);
    give(i, true, buttons, axis(0), axis(1), axis(2), axis(3), trigger(6), trigger(7));
  }
}

const names = ['A', 'B', 'X', 'Y', 'LB', 'RB', 'LT', 'RT', 'Back', 'Start', 'LS', 'RS', 'Up', 'Down', 'Left', 'Right', 'Guide'];

/** What the browser shows of its controllers just now, a line each, for the page's panel: which it is to the machine,
 * its name, the buttons held and where its sticks are. */
export function describePads(list) {
  return [...list ?? []].filter(p => p).map(p => {
    const place = places.indexOf(key(p));
    const known = p.mapping === 'standard';
    const held = p.buttons.map((b, n) => down(b) ? (known && names[n]) || `button ${n}` : '').filter(b => b);
    return `${place < 0 ? 'Not used yet (press a button on it)' : `Controller ${place + 1}`}: ${p.id || 'without a name'}`
      + `${p.connected ? '' : ', not connected'}${known ? '' : ', a layout this browser does not know'}`
      + `. The browser's number ${p.index}, ${p.buttons.length} buttons, ${p.axes.length} axes`
      + `. Held: ${held.join(' ') || 'nothing'}. Sticks: ${p.axes.map(a => a.toFixed(1)).join(' ')}`;
  });
}
