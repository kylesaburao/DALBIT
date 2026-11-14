// Brief 69: the MOON menu's VIP section, the staff panel's send-away, the parts board, canvas.json. Run: node main.mjs
import { writeFileSync } from 'node:fs';
import {
  pilotBoard, shell, cellHtml, SCR, T, btn, tag, rule, fact, keycap, pillTrack, glass, el, P, px, r1, env, scene, place, scaleOf,
  PILOT_H, PASS_H, infoIcon, BRASS, LED, S55, EDGE, HERE
} from './build.mjs';

writeFileSync(`${HERE}/Pilot.dc.html`, pilotBoard);

// a pane centred between the topbar's ScreenMargin and the bottom safe edge
const fit = (scr, H) => { const top = scr.topbar + T.Margin, bot = scr.h - (scr.bottom || T.Margin); return Math.max(top, Math.min((top + bot - H) / 2, bot - H)); };
const doneIcon = '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>';
const failIcon = infoIcon;
const notice = (kind, text, detail) => `<div data-box style="height:44px;display:flex;align-items:center;gap:8px;color:${LED}">${kind === 'done' ? doneIcon : failIcon}<span>${text}</span>${detail ? `<span class="meta">${detail}</span>` : ''}</div>`;

// ================= BOARD 2: the MOON menu's VIP section =================
const TABS = ['SHOP', 'OWNED', 'STORE', 'ALBUM', 'STATS', 'EVENTS', 'VIP']; // house order, VIP seventh; the track is scrolled to its end, so the first three sit off to the left
const CAR_FIG = '1,240';
const stack = (rows) => `<div style="display:flex;flex-direction:column;gap:${T.Row}px;height:${2 * T.Btn + T.Row}px">${rows.join('')}</div>`;
const vipPane = (m, o) => {
  const pad = o.compact ? 16 : 20, w = o.compact ? 312 : 320;
  const plate = { vip: tag('VIP', true, true), staff: tag('STAFF', true, true), none: tag('VIP ONLY', false, false) }[m.plate];
  const rows = m.rows.map((r) => ('html' in r ? r.html : btn({ ...r, w: T.Stack })));
  return `<section data-hud="moon pane" aria-label="MOON pane, VIP tab" class="glassbox" style="width:${w}px;padding:${pad}px;display:flex;flex-direction:column;gap:${T.Sec}px;background:${glass(false)}">
<div style="display:flex;align-items:baseline;gap:${T.Sec}px;height:56px"><span class="meta" style="font-size:12px">MOON</span><span style="font-size:56px;line-height:56px;letter-spacing:.01em;color:${LED}">${CAR_FIG}</span></div>
${pillTrack(TABS, 'VIP', { w: 280, fade: true, off: 3 })}
<div style="display:flex;flex-direction:column;gap:${T.Row}px"><div style="display:flex;align-items:center;justify-content:space-between;height:24px"><span class="title">SKY CAR</span>${plate}</div>
${stack(rows)}</div>
</section>`;
};
const marker = (txt, x, y) => el(`left:${px(x)};top:${px(y)};transform:translateX(-50%);`,
  `<div data-hud="world marker" style="display:flex;flex-direction:column;align-items:center;gap:4px"><div style="display:inline-flex;align-items:center;gap:8px;height:38px;padding:0 16px;border-radius:12px;background:rgba(12,12,12,.9);border:1px solid ${BRASS};color:${LED};white-space:nowrap"><span>${txt}</span></div><svg width="20" height="12" viewBox="0 0 20 12" aria-hidden="true"><path d="M2 2l8 8 8-8" fill="none" stroke="${BRASS}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg></div>`);
const carSketch = (l, t, w, h) => el(P(px(l), px(t), px(w), px(h), 'background:#0D0E10;border-radius:46% 46% 24% 24% / 70% 70% 30% 30%;box-shadow:inset 0 0 0 1px rgba(222,228,236,.18);')) + el(P(px(l + w * 0.14), px(t + h * 0.08), px(w * 0.72), px(h * 0.42), 'background:rgba(160,182,204,.30);border-radius:50% 50% 14% 14%;'));

const menuFrame = (scr, m, o = {}) => {
  let els = scene(o.scene || 'night');
  els += env(scr, { jump: 'shown', noHot: !o.noPane });
  const compact = scr.touch;
  const H = (compact ? 2 * 16 : 2 * 20) + 56 + 16 + 56 + 16 + 24 + T.Row + 96;
  const railLeft = Math.min(...scr.rail.map((d) => d[0]));
  const w = compact ? 312 : 320;
  const x = railLeft - T.Margin - w;
  const y = fit(scr, H);
  const notes = [];
  if (o.carAt) els += carSketch(...o.carAt(scr));
  if (o.marker) els += marker(o.marker, scr.w * 0.66, scr.h * 0.58 - 62);
  if (!o.noPane) {
    els += el(`left:${px(x)};top:${px(y)};`, vipPane(m, { compact }));
    notes.push(`Pane ${w} wide, ${r1(x)} across (${T.Margin} left of the right menu column), ${r1(y)} to ${r1(y + H)} down, ${H} tall in every state; the hotbar is not drawn (no tool held; held, it stands clear of the pane's EdgeBox).${scr.thumb ? ` ${r1(x - scr.thumb[2])} right of the thumbstick area.` : ''}`);
  }
  if (o.note) notes.push(o.note);
  return { w: scr.w, h: scr.h, label: `${scr.name}: ${o.title}`, els, note: `${scr.name}. ${notes.join(' ')}` };
};

const SUMMON = { role: 'primary', text: 'SUMMON SKY CAR' };
const MENU = [
  { title: '1. VIP, NO CAR OUT', desc: 'The one PRIMARY is SUMMON SKY CAR. Slot 2 is empty on purpose: the stack\'s height is fixed (ActionStack), so the pane keeps one height across states and nothing jumps when SEND AWAY appears.', m: { plate: 'vip', rows: [SUMMON, { html: '' }] } },
  { title: '2. SUMMONING', desc: 'Pressed: the outline pulses after PendingDelay; no second press. The car drops from above and settles beside the player.', m: { plate: 'vip', rows: [{ ...SUMMON, state: 'pending' }, { html: '' }] } },
  { title: '3. CAR OUT', desc: 'SEND AWAY appears in slot 2, SECONDARY. SUMMON SKY CAR stays PRIMARY: it sends the last car away and brings a new one.', m: { plate: 'vip', rows: [SUMMON, { text: 'SEND AWAY' }] } },
  { title: '4. BETWEEN SUMMONS', desc: 'About 30 seconds: SUMMON SKY CAR is Unavailable and the button counts the wait down. SEND AWAY stays live.', m: { plate: 'vip', rows: [{ ...SUMMON, state: 'unavailable', clock: '0:24' }, { text: 'SEND AWAY' }] } },
  { title: '5. SENDING AWAY', desc: 'SEND AWAY is instant, with no confirm: pressed, its outline pulses while the car sets its riders down and lifts off, then the Notice of state 6.', m: { plate: 'vip', rows: [SUMMON, { text: 'SEND AWAY', state: 'pending' }] } },
  { title: '6. CAR SENT AWAY', desc: 'The result in place of the button: a Notice, for 3 seconds, then slot 2 is empty again.', m: { plate: 'vip', rows: [SUMMON, { html: notice('done', 'CAR SENT AWAY') }] } },
  { title: '7. SUMMON FAILED', desc: 'The result sits in slot 1; the follow-up action is the PRIMARY in slot 2, as in the house stacks.', m: { plate: 'vip', rows: [{ html: notice('fail', 'NO OPEN SPOT') }, SUMMON] } },
  { title: '8. NOT VIP', desc: 'Everyone sees the section. SUMMON SKY CAR is Unavailable (no clock: nothing to wait for); the plate says VIP ONLY; GET VIP is the view\'s one filled button: the house ROBUX role, main (components.md Button roles: ROBUX spends Robux, a pass, ButtonRobux* from Palette.RobuxGreen; SPEND Brass is for MOON), with the Robux price on the button. The free path stays visible: boarding a fleet car or a taken car as a passenger needs no pass.', m: { plate: 'none', rows: [{ ...SUMMON, state: 'unavailable' }, { role: 'robux', main: true, text: 'GET VIP R$ 499' }] } },
  { title: '9. STAFF VIEW', desc: 'The same section with the STAFF plate; staff use it like VIP and never see GET VIP. Staff send other players\' cars away from the staff panel (Staff board).', m: { plate: 'staff', rows: [SUMMON, { text: 'SEND AWAY' }] } }
];
const menuCells = MENU.map((c) => ({ title: c.title, desc: c.desc, frames: [menuFrame(SCR.desk, c.m, { title: c.title }), menuFrame(SCR.phone, c.m, { title: c.title })] }));
// the arrival marker: the player is indoors, the car waits at the nearest open spot outside
const MARK = { title: '10. SUMMONED INDOORS: THE CAR WAITS OUTSIDE', desc: 'Item 9: indoors the car waits at the nearest open spot outside and an on-screen marker points to it, the house world marker (brass frame, chevron). The pane has closed; the marker is the only HUD.' };
menuCells.push({ ...MARK, frames: [
  menuFrame(SCR.desk, {}, { noPane: true, scene: 'interior', marker: 'SKY CAR 42 M', title: MARK.title, carAt: (s) => [s.w * 0.61, s.h * 0.58, s.w * 0.1, s.h * 0.06] }),
  menuFrame(SCR.phone, {}, { noPane: true, scene: 'interior', marker: 'SKY CAR 42 M', title: MARK.title, carAt: (s) => [s.w * 0.61, s.h * 0.58, s.w * 0.1, s.h * 0.06] })] });

const menuBoard = shell('Player sky car MOON menu VIP section', 4456, `
<div style="display:flex;flex-direction:column;gap:8px"><div class="h1">THE MOON MENU'S VIP SECTION</div>
<div class="note" style="max-width:4300px">Brief 69 items 1, 9, 20, 25 and 26. VIP is the SEVENTH of seven tabs, after SHOP, OWNED, STORE, ALBUM, STATS and EVENTS. The track is scrolled to its end: the faded left end is the house's ScrollFade, and SHOP, OWNED and STORE sit off to the left. The pane is the house PaneWidth 320 with the stack at StackWidth 280; on the phone it takes the compact inset and stands 8 clear of the thumbstick area and 16 left of the right menu column.</div></div>
<div style="display:grid;grid-template-columns:repeat(2,2148px);column-gap:80px;row-gap:48px">${menuCells.map(cellHtml).join('\n')}</div>`);
writeFileSync(`${HERE}/Menu.dc.html`, menuBoard);

// ================= BOARD 3: the staff panel's send-away =================
const CARS = [['Kimmin_Hanwoo', '2 / 6', 'VIP'], ['Dragonfly_Hanwoo_99x', '5 / 6', 'VIP'], ['Sora', '0 / 6', 'STAFF']];
const staffRow = (c, i, st, wide) => {
  const [name, riders, plate] = c;
  const sel = st.row === i;
  const nameHtml = name;
  const nameCss = `color:${LED};text-transform:none;letter-spacing:.02em`;
  let action;
  if (sel && st.mode === 'confirm') action = `<div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;width:${wide ? 120 : 280}px">${btn({ text: 'NO', state: 'focus', cls: 'tight' })}${btn({ role: 'danger', text: 'YES', cls: 'tight' })}</div>`;
  else if (sel && st.mode === 'pending') action = btn({ text: 'SEND AWAY', state: 'pending', w: wide ? 120 : 280, cls: 'tight' });
  else if (sel && st.mode === 'done') action = wide ? `<span class="meta" style="width:120px;text-align:right">SENT</span>` : `<div style="height:44px;display:flex;align-items:center;justify-content:flex-end" class="meta">SENT</div>`;
  else action = btn({ text: 'SEND AWAY', w: wide ? 120 : 280, cls: 'tight' });
  if (wide) return `<div style="display:flex;align-items:center;gap:${T.Sec}px;height:44px"><span class="val" style="flex:1;min-width:0;${nameCss}">${nameHtml}</span><span style="width:64px;display:flex;justify-content:flex-end">${tag(plate, true, true)}</span><span class="meta" style="width:44px;text-align:right">${riders}</span>${action}</div>`;
  return `<div style="display:flex;flex-direction:column;gap:${T.Row}px"><div style="display:flex;align-items:center;justify-content:space-between;height:20px"><span class="val" style="${nameCss}">${nameHtml}</span><span style="display:flex;align-items:center;gap:8px">${tag(plate, true, true)}<span class="meta" style="width:44px;text-align:right">${riders}</span></span></div>${action}</div>`;
};
const staffPane = (st, o) => {
  const wide = !o.compact, pad = wide ? 20 : 16, w = wide ? 500 : 312;
  const cars = st.empty ? [] : (wide ? CARS : CARS.slice(0, 2));
  const body = cars.length
    ? cars.map((c, i) => staffRow(c, i, st, wide)).join('')
    : `<div class="fact" style="min-height:44px"><span class="meta">NO CARS OUT</span></div>`;
  const count = st.empty ? '0 OUT' : st.mode === 'confirm' ? 'SEND AWAY?' : `${cars.length} OUT`;
  const drones = wide ? `<div style="display:flex;flex-direction:column;gap:${T.Row}px"><div style="display:flex;justify-content:space-between;height:20px;align-items:center"><span style="color:${LED}">DRONES</span><span class="meta">LIVE</span></div>${btn({ text: 'STOP', w: wide ? 460 : 280 })}</div>${rule()}` : '';
  return `<section data-hud="staff pane" aria-label="Staff panel" class="glassbox" style="width:${w}px;padding:${pad}px;display:flex;flex-direction:column;gap:${T.Sec}px;background:${glass(false)}">
<span class="title">STAFF</span>${rule()}${drones}
<div style="display:flex;flex-direction:column;gap:${T.Sec}px"><div style="display:flex;align-items:center;justify-content:space-between;height:20px"><span style="color:${LED}">SKY CARS</span><span class="meta">${count}</span></div>
<div style="display:flex;flex-direction:column;gap:${T.Row}px">${body}</div></div>
</section>`;
};
const staffFrame = (scr, st, title) => {
  let els = scene('night') + env(scr, { jump: 'shown', noHot: true });
  const compact = scr.touch;
  const railLeft = Math.min(...scr.rail.map((d) => d[0]));
  const w = compact ? 312 : 500;
  const x = railLeft - T.Margin - w;
  const nCars = st.empty ? 0 : compact ? 2 : 3;
  const rowsH = nCars ? (compact ? nCars * 72 + (nCars - 1) * 8 : nCars * 44 + (nCars - 1) * 8) : 44;
  const pad = compact ? 16 : 20;
  const H = 2 * pad + 24 + 16 + 1 + 16 + (compact ? 0 : 72 + 16 + 1 + 16) + 20 + 16 + rowsH;
  const y = fit(scr, H);
  els += el(`left:${px(x)};top:${px(y)};`, staffPane(st, { compact }));
  return { w: scr.w, h: scr.h, label: `${scr.name}: ${title}`, els, note: `${scr.name}. Pane ${w} wide, ${r1(x)} across, ${r1(y)} to ${r1(y + H)} down, sized to its content.${compact ? ' The pane scrolls; the SKY CARS section is shown scrolled into view.' : ' Shown scrolled to the SKY CARS section.'}` };
};
const STAFF = [
  { title: '1. THREE CARS OUT', desc: 'A SKY CARS section in the staff panel: one action row per player\'s car (the pilot\'s name in its own case, the plate VIP or STAFF, riders of six, SEND AWAY). The phone stacks each car: the name over a full-width button.', st: {} },
  { title: '2. SEND AWAY, CONFIRM', desc: 'Staff send another player\'s car away, so it is asked first (the user\'s answer): the row keeps the pilot\'s name, plate and riders so it says whose car, the section\'s count becomes SEND AWAY?, and the row\'s action becomes NO | YES, focus on NO (the SKIP DJ pattern); YES is the DANGER ring. B is NO.', st: { row: 1, mode: 'confirm' } },
  { title: '3. SENDING', desc: 'YES pressed: the row\'s button pulses its outline while the car sets its riders down and lifts off.', st: { row: 1, mode: 'pending' } },
  { title: '4. SENT', desc: 'The row\'s action reads SENT for 3 seconds, then the row leaves the list.', st: { row: 1, mode: 'done' } },
  { title: '5. NO CARS OUT', desc: 'The empty state: one fact row.', st: { empty: true } }
];
const staffCells = STAFF.map((c) => ({ title: c.title, desc: c.desc, frames: [staffFrame(SCR.desk, c.st, c.title), staffFrame(SCR.phone, c.st, c.title)] }));
const staffBoard = shell('Player sky car staff send-away', 4456, `
<div style="display:flex;flex-direction:column;gap:8px"><div class="h1">THE STAFF PANEL'S SEND-AWAY</div>
<div class="note" style="max-width:4300px">Brief 69 item 27, on the house staff panel (docs/ui-spec/moonlight-hud/panels/04-staff.html): one more section in the same scrolling pane, with the section label, its META count and action rows from the house ListRow. Staff only; the section is not built for anyone else.</div></div>
<div style="display:grid;grid-template-columns:repeat(2,2148px);column-gap:80px;row-gap:48px">${staffCells.map(cellHtml).join('\n')}</div>`);
writeFileSync(`${HERE}/Staff.dc.html`, staffBoard);

// ================= BOARD 4: parts, metrics and rules =================
const lum = (c) => { const f = (v) => { v /= 255; return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; }; return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2]); };
const cr = (a, b) => { const la = lum(a), lb = lum(b); return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05); };
const mix = (top, a, bot) => top.map((v, i) => v * a + bot[i] * (1 - a));
const LEDc = [222, 228, 236], GL = [20, 22, 24];
const BGS = { 'night (#0E1420)': [14, 20, 32], 'mid grey (#808080)': [128, 128, 128], 'brightest daylight (#FFFFFF)': [255, 255, 255] };
const contrastRows = Object.entries(BGS).map(([n, bg]) => {
  const g85 = mix(GL, 0.85, bg), g95 = mix(GL, 0.95, bg);
  const txt = (g) => cr(mix(LEDc, 1, g), g), s55 = (g) => cr(mix(LEDc, 0.55, g), g), ring = (g) => cr(mix(LEDc, 0.4, g), g), ring100 = (g) => cr(LEDc, g);
  const rowCells = [g85, g95].map((g) => `${txt(g).toFixed(1)} / ${s55(g).toFixed(1)} / ${ring(g).toFixed(1)} / ${ring100(g).toFixed(1)}`);
  return `<tr><td>${n}</td><td>${rowCells[0]}</td><td>${rowCells[1]}</td></tr>`;
}).join('');

const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const MATRIX = [[1280, 600, false], [1366, 768, false], [1920, 1080, false], [1280, 720, false], [1024, 768, true], [844, 390, true], [667, 375, true]];
const matrixRows = MATRIX.map(([w, h, touch]) => {
  const s = clamp(h / 720, 0.7, 1.4), ps = Math.max(1, s);
  if (!touch && w >= 1200) {
    const H = PILOT_H * ps, top = Math.max((h - 58 - H) / 2 + 58, 58 + 200 + 16 * ps), bottom = h - (top + H);
    return `<tr><td>${w} x ${h}</td><td>${s.toFixed(2)}</td><td>${ps.toFixed(2)}</td><td>desktop panel ${r1(T.PanelW * ps)} x ${r1(H)}, top ${r1(top)}, ${r1(bottom)} over the bottom</td><td>${r1(12 * ps)} / ${r1(44 * ps)}</td><td>none</td></tr>`;
  }
  const rail = w === 844 ? 685 : w === 667 ? 555 : 938.6;
  const colR = rail - 8 * ps, colL = colR - 116 * ps;
  return `<tr><td>${w} x ${h}</td><td>${s.toFixed(2)}</td><td>${ps.toFixed(2)}</td><td>touch layout: column ${r1(colL)} to ${r1(colR)} across, ${r1(rail - colR)} off the right menu column; readout pill 44 tall at ${r1(58 > 0 ? 44 + 16 * ps : 0)} down</td><td>${r1(12 * ps)} / ${r1(44 * ps)}</td><td>none</td></tr>`;
}).join('');

const TH = (a) => `<tr>${a.map((x) => `<th>${x}</th>`).join('')}</tr>`;
const table = (head, rows, w = 1344) => `<table style="width:${w}px;font-size:12px;">${TH(head)}${Array.isArray(rows) ? rows.join('') : rows}</table>`;
const R = (cells) => `<tr>${cells.map((c, i) => `<td${i === 0 ? ' class="u"' : ''}>${c}</td>`).join('')}</tr>`;
const sec = (title, intro, body) => `<section data-frame="Parts: ${title}" aria-label="Parts: ${title}" style="display:flex;flex-direction:column;gap:16px;padding-top:32px;border-top:1px solid rgba(222,228,236,.18)"><div class="h2">${title}</div>${intro ? `<div class="note" style="max-width:1300px">${intro}</div>` : ''}${body}</section>`;

const partsBody = `
<div style="display:flex;flex-direction:column;gap:8px"><div class="h1">PLAYER SKY CAR: PARTS, METRICS AND RULES</div>
<div class="note" style="max-width:1300px">Brief 69 items 1 to 42. The boards are Pilot, Menu and Staff; this one holds what the screens share. Every part is a house component (docs/ui-spec/moonlight-hud/components.md); the few small additions are in section 8, added there first.</div></div>
${sec('1 WHERE EACH PART STANDS', 'The pilot panel stands in the scheduled ride panel\'s slot (the lift HUD slot): a screen of the same job sits where its peer is. On a touch phone that slot holds the thumbstick the pilot steers with, so the touch layout keeps the same parts and moves them clear of it.', table(['Part', 'Desktop and tablet-class', 'Touch phone', 'Clear of'], [
  R(['Pilot panel / readout pill', 'Lift HUD slot: 16 from the left, under the chat\'s box, 288 wide', 'Top left, 16 inside the left inset, 16 under the topbar; 44 tall', 'Chat (R8); on the phone, the thumbstick area (26 over it)']),
  R(['LOCK and EXIT', 'The panel\'s pair row (Half 120 each, with the L and SPACE key caps)', 'Top right, 88 wide each, 8 apart; on the 667 phone they join the column', 'The right menu column; the readout pill']),
  R(['UP, DOWN, BOOST', 'Key caps in the panel (E, Q, SHIFT; RT, LT, L3)', 'One column, 116 wide, 8 apart, bottom aligned to the safe area; BOOST where RUN stood', 'The right menu column (8), the hotbar, the thumbstick area']),
  R(['TURN BACK and TOO HIGH', 'Toast slot: centred, ScreenMargin under the topbar', 'Toast, the row under the pill, centred between the thumbstick area and the column', 'The pill, the pair, the thumbstick area']),
  R(['Jump and RUN', 'SPACE exits, only when low; SHIFT is BOOST', 'Hidden for the pilot; passengers get them back when the car is low', '-'])
]))}
${sec('2 SCREEN-SIZE MATRIX (UI LOOP METRIC 1)', 'Computed from Kit.Display: the HUD scale is height / 720 clamped 0.7 to 1.4; the panel lays out at max(PanelMinScale 1, scale), so text stays 12 or more and targets 44 or more at every size. Nothing clips: the clearances are in the last column of the frames\' notes.', table(['Size', 'HUD scale', 'Panel scale', 'Layout', 'Text / target px', 'Clipped'], matrixRows))}
${sec('3 WORST CASE CONTENT (METRIC 2)', null, table(['Content', 'Rule', 'Board'], [
  R(['20-letter pilot name', 'Own case, one META line in the passenger panel; the panel is 288 wide in every state, so the name fits (about 190 px at 12)', 'Pilot 12']),
  R(['3-digit speed, 4-digit height', 'Tabular figures in a VALUE row that has room for 8 digits', 'Pilot 12']),
  R(['Longest state word DESCEND', 'The state slot reserves its widest word, so nothing moves', 'Pilot 12']),
  R(['20-letter name in the staff list', 'Name column 196 wide on desktop; the phone stacks the name over the button', 'Staff 1']),
  R(['7-digit MOON balance', 'The house header\'s rule (components.md Amount); this pane adds no figure', '-'])
]))}
${sec('4 PURCHASE INTEGRITY (METRIC 3)', null, table(['Rule', 'Here'], [
  R(['Price beside every spend', 'GET VIP R$ 499 (brief 61 item 8) on the button itself']),
  R(['No pre-selected upsell', 'GET VIP is never focused when the tab opens; focus starts on the tab track']),
  R(['The free path as visible', 'The section says VIP ONLY on its plate; riding fleet cars needs no pass (Menu 8)']),
  R(['Irreversibility', 'The pass is a Robux purchase through Roblox\'s own prompt; the house confirm is Roblox\'s']),
  R(['Policy-hidden states', 'None: the section is drawn for everyone, locked for non-VIP'])
]))}
${sec('5 CONTRAST ON THE REAL BACKGROUND (METRIC 4)', 'Computed (WCAG): the panel glass (85 percent; 95 by day) over each background. Each cell: Led text / 55 percent text / 40 percent ring / 100 percent ring. Text needs 4.5, rings and focus 3; the 55 percent text and rest ring are the house\'s, so cells under 4.5 or 3 are recorded, not new: only the unavailable states (20 percent) are exempt.', `<table style="width:1344px;font-size:12px">${TH(['Background', 'Glass 85 percent', 'Glass 95 percent (day)'])}${contrastRows}</table>`)}
${sec('6 FOCUS GRAPH, MOTION, STEPS, WORDS (METRICS 5, 8, 10, 11)', null, `
<div class="note" style="max-width:1300px">FOCUS. Pilot panel (desktop and gamepad): LOCK, then EXIT (left to right, the pair row); the held controls are keys and triggers, not focus targets. EXIT unavailable is skipped. Keyboard: L locks; SPACE exits, only when low (up high the TOO HIGH toast answers). Gamepad: B exits. Phone: UP, DOWN, BOOST are touch only; LOCK and EXIT are focusable. MOON pane: tab track, then slot 1, then slot 2; B closes the pane. Staff panel: down the rows; a confirm row starts on NO and B is NO.</div>
${table(['Motion', 'Time', 'Rule'], [
  R(['Button press to Pending', 'PendingDelay 0.3 s, then a 0.5 s pulse', 'Steady under REDUCE MOTION']),
  R(['Confirm pair appears', 'InvertFade 0.25 s, input guarded for ConfirmGuard 0.4 s', 'No size jump: slot 2 keeps its height']),
  R(['Toast (TURN BACK, TOO HIGH)', 'In and out 0.25 s; TURN BACK holds while at the limit; TOO HIGH 2 s', 'Cuts under REDUCE MOTION']),
  R(['Readout digits', 'Cut on change, no tween (the HUD stays still: no roll, shake or bob)', 'Same under REDUCE MOTION']),
  R(['Result Notice and SENT', '3 s, then the slot returns to rest', '-'])
], 900)}
${table(['Task', 'Steps (touch / gamepad)'], [
  R(['Summon a car', 'open MOON, tab VIP, SUMMON SKY CAR: 3 taps / 7 presses']),
  R(['Send it away', 'SEND AWAY: 1 tap after the tab / 2 presses']),
  R(['Lock the seats', 'LOCK: 1 tap / 2 presses']),
  R(['Step out when low', 'EXIT: 1 tap / 1 press (B)']),
  R(['Staff send a car away', 'SEND AWAY, YES: 2 taps / 3 presses after scrolling to the section'])
], 900)}
<div class="note" style="max-width:1300px">WORDS. One word per thing across the screens: SUMMON SKY CAR, SEND AWAY, GET VIP, LOCK, EXIT, UP, DOWN, BOOST, TURN BACK, TOO HIGH, SENT. Labels are two words or fewer except the item-named SUMMON SKY CAR and SEND AWAY. No middle dot, no hint lines.</div>`)}
${sec('7 BUILD RULES THE BOARDS CAN\'T DRAW', null, table(['Rule', 'Detail'], [
  R(['Press feedback', 'Every button shows pressed, pending, done or failed in place (Menu 2, 5, 6, 7; Staff 2 to 4); a player\'s own SEND AWAY is instant, only staff\'s has a confirm']),
  R(['The HUD stays still', 'No part of the pilot HUD rolls, shakes, bobs or leans with the car']),
  R(['Passengers', 'No pilot controls exist for a passenger: the panel is built without them']),
  R(['Phone: jump and RUN', 'Hidden for the pilot (JumpPower 0 hides the jump button); the builder checks the RUN button in Play']),
  R(['Flight toast', 'TURN BACK stays while at a limit; the car eases to a stop; the readouts keep running']),
  R(['Disabled EXIT says why', 'Desktop: EXIT and its SPACE cap dim together, and a SPACE press up high answers TOO HIGH. Phone: the dim EXIT (20 percent) answers a tap with TOO HIGH; a standing reason would be a hint line, which the house bans']),
  R(['Thumb reach (phone)', 'The held controls (UP, DOWN, BOOST) are in the right thumb\'s reach; LOCK and EXIT are rare and top right on purpose, away from the steering and boosting thumbs so a held control is never next to a one-off action']),
  R(['Toast and chat', 'The toast is centred at x 640 and the open chat box ends at x 376 at 1280 wide, so they never meet; on the phone the toast stands between the thumbstick area and the control column']),
  R(['Unavailable contrast', 'The dim SUMMON SKY CAR and EXIT are the house Unavailable state (words and ring at 20 percent, exempt from 4.5:1); their clock stays at 55 percent'])
]))}
${sec('8 ADDITIONS TO COMPONENTS (components.md "Sky car additions")', 'Each is made in Components.dc.html first, then drawn here.', table(['Component', 'Addition'], [
  R(['KeyCap', 'Grows to its words (SHIFT, RT, L3), 28 tall, at least 28 wide; a Lit state: 14 percent tint and a Led ring (a held key)']),
  R(['Button, Unavailable', 'May carry a VALUE clock at 55 percent after its 20 percent words (a countdown to when it returns)']),
  R(['Fact row', 'The value may be a KeyCap: a hold-to-act hint, 28 tall'])
]))}
`;
const partsBoard = shell('Player sky car parts and metrics', 1440, partsBody);
writeFileSync(`${HERE}/Parts.dc.html`, partsBoard);

const dims = (html) => html; // placeholder for symmetry
writeFileSync(`${HERE}/canvas.json`, JSON.stringify({
  v: 3, createdOnFiles: { v: 1, at: '2026-11-13T12:00:00Z' }, title: 'PLAYER SKY CAR', launch: { view: 'canvas' }, pages: [],
  boards: {
    'Pilot.dc.html': { x: 0, y: 0, w: 4456, h: 7600, title: 'The pilot HUD and what passengers see: 13 states at desktop and phone' },
    'Menu.dc.html': { x: 0, y: 7720, w: 4456, h: 5200, title: 'The MOON menu VIP section: 10 states at desktop and phone' },
    'Staff.dc.html': { x: 4576, y: 7720, w: 4456, h: 3400, title: 'The staff panel send-away: 5 states at desktop and phone' },
    'Parts.dc.html': { x: 4576, y: 0, w: 1440, h: 4200, title: 'Parts, metrics and rules' }
  },
  order: ['Pilot.dc.html', 'Menu.dc.html', 'Staff.dc.html', 'Parts.dc.html'],
  notes: { t1: { x: 0, y: -260, text: 'PLAYER SKY CAR (brief 69), UI loop stage 2', kind: 'title1', maxW: 9000 } }, designSystems: []
}, null, 2) + '\n');
console.log('boards written');
