// Expand a .dc.html board's sc-for templates, then render it to PNG and run DOM checks with headless Chrome.
// usage: node render.js <board.dc.html> <outdir>
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const [src, out] = process.argv.slice(2);
const name = path.basename(src, '.dc.html');
let h = fs.readFileSync(src, 'utf8');
const pm = h.match(/data-props='([^']*)'/);
const prev = JSON.parse(pm[1]).$preview;
const rv = h.match(/renderVals\(\)\s*\{\s*return\s*(\{[\s\S]*?\n\});/);
const vals = rv ? JSON.parse(rv[1]) : {};
h = h.replace(/<sc-for list="\{\{(\w+)\}\}" as="(\w+)"[^>]*>([\s\S]*?)<\/sc-for>/g, (m, list, as, body) =>
  (vals[list] || []).map(it => body.replace(/<sc-if value="\{\{(\w+)\.(\w+)\}\}"[^>]*>([\s\S]*?)<\/sc-if>/g, (m2, a, k, inner) => (a === as && it[k] && it[k] !== 'false') ? inner : '')
    .replace(new RegExp('\\{\\{' + as + '\\.(\\w+)\\}\\}', 'g'), (mm, k) => String(it[k]))).join(''));
h = h.replace(/<sc-if value="\{\{false\}\}"[^>]*>[\s\S]*?<\/sc-if>/g, '');
h = h.replace('<script src="./support.js"></script>', '');
h = h.replace(/<script type="text\/x-dc"[\s\S]*?<\/script>/, '');
h = h.replace(/<\/?x-dc>|<\/?helmet>/g, '');
const left = h.match(/\{\{[^}]*\}\}/g);
if (left) console.log(name, 'UNEXPANDED', [...new Set(left)].join(' '));
const check = `<script>
window.addEventListener('load', () => setTimeout(() => {
  const r = [];
  const all = [...document.querySelectorAll('body *')];
  for (const e of all) {
    const cs = getComputedStyle(e);
    const own = [...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim());
    if (own && (e.scrollWidth > e.clientWidth + 1) && cs.overflow !== 'visible') r.push('CLIP ' + e.textContent.trim().slice(0, 60) + ' ' + e.scrollWidth + '>' + e.clientWidth);
    if (own && cs.textOverflow === 'ellipsis' && e.scrollWidth > e.clientWidth) r.push('ELLIPSIS ' + e.textContent.trim().slice(0, 60));
    if (own && e.textContent.includes('\\u00b7')) r.push('MIDDOT ' + e.textContent.trim().slice(0, 60));
    if (own && parseFloat(cs.fontSize) < 12) r.push('SMALL ' + cs.fontSize + ' ' + e.textContent.trim().slice(0, 40));
  }
  const btns = [...document.querySelectorAll('button')].filter(b => b.offsetParent);
  const hs = {};
  for (const b of btns) { const k = Math.round(b.getBoundingClientRect().height); hs[k] = (hs[k] || 0) + 1; }
  r.push('BUTTON_HEIGHTS ' + JSON.stringify(hs));
  for (const b of btns) { const bb = b.getBoundingClientRect(); if (Math.round(bb.height) < 44) r.push('SHORT ' + Math.round(bb.height) + ' ' + b.textContent.trim().slice(0, 40)); }
  for (let i = 0; i < btns.length; i++) for (let j = i + 1; j < btns.length; j++) {
    const a = btns[i].getBoundingClientRect(), b = btns[j].getBoundingClientRect();
    if (btns[i].contains(btns[j]) || btns[j].contains(btns[i])) continue;
    const gx = Math.max(a.left, b.left) - Math.min(a.right, b.right), gy = Math.max(a.top, b.top) - Math.min(a.bottom, b.bottom);
    const gap = Math.max(gx, gy);
    if (gap < 4) r.push('NEAR ' + gap.toFixed(0) + ' [' + btns[i].textContent.trim().slice(0, 20) + '] [' + btns[j].textContent.trim().slice(0, 20) + ']');
  }
  const pre = document.createElement('pre'); pre.id = 'chk'; pre.textContent = r.join('\\n'); pre.style.display = 'none';
  document.body.appendChild(pre);
}, 300));
</script>`;
h = h.replace('</body>', check + '</body>');
fs.mkdirSync(out, { recursive: true });
const tmp = path.join(out, name + '.render.html');
fs.writeFileSync(tmp, h);
const base = [`--headless=new`, `--disable-gpu`, `--hide-scrollbars`, `--force-device-scale-factor=1`, `--window-size=${prev.width},${prev.height}`, `--virtual-time-budget=4000`];
execFileSync(CHROME, [...base, `--screenshot=${path.join(out, name + '.png')}`, 'file://' + tmp], { stdio: 'ignore' });
const dom = execFileSync(CHROME, [...base, '--dump-dom', 'file://' + tmp], { encoding: 'utf8', maxBuffer: 64 << 20 });
const m = dom.match(/<pre id="chk"[^>]*>([\s\S]*?)<\/pre>/);
console.log('== ' + name + ' ' + prev.width + 'x' + prev.height + '\n' + (m ? m[1].replace(/&gt;/g, '>').replace(/&amp;/g, '&') : 'NO CHECK OUTPUT'));
