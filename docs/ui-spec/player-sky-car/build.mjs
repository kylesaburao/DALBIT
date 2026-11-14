// Brief 69 (player-flown sky cars): the UI boards' shared parts and the pilot board. `node main.mjs` writes the four
// `.dc.html` boards and canvas.json beside it. Every px comes from the house tokens (docs/ui-spec/moonlight-hud/components.md) or from the
// sky car HUD boards' screen geometry (docs/ui-spec/sky-car-hud/Screens.dc.html); nothing here is a new look.
import { writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));

// ---- tokens (components.md section 1) ----
const T = {
  Row: 8, Sec: 16, Block: 32, Btn: 44, Chip: 12, Key: 28, KeyR: 6, Pad: 20, Ring: 2, Corner: 12, Margin: 16,
  Stack: 280, PaneW: 320, Tag: 20, Toast: 36, Pill: 44, TrackPad: 4, Value: 20, FactPitch: 28, Title: 24,
  PanelW: 288, // the pilot panel: Panel-width buttons in a lift-slot Pane, wide enough for a Half with a KeyCap
  RowAction: 120, Spacing: 8
};
const LED = '#DEE4EC', INK = '#121212', S55 = 'rgba(222,228,236,.55)', S20 = 'rgba(222,228,236,.2)';
const EDGE = 'rgba(222,228,236,.3)', BRASS = '#B59258', ROBUX = '#3FA66B', DANGER = '#D24A3A';
const NOTE = 'color:rgba(222,228,236,.62);text-transform:none;letter-spacing:.02em;line-height:16px;';

// ---- components: instances of Components.dc.html (sky-car additions are listed in components.md "Sky car additions") ----
const glass = (day) => (day ? 'rgba(20,22,24,.95)' : 'rgba(20,22,24,.85)');
const btnCss = (role, state, main, float) => {
  let s = '';
  const ringCol = { secondary: 'rgba(222,228,236,.4)', danger: DANGER, spend: BRASS, robux: ROBUX, primary: LED }[role];
  if (role === 'primary' || (main && (role === 'robux' || role === 'spend'))) {
    const fill = role === 'robux' ? ROBUX : role === 'spend' ? BRASS : state === 'hover' ? '#CED3DA' : state === 'pressed' ? '#C2C7CD' : LED;
    s += `border:2px solid ${fill};background:${fill};color:${INK};`;
    if (state === 'unavailable') s = `border:2px solid ${S20};background:rgba(20,22,24,.85);color:${S20};`;
  } else {
    let ring = ringCol, ink = role === 'robux' ? ROBUX : role === 'spend' ? BRASS : S55, bg = float ? 'rgba(20,22,24,.95)' : 'rgba(20,22,24,.85)';
    if (role === 'secondary' && state === 'hover') ring = 'rgba(222,228,236,.75)';
    if (state === 'hover') bg = 'linear-gradient(rgba(222,228,236,.08),rgba(222,228,236,.08)),' + bg;
    if (state === 'pressed' || state === 'lit') bg = 'linear-gradient(rgba(222,228,236,.14),rgba(222,228,236,.14)),' + bg;
    if (state === 'lit') { ring = role === 'secondary' ? LED : ringCol; ink = LED; }
    if (state === 'unavailable') { ring = S20; ink = S20; }
    s += `border:2px solid ${ring};background:${bg};color:${ink};`;
  }
  const focusCol = { secondary: LED, primary: LED, danger: DANGER, spend: BRASS, robux: ROBUX }[role];
  if (state === 'focus') s += `outline:2px solid ${focusCol};outline-offset:4px;`;
  return s;
};
const keycap = (txt, lit) => `<span data-box class="key${lit ? ' lit' : ''}">${txt}</span>`;
const btn = ({ role = 'secondary', state = 'rest', text, w, key, clock, main, cls = '', target = true, float }) => {
  const pend = state === 'pending'
    ? `<span aria-hidden="true" style="position:absolute;inset:${role === 'primary' || main ? 2 : -2}px;border-radius:22px;border:2px solid ${role === 'primary' ? INK : LED}"></span>` : '';
  const width = w ? `width:${w}px;` : '';
  return `<button type="button" ${target ? 'data-target' : ''} class="btn ${cls}" style="${width}${btnCss(role, state === 'pending' ? 'rest' : state, main, float)}"><span>${text}</span>${clock ? `<span class="val" style="color:${S55}">${clock}</span>` : ''}${key ? keycap(key, false) : ''}${pend}</button>`;
};
const tag = (text, ring = true, full = false) => `<span data-box class="tag" style="${ring ? 'border:1px solid rgba(222,228,236,.4);' : ''}color:${full ? LED : S55}">${text}</span>`;
const rule = () => '<div class="rule"></div>';
const fact = (label, value, o = {}) => `<div class="fact" style="${o.h ? `height:${o.h}px;` : ''}"><span style="color:${o.lit ? LED : S55}">${label}</span>${o.cap ? keycap(o.cap, o.lit) : `<span class="val" style="color:${LED}">${value}</span>`}</div>`;
const infoIcon = '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M10.3 4.4a2 2 0 0 1 3.4 0l7.4 12.9A2 2 0 0 1 19.4 20.3H4.6a2 2 0 0 1-1.7-3L10.3 4.4z"/><path d="M12 9.5v4.2"/><path d="M12 16.9h.01"/></svg>';
const pillTrack = (pills, sel, o = {}) => `<div class="track" style="${o.w ? `width:${o.w}px;` : ''}${o.fade ? 'direction:rtl;' : ''}">${o.fade ? '<i class="fadeL" aria-hidden="true"></i>' : ''}<div style="display:flex;gap:4px;direction:ltr;flex:none">${pills.map((p, i) => `<span data-box ${i < (o.off || 0) ? 'aria-hidden="true" data-offscreen' : ''} class="pill" style="${p === sel ? `color:${LED};background:rgba(222,228,236,.14)` : `color:${S55}`}">${p}</span>`).join('')}</div></div>`;

const CSS = `
body{margin:0}
button{font-family:inherit;font-weight:500;text-transform:uppercase;cursor:default;margin:0}
.dk{font-family:'Montserrat',system-ui,sans-serif;font-weight:500;color:${LED};text-transform:uppercase;letter-spacing:.04em;font-size:12px;line-height:16px}
.dk *{box-sizing:border-box}
.dk table{border-collapse:collapse}
.btn.tight{padding:0 4px}
.btn{position:relative;height:44px;border-radius:22px;display:flex;align-items:center;justify-content:center;gap:8px;padding:0 12px;white-space:nowrap;font-size:12px;line-height:16px;letter-spacing:.04em;min-width:0}
.val{font-size:14px;line-height:20px;font-variant-numeric:tabular-nums;white-space:nowrap}
.key{height:28px;min-width:28px;padding:0 6px;border:2px solid rgba(222,228,236,.5);border-radius:6px;display:inline-flex;align-items:center;justify-content:center;font-size:12px;line-height:12px;color:${LED};white-space:nowrap;flex:none}
.key.lit{background:rgba(222,228,236,.14);border-color:${LED}}
.tag{height:20px;padding:0 8px;border-radius:999px;display:inline-flex;align-items:center;font-size:12px;line-height:16px;white-space:nowrap;flex:none}
.rule{height:1px;background:rgba(222,228,236,.18);flex:none}
.fact{display:flex;align-items:center;justify-content:space-between;gap:8px;min-height:20px}
.fact>span{white-space:nowrap}
.track{position:relative;display:flex;padding:4px;border-radius:999px;background:rgba(222,228,236,.06);border:2px solid rgba(222,228,236,.1);overflow:hidden;flex:none}
.pill{height:44px;min-width:44px;padding:0 12px;border-radius:999px;display:inline-flex;align-items:center;justify-content:center;font-size:12px;line-height:16px;white-space:nowrap;flex:none}
.fadeL{position:absolute;left:0;top:0;bottom:0;width:24px;background:linear-gradient(90deg,rgba(20,22,24,.95),rgba(20,22,24,0));z-index:2}
.glassbox{background:rgba(20,22,24,.85);box-shadow:inset 0 0 0 2px ${EDGE};border-radius:12px}
.title{font-size:18px;line-height:24px;white-space:nowrap;color:${LED}}
.meta{color:${S55};white-space:nowrap}
.note{${NOTE}}
.h1{font-size:24px;line-height:32px}
.h2{font-size:18px;line-height:24px}
.cell{display:flex;flex-direction:column;gap:8px}
.cell>.t{font-size:14px;line-height:20px;white-space:nowrap}
.frames{display:flex;gap:24px;align-items:flex-start}
.fr{display:flex;flex-direction:column;gap:8px}
.screen{position:relative;overflow:hidden;border-radius:4px;outline:1px solid rgba(222,228,236,.12);flex:none}
.screen>*{position:absolute}
th{text-align:left;font-weight:500;color:${S55};padding:8px 16px 8px 0;border-bottom:1px solid rgba(222,228,236,.18)}
td{padding:8px 16px 8px 0;border-bottom:1px solid rgba(222,228,236,.08);vertical-align:top;text-transform:none;letter-spacing:.02em}
td.u{text-transform:uppercase;letter-spacing:.04em}
`;
const shell = (title, w, body, extraCss = '') => `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>${title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Montserrat:wght@500&amp;display=swap" rel="stylesheet">
<style>${CSS}${extraCss}</style>
</helmet>
<div class="dk" style="width:${w}px;box-sizing:border-box;padding:40px;background:#0B0C0D;display:flex;flex-direction:column;gap:40px">
${body}
</div>
</x-dc>
</body>
</html>
`;

// ---- screens: the sky car HUD boards' furniture (Screens.dc.html SCR), unchanged ----
const SCR = {
  desk: { key: 'desk', name: 'Desktop 1280 x 720', w: 1280, h: 720, s: 1, touch: false, topbar: 58,
    rail: [[1200, 237], [1200, 317], [1200, 397], [1200, 477], [1200, 557]], disc: 64, hot: { x: [555.4, 614.3, 673.1], y: 653.8, size: 51.5, r: 11 }, chat: [16, 58, 360, 200] },
  short: { key: 'short', name: 'Desktop 1280 x 600', w: 1280, h: 600, s: 600 / 720, touch: false, topbar: 58,
    rail: [[1213.3, 169], [1213.3, 235.7], [1213.3, 302.3], [1213.3, 369], [1213.3, 435.7]], disc: 53.3, hot: { x: [569.5, 618.6, 667.7], y: 544.8, size: 42.9, r: 9.2 }, chat: [16, 58, 360, 200] },
  phone: { key: 'phone', name: 'Phone 844 x 390', w: 844, h: 390, s: 0.7, touch: true, topbar: 44, side: 47, bottom: 21,
    rail: [[741, 128.1], [741, 184.1], [741, 240.1], [685, 184.1], [685, 240.1]], disc: 44.8, hot: { x: [357.6, 402.4, 447.2], y: 318.6, size: 39.2, r: 8.4 },
    thumb: [0, 130, 337.6, 260], ring: [25, 390 - 93, 70], jump: [749, 300, 70], run: [690.2, 312.6, 44.8] },
  small: { key: 'small', name: 'Phone 667 x 375', w: 667, h: 375, s: 0.7, touch: true, topbar: 44, side: 47, bottom: 21,
    rail: [[611, 117], [611, 173], [611, 229], [555, 173], [555, 229]], disc: 44.8, hot: { x: [268.9, 313.7, 358.5], y: 324.6, size: 39.2, r: 8.4 },
    thumb: [0, 125, 266.8, 250], ring: [25, 375 - 93, 70], jump: [572, 285, 70], run: [513.2, 297.6, 44.8] }
};
const r1 = (v) => Math.round(v * 10) / 10;
const px = (v) => `${r1(v)}px`;
const P = (l, t, w, h, extra) => `left:${l};top:${t};width:${w};height:${h};${extra || ''}`;
const el = (style, inner = '', attrs = '') => `<div ${attrs} style="position:absolute;${style}">${inner}</div>`;
const dash = (round) => `border:1px dashed rgba(222,228,236,.35);border-radius:${round ? '50%' : '8px'};display:flex;align-items:center;justify-content:center;color:${S55};font-size:12px;line-height:16px;text-align:center;`;

const scene = (kind) => {
  const sky = kind === 'night' ? 'linear-gradient(#0E1420,#26324A 64%,#3A4558)' : 'linear-gradient(#6C99C4,#CFE3F5 64%)';
  const tow = kind === 'night' ? ['#1A1F28', '#171C24'] : ['rgba(70,80,92,.45)', 'rgba(70,80,92,.35)'];
  let h = el(P('0', '0', '100%', '100%', `background:${sky};`));
  if (kind !== 'interior') {
    h += el(P('6%', '40%', '5%', '40%', `background:${tow[0]};`)) + el(P('15%', '33%', '4%', '50%', `background:${tow[1]};`));
    h += el(P('72%', '36%', '6%', '46%', `background:${tow[0]};`)) + el(P('84%', '44%', '4%', '38%', `background:${tow[1]};`));
    h += el(P('0', '82%', '100%', '18%', 'background:linear-gradient(#C3CFDA,#8C99A5);opacity:.7;'));
  } else {
    h += el(P('0', '0', '100%', '100%', 'background:linear-gradient(#2A2723,#17130F);'));
    h += el(P('62%', '12%', '34%', '60%', 'background:linear-gradient(#7FA6CB,#CFE3F5);border:3px solid #15130F;'));
  }
  return h;
};
// the pilot's seat sketch: the windscreen's edge and the brass control column at the bench centre
const cockpit = () => el(P('0', '88%', '100%', '12%', 'background:linear-gradient(rgba(13,14,16,0),#0D0E10 60%);')) + el(P('48.6%', '86%', '2.8%', '14%', `background:${BRASS};border-radius:6px 6px 0 0;opacity:.8;`));

// the screen's furniture; `jump`: 'hidden' | 'shown' | 'none'
const env = (scr, o = {}) => {
  let h = '';
  const F = (kind, style, text = '') => el(style, text, `data-furniture="${kind}" aria-hidden="true"`);
  h += F('topbar', P('0', '0', '100%', px(scr.topbar), `background:rgba(11,12,13,.35);display:flex;align-items:center;padding-left:60px;color:rgba(222,228,236,.4);`), 'ROBLOX TOPBAR');
  if (scr.side) {
    h += F('inset', P('0', px(scr.topbar), px(scr.side), `calc(100% - ${scr.topbar}px)`, 'background:rgba(11,12,13,.35);'));
    h += F('inset', P(`calc(100% - ${scr.side}px)`, px(scr.topbar), px(scr.side), `calc(100% - ${scr.topbar}px)`, 'background:rgba(11,12,13,.35);'));
    h += F('inset', P(px(scr.side), `calc(100% - ${scr.bottom}px)`, `calc(100% - ${2 * scr.side}px)`, px(scr.bottom), 'background:rgba(11,12,13,.35);'));
  }
  if (scr.chat) h += F('chat', P(px(scr.chat[0]), px(scr.chat[1]), px(scr.chat[2]), px(scr.chat[3]), dash(false) + 'background:rgba(11,12,13,.55);'), 'CHAT');
  if (scr.thumb) h += F('thumbarea', P(px(scr.thumb[0]), px(scr.thumb[1]), px(scr.thumb[2]), px(scr.thumb[3]), dash(false)));
  if (scr.ring) h += F('thumbstick', P(px(scr.ring[0]), px(scr.ring[1]), px(scr.ring[2]), px(scr.ring[2]), 'border-radius:50%;border:2px solid rgba(222,228,236,.35);background:rgba(20,22,24,.3);'));
  for (const d of scr.rail) h += F('rail', P(px(d[0]), px(d[1]), px(scr.disc), px(scr.disc), 'border-radius:50%;background:rgba(20,22,24,.85);border:2px solid rgba(222,228,236,.4);'));
  if (!o.noHot) for (const x of scr.hot.x) h += F('hotbar', P(px(x), px(scr.hot.y), px(scr.hot.size), px(scr.hot.size), `border-radius:${scr.hot.r}px;background:rgba(20,22,24,.85);border:2px solid rgba(222,228,236,.4);`));
  if (scr.jump) {
    const j = scr.jump, r = scr.run;
    if (o.jump === 'shown') {
      h += F('jump', P(px(j[0]), px(j[1]), px(j[2]), px(j[2]), 'border-radius:50%;background:rgba(20,22,24,.55);border:2px dashed rgba(222,228,236,.6);display:flex;align-items:center;justify-content:center;color:rgba(222,228,236,.7);'), 'JUMP');
      h += F('run', P(px(r[0]), px(r[1]), px(r[2]), px(r[2]), 'border-radius:50%;background:rgba(20,22,24,.85);border:2px solid rgba(222,228,236,.4);'));
    } else {
      const G = (style, text = '') => el(style, text, 'data-ghost="hidden control" aria-hidden="true"');
      h += G(P(px(j[0]), px(j[1]), px(j[2]), px(j[2]), dash(true) + 'opacity:.6;'), 'JUMP HIDDEN');
      h += G(P(px(r[0]), px(r[1]), px(r[2]), px(r[2]), dash(true) + 'opacity:.6;'));
    }
  }
  return h;
};

// ---- the pilot panel (desktop; the lift HUD's slot, centred in the usable height, under the chat: rule R8) ----
const L = { Margin: 16, Ref: 720, MinScale: 0.7, MaxScale: 1.4, PanelMin: 1 };
const scaleOf = (scr) => Math.min(L.MaxScale, Math.max(L.MinScale, scr.h / L.Ref));
const place = (scr, H) => {
  const ps = Math.max(L.PanelMin, scaleOf(scr));
  const usable = scr.h - scr.topbar, hs = H * ps, m = L.Margin * ps;
  let top = Math.max(m, Math.min((usable - hs) / 2, usable - m - hs));
  if (scr.chat) top = Math.max(top, scr.chat[1] + scr.chat[3] + m - scr.topbar);
  return { ps, x: m, y: scr.topbar + top, h: hs, bottomClear: scr.h - (scr.topbar + top + hs) };
};

const STATE_WORDS = ['HOVER', 'CLIMB', 'DESCEND', 'CRUISE', 'BOOST'];
const ghost = (words) => words.map((g) => `<span aria-hidden="true" style="grid-area:1/1;visibility:hidden;white-space:nowrap">${g}</span>`).join('');
const slotWord = (txt, color) => `<span style="display:inline-grid;justify-items:end"><span style="grid-area:1/1;white-space:nowrap;color:${color}">${txt}</span>${ghost(STATE_WORDS)}</span>`;

// a pilot's state
const S = {
  hover: { word: 'HOVER', speed: 0, height: 24 },
  climb: { word: 'CLIMB', speed: 31, height: 118, up: true },
  boost: { word: 'BOOST', speed: 64, height: 118, boost: true },
  low: { word: 'HOVER', speed: 0, height: 3 },
  high: { word: 'CRUISE', speed: 31, height: 310 },
  limit: { word: 'CRUISE', speed: 9, height: 742, toast: 'TURN BACK' },
  locked: { word: 'CRUISE', speed: 31, height: 310, lock: true }
};
const EXIT_LOW = 12; // sample: the short drop (item 18) is the build's number; the boards use 12 m as the sample
const exitOk = (st) => st.height <= EXIT_LOW;
const num = (v, unit) => `${v} ${unit}`;

const keysFor = (input) => input === 'pad' ? { up: 'RT', down: 'LT', boost: 'L3', exit: 'B' } : { up: 'E', down: 'Q', boost: 'SHIFT', lock: 'L', exit: 'SPACE' };

const pilotPanel = (st, o) => {
  const k = keysFor(o.input);
  const exitState = st.exitPressed ? 'pressed' : exitOk(st) ? 'rest' : 'unavailable';
  const pair = `<div style="display:grid;grid-template-columns:1fr 1fr;gap:8px">${btn({ state: st.lock ? 'lit' : 'rest', text: st.lock ? 'LOCKED' : 'LOCK', key: k.lock, cls: 'half' })}${btn({ state: exitState, text: 'EXIT', key: k.exit, cls: 'half' })}</div>`;
  return `<section data-hud="pilot panel" aria-label="Sky car pilot" class="glassbox" style="display:flex;flex-direction:column;gap:${T.Sec}px;width:${T.PanelW}px;padding:${T.Pad}px;background:${glass(o.day)}">
<div style="display:flex;align-items:baseline;justify-content:space-between;gap:8px;height:24px"><span class="title">SKY CAR</span>${slotWord(st.word, S55)}</div>
<div style="display:flex;flex-direction:column;gap:8px">${fact('SPEED', num(st.speed, 'M/S'))}${fact('HEIGHT', num(st.height, 'M'))}</div>
<div style="display:flex;flex-direction:column;gap:8px">${fact('UP', '', { cap: k.up, lit: st.up, h: 28 })}${fact('DOWN', '', { cap: k.down, lit: st.down, h: 28 })}${fact('BOOST', '', { cap: k.boost, lit: st.boost, h: 28 })}</div>
${pair}
</section>`;
};
const PILOT_H = 2 * T.Pad + 24 + T.Sec + 48 + T.Sec + 100 + T.Sec + 44; // 304

const passPanel = (st, o) => `<section data-hud="passenger panel" aria-label="Sky car passenger" class="glassbox" style="display:flex;flex-direction:column;gap:${T.Sec}px;width:${T.PanelW}px;padding:${T.Pad}px;background:${glass(o.day)}">
<div style="display:flex;flex-direction:column;gap:4px"><span class="title">SKY CAR</span><span class="meta" style="font-size:12px;line-height:16px;text-transform:none;letter-spacing:.02em">${o.pilot || 'Kimmin_Hanwoo'}</span></div>
<div style="display:flex;flex-direction:column;gap:8px">${fact('SPEED', num(st.speed, 'M/S'))}${fact('HEIGHT', num(st.height, 'M'))}</div>
</section>`;
const PASS_H = 2 * T.Pad + 24 + 4 + 16 + T.Sec + 48; // 148

const toastEl = (txt, x, y, w) => el(`left:${px(x)};top:${px(y)};transform:translateX(-50%);height:${T.Toast}px;`, `<div data-hud="toast" style="display:inline-flex;align-items:center;gap:8px;height:${T.Toast}px;padding:0 16px;border-radius:18px;background:${glass(false)};color:${LED};white-space:nowrap">${infoIcon}<span>${txt}</span></div>`);

// phone pilot layout: from the furniture. Left pill top left clear of the thumbstick area; LOCK and EXIT top right; the held
// controls in one column left of the right menu column, bottom aligned to the safe area.
const phonePilot = (scr, st, o) => {
  const S_ = Math.max(1, scaleOf(scr));
  const m = L.Margin;
  const left = scr.side + m, right = scr.w - scr.side - m, top = scr.topbar + m, bottom = scr.h - scr.bottom;
  const railLeft = Math.min(...scr.rail.map((d) => d[0]));
  const colR = railLeft - T.Spacing, colW = 116, colL = colR - colW;
  let h = '';
  // readout pill
  h += el(`left:${px(left)};top:${px(top)};`, `<div data-hud="readout" style="display:flex;align-items:center;gap:${T.Sec}px;height:${T.Pill}px;padding:0 ${T.Sec}px;border-radius:22px;border:2px solid ${EDGE};background:${glass(o.day)};white-space:nowrap">${slotWord(st.word, LED)}<span style="width:1px;height:16px;background:rgba(222,228,236,.22)"></span><span style="display:flex;gap:8px;align-items:baseline"><span class="meta">SPEED</span><span class="val">${num(st.speed, 'M/S')}</span></span><span style="display:flex;gap:8px;align-items:baseline"><span class="meta">HEIGHT</span><span class="val">${num(st.height, 'M')}</span></span></div>`);
  // LOCK and EXIT: top right; where the top row can't hold the pill and the pair a Spacing apart (the small phone), they join the column above UP
  const exitState = st.exitPressed ? 'pressed' : exitOk(st) ? 'rest' : 'unavailable';
  const lockBtn = (w) => btn({ state: st.lock ? 'lit' : 'rest', text: st.lock ? 'LOCKED' : 'LOCK', w, float: true });
  const exitBtn = (w) => btn({ state: exitState, text: 'EXIT', w, float: true });
  const stacked = scr.key === 'small';
  if (!stacked) h += el(`left:${px(right - 2 * 88 - T.Row)};top:${px(top)};display:flex;gap:${T.Row}px;`, `${lockBtn(88)}${exitBtn(88)}`, 'data-hud="lock and exit"');
  const rows = stacked ? ['BOOST', 'DOWN', 'UP', 'EXIT', 'LOCK'] : ['BOOST', 'DOWN', 'UP'];
  rows.forEach((r, i) => {
    const y = bottom - T.Btn - i * (T.Btn + T.Row);
    const lit = (r === 'UP' && st.up) || (r === 'DOWN' && st.down) || (r === 'BOOST' && st.boost);
    const inner = r === 'LOCK' ? lockBtn(colW) : r === 'EXIT' ? exitBtn(colW) : btn({ state: lit ? 'lit' : 'rest', text: r, w: colW, float: true });
    h += el(`left:${px(colL)};top:${px(y)};`, inner, `data-hud="${r.toLowerCase()} button"`);
  });
  const tx = (Math.max(...scr.thumb.filter((_, i) => i === 2)) + T.Spacing + colL - T.Spacing) / 2;
  if (st.toast || st.toastExit) h += toastEl(st.toast || st.toastExit, tx, top + T.Pill + T.Row, 0);
  return h;
};

// one frame
const frame = (scr, st, o = {}) => {
  const day = o.day !== false;
  let els = scene(o.scene || 'day') + cockpit();
  const geo = [];
  els += env(scr, { jump: scr.touch && o.role === 'pass' && exitOk(st) ? 'shown' : 'hidden' });
  if (!scr.touch) {
    const H = o.role === 'pass' ? PASS_H : PILOT_H;
    const pl = place(scr, H);
    const style = `left:${px(pl.x)};top:${px(pl.y)};transform:scale(${pl.ps});transform-origin:0 0;`;
    els += el(style, o.role === 'pass' ? passPanel(st, { day, pilot: o.pilot }) : pilotPanel(st, { day, input: o.input }));
    geo.push(`Panel ${r1(pl.x)} across, ${r1(pl.y)} to ${r1(pl.y + pl.h)} down (${r1(pl.h)} tall at scale ${pl.ps.toFixed(2)}), ${r1(pl.y - (scr.chat[1] + scr.chat[3]))} under the chat, ${r1(pl.bottomClear)} over the screen's bottom.`);
    if (st.toast || st.toastExit) els += toastEl(st.toast || st.toastExit, scr.w / 2, scr.topbar + L.Margin, 0);
  } else {
    if (o.role === 'pass') {
      const left = scr.side + L.Margin, top = scr.topbar + L.Margin;
      els += el(`left:${px(left)};top:${px(top)};`, `<div data-hud="passenger readout" style="display:flex;align-items:center;gap:${T.Sec}px;height:${T.Pill}px;padding:0 ${T.Sec}px;border-radius:22px;border:2px solid ${EDGE};background:${glass(day)};white-space:nowrap"><span style="display:flex;gap:8px;align-items:baseline"><span class="meta">SPEED</span><span class="val">${num(st.speed, 'M/S')}</span></span><span style="display:flex;gap:8px;align-items:baseline"><span class="meta">HEIGHT</span><span class="val">${num(st.height, 'M')}</span></span></div>`);
      if (st.toast || st.toastExit) els += toastEl(st.toast || st.toastExit, (scr.thumb[2] + T.Spacing + Math.min(...scr.rail.map((d) => d[0])) - T.Spacing) / 2, top + T.Pill + T.Row, 0);
    } else els += phonePilot(scr, st, { day });
  }
  const notes = [];
  if (scr.thumb) notes.push('The dashed box at the lower left is the thumbstick area, live: the pilot steers with it.');
  notes.push(...geo);
  if (scr.touch) notes.push(o.role === 'pass' ? (exitOk(st) ? 'Jump and RUN shown: the car is low enough to step out.' : 'Jump and RUN hidden: the seat is locked up high.') : 'Jump and RUN hidden: BOOST stands where RUN was, UP and DOWN above it.');
  return { w: scr.w, h: scr.h, label: `${scr.name}: ${o.title || ''}`, els, note: `${scr.name}. ${notes.join(' ')}` };
};

const cellHtml = (c) => `<div class="cell" style="width:2148px"><div class="t">${c.title}</div><div class="note">${c.desc}</div><div class="frames">${c.frames.map((f) => `<div class="fr" style="width:${f.w}px"><div class="screen" data-frame="${f.label}" aria-label="${f.label}" style="width:${f.w}px;height:${f.h}px">${f.els}</div><div class="note" style="width:${f.w}px">${f.note}</div></div>`).join('')}</div></div>`;

// ================= BOARD 1: the pilot HUD =================
const cells = [];
const pair = (title, desc, st, o = {}) => cells.push({ title, desc, frames: [frame(SCR.desk, st, { ...o, title }), frame(SCR.phone, st, { ...o, title })] });
pair('1. HOVERING, HANDS OFF', 'The car holds its hover and bobs; speed reads 0. Nothing is pressed. One panel in the lift HUD slot on desktop; on the phone the readouts stand top left and the buttons clear of the thumbstick and the right menu column.', S.hover);
pair('2. CLIMBING', 'UP held: its key cap (E) or button lit; the state word CLIMB.', S.climb);
pair('3. BOOSTING', 'BOOST held (SHIFT, or the BOOST button where RUN stood): lit; speed roughly doubles.', S.boost);
pair('4. LOW ENOUGH TO EXIT', 'Within the short drop of the ground: EXIT is live (SECONDARY, at rest).', S.low);
pair('5. TOO HIGH TO EXIT', 'EXIT is Unavailable (20 percent); the seats stay locked.', S.high);
pair('6. EXIT PRESSED UP HIGH', 'A press on the unavailable EXIT answers with a toast, so the disabled state says why.', { ...S.high, toastExit: 'TOO HIGH' });
pair('7. AT A LIMIT', 'The car eases to a stop at the city edge or just above the tallest top; one toast line says TURN BACK, in the Toast slot under the top bar.', S.limit);
pair('8. LOCK ON', 'The pilot limited the seats to friends: LOCK reads LOCKED and is lit.', S.locked);
cells.push({ title: '9. GAMEPAD', desc: 'The house gamepad caps beside each action: RT climbs, LT descends, L3 boosts, B exits. The layout is the desktop panel. Left: climbing. Right: low enough to exit.',
  frames: [frame(SCR.desk, S.climb, { input: 'pad', title: 'gamepad climbing' }), frame(SCR.desk, { ...S.low }, { input: 'pad', title: 'gamepad low' })] });
pair('10. PASSENGER, AIRBORNE', 'A passenger sees no controls: the pilot, the readouts. On the phone the jump button and RUN are hidden while the seat is locked.', { ...S.high }, { role: 'pass' });
pair('11. PASSENGER, LOW', 'Low enough to step out: on the phone the jump button and RUN return; stepping out is the jump, as on the ride.', { ...S.low }, { role: 'pass' });
cells.push({ title: '12. WORST CASE: A 20-LETTER PILOT NAME AND THREE DIGITS', desc: 'Passenger panel with the longest Roblox name; nothing cuts and the panel keeps its width. Phone: the three-digit speed with the longest state word, DESCEND.',
  frames: [frame(SCR.desk, { ...S.high, speed: 128 }, { role: 'pass', pilot: 'Dragonfly_Hanwoo_99x', title: 'worst case' }), frame(SCR.phone, { word: 'DESCEND', speed: 128, height: 742, down: true }, { title: 'worst case' })] });
cells.push({ title: '13. SHORT DESKTOP 1280 X 600 AND SMALL PHONE 667 X 375', desc: 'The panel stands ScreenMargin under the chat; on the small phone the pill, the pair and the column still clear the thumbstick area and the right menu column, and the toast drops to the row under the pill.',
  frames: [frame(SCR.short, S.high, { title: 'short' }), frame(SCR.small, { ...S.limit, up: false }, { title: 'small' })] });

const pilotBoard = shell('Player sky car pilot HUD', 4456, `
<div style="display:flex;flex-direction:column;gap:8px"><div class="h1">THE PILOT HUD AND WHAT PASSENGERS SEE</div>
<div class="note" style="max-width:4300px">Brief 69 items 18, 20, 28, 30, 33, 34, 40 and the user's round 11 answers: keyboard E up, Q down, SHIFT boost, L lock, SPACE exit only when low; gamepad B exits. Every state at desktop 1280 x 720 (keyboard and mouse) and phone 844 x 390 (touch; safe insets: the topbar's 44 on top, 47 px sides, 21 px bottom). The panel stands in the lift HUD slot, the scheduled ride's own (docs/ui-spec/sky-car-hud): ScreenMargin in from the left, centred in the usable height, under the chat's box. Sample numbers (speed, height, the exit drop) stand for the build's own values.</div></div>
<div style="display:grid;grid-template-columns:repeat(2,2148px);column-gap:80px;row-gap:48px">${cells.map(cellHtml).join('\n')}</div>`);

export const out = { pilotBoard, SCR, T, btn, tag, rule, fact, keycap, pillTrack, glass, cellHtml, shell, el, P, px, r1, env, scene, frame, place, scaleOf, PILOT_H, PASS_H, infoIcon, BRASS, ROBUX, DANGER, LED, INK, S55, S20, EDGE };
export { pilotBoard, shell, cellHtml, SCR, T, btn, tag, rule, fact, keycap, pillTrack, glass, el, P, px, r1, env, scene, frame, place, scaleOf, PILOT_H, PASS_H, infoIcon, BRASS, ROBUX, DANGER, LED, INK, S55, S20, EDGE, cockpit, HERE };

writeFileSync(`${HERE}/Pilot.dc.html`, pilotBoard);
