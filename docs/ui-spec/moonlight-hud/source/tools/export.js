// Build-environment tool. Paths point at the working folders used while designing; edit ROOT/PKG to rerun elsewhere.
// Export: standalone HTML per tile, 2x screenshots, and a JSON inventory of every visible element.
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const ROOT = '/mnt/user-data/outputs/artifacts/5d0120a2-1461-492e-864d-7cffeb0ab38b';
const PKG = process.argv[2];
const TILES = [
  ['Main', '01-hero'], ['Column', '02-right-edge-column'], ['Settings', '03-settings'], ['Staff', '04-staff'],
  ['Dance', '05-dance'], ['Emote', '06-emote'], ['MoonShop', '07-moon-shop'], ['MoonInfo', '08-moon-album-stats-events'],
  ['Menu', '09-menu'], ['Orders', '10-your-orders'], ['Send', '11-send'], ['Tablet', '12-tablet-and-place'],
  ['Party', '13-party-and-desk'], ['Lift', '14-lift'], ['Photo', '15-photo'], ['Banner', '16-banner-and-toast'],
  ['Tipsy', '17-tipsy-edge'], ['Loading', '18-loading'],
];
const css = fs.readFileSync(ROOT + '/assets/moonlight.css', 'utf8');
const b64 = f => 'data:image/svg+xml;base64,' + fs.readFileSync(ROOT + '/assets/' + f).toString('base64');
const SCENE = b64('scene.svg'), CAB = b64('liftcab.svg');
const FONTS = 'https://fonts.googleapis.com/css2?family=Montserrat:wght@500;600&family=Noto+Sans+KR:wght@500;700&display=swap';
for (const d of ['panels', 'screenshots', 'data/inventory']) fs.mkdirSync(path.join(PKG, d), { recursive: true });

function standalone(src, title) {
  const body = src.match(/<x-dc>([\s\S]*?)<\/x-dc>/)[1]
    .replace(/<helmet>[\s\S]*?<\/helmet>/, '')
    .replace(/\/_blob\/2d9046cc4cee50649ae8d73ed1957d1a/g, SCENE)
    .replace(/\/_blob\/79a97312d846945bff54c727d1df1e0c/g, CAB);
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>${title} | 달빛 MOONLIGHT HUD</title>
<!-- Montserrat and Noto Sans KR load from Google Fonts when online; offline the stack falls back to system sans. -->
<link href="${FONTS}" rel="stylesheet">
<style>
body{margin:0;background:#050506;display:flex;justify-content:center;padding:32px}
${css}
</style>
</head>
<body>
${body.trim()}
</body>
</html>
`;
}

(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ deviceScaleFactor: 2, viewport: { width: 2000, height: 1200 } });
  const shots = {};
  for (const [file, slug] of TILES) {
    const src = fs.readFileSync(`${ROOT}/project/${file}.dc.html`, 'utf8');
    const title = (src.match(/<title>([^<]*)<\/title>/) || [])[1] || file;
    const html = standalone(src, title);
    fs.writeFileSync(path.join(PKG, 'panels', slug + '.html'), html);
    // render locally with the stand-in font (no network here)
    const local = html.replace(/<link href="https:\/\/fonts[^>]+>/, '')
      .replace('</style>', `.dk{font-family:'DejaVu Sans','Noto Sans CJK KR',sans-serif!important}.ko{font-family:'Noto Sans CJK KR'!important}</style>`);
    const tmp = `${process.env.RENDER_OUT || require('os').tmpdir() + '/render-out'}/export-${slug}.html`;
    fs.mkdirSync(path.dirname(tmp), { recursive: true });
    fs.writeFileSync(tmp, local);
    await p.goto('file://' + tmp);
    await p.waitForTimeout(200);
    const tile = await p.$('.tile');
    const png = path.join(PKG, 'screenshots', slug + '.png');
    await tile.screenshot({ path: png });
    shots[slug] = png;
    const inv = await p.evaluate(() => {
      const tile = document.querySelector('.tile'); const T = tile.getBoundingClientRect();
      const R = e => { const r = e.getBoundingClientRect(); return { x: Math.round(r.left - T.left), y: Math.round(r.top - T.top), w: Math.round(r.width), h: Math.round(r.height) }; };
      const txt = e => { const w = document.createTreeWalker(e, NodeFilter.SHOW_TEXT); const out = []; let n; while ((n = w.nextNode())) { const v = n.textContent.trim(); if (v && vis(n.parentElement)) out.push(v); } return out.join(' '); };
      const CONTAINERS = ['panel', 'plate', 'tab-track', 'listbox', 'highlighted-row'];
      const summary = e => { const w = document.createTreeWalker(e, NodeFilter.SHOW_TEXT); const out = []; let n; while ((n = w.nextNode()) && out.length < 4) { const v = n.textContent.trim(); if (v && vis(n.parentElement)) out.push(v); } return out.join(' / ') + ' …'; };
      const vis = e => { for (let x = e; x && x !== document.body; x = x.parentElement) { const s = getComputedStyle(x); if (s.display === 'none' || s.opacity === '0') return false; } return true; };
      const kind = e => {
        const c = e.classList;
        if (c.contains('panel')) return 'panel';
        if (c.contains('plate')) return 'plate';
        if (c.contains('tabs')) return 'tab-track';
        if (c.contains('tab')) return 'tab';
        if (c.contains('listbox')) return 'listbox';
        if (c.contains('opt')) return 'list-option';
        if (c.contains('stepper')) return 'stepper';
        if (c.contains('disc')) return 'disc';
        if (c.contains('switch')) return 'switch';
        if (c.contains('rail')) return 'slider';
        if (c.contains('field')) return 'text-field';
        if (c.contains('key')) return 'key-cap';
        if (c.contains('tag')) return 'tag';
        if (c.contains('hirow')) return 'highlighted-row';
        if (c.contains('brassbox')) return 'in-world-label';
        if (c.contains('pill')) return 'pill';
        if (c.contains('chip')) {
          if (c.contains('cancel')) return 'cancel-button';
          if (c.contains('act')) return c.contains('rowact') ? 'row-action-button' : 'action-button';
          return 'chip';
        }
        return null;
      };
      const state = e => {
        const c = e.classList; const s = [];
        if (c.contains('on')) s.push('lit/selected');
        if (c.contains('vio') || c.contains('vfill')) s.push('violet active');
        if (c.contains('na') || e.disabled) s.push('unavailable');
        if (c.contains('ghost')) s.push('hidden-until-unlocked');
        if (c.contains('breathe')) s.push('breathing ring');
        if (c.contains('pulse')) s.push('pulsing ring');
        if (c.contains('hover')) s.push('hovered');
        if (e.getAttribute('aria-pressed') === 'true') s.push('on');
        return s.join(', ');
      };
      const items = [];
      for (const e of tile.querySelectorAll('*')) {
        const k = kind(e); if (!k || !vis(e)) continue;
        items.push({ kind: k, label: (CONTAINERS.includes(k) ? summary(e) : (txt(e) || e.getAttribute('aria-label') || '')).slice(0, 70), state: state(e), ...R(e) });
      }
      // text styles in use
      const styles = {};
      const walker = document.createTreeWalker(tile, NodeFilter.SHOW_TEXT); let t;
      while ((t = walker.nextNode())) {
        if (!t.textContent.trim()) continue;
        const e = t.parentElement; if (!vis(e)) continue;
        const s = getComputedStyle(e);
        const key = `${s.fontSize} | ${s.letterSpacing} | ${s.color}`;
        (styles[key] = styles[key] || []).push(t.textContent.trim().slice(0, 30));
      }
      return { size: { w: Math.round(T.width), h: Math.round(T.height) }, items, textStyles: Object.entries(styles).map(([k, v]) => ({ style: k, count: v.length, examples: [...new Set(v)].slice(0, 6) })) };
    });
    fs.writeFileSync(path.join(PKG, 'data/inventory', slug + '.json'), JSON.stringify(inv, null, 1));
    console.log(slug, inv.size, inv.items.length, 'elements');
  }
  await b.close();
})();
