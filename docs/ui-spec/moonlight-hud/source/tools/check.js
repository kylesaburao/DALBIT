// Build-environment tool. Paths point at the working folders used while designing; edit ROOT/PKG to rerun elsewhere.
// Render every artboard locally and report overflow / overlap / edge-crowding.
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const ROOT = '/mnt/user-data/outputs/artifacts/5d0120a2-1461-492e-864d-7cffeb0ab38b';
const PROJ = ROOT + '/project', OUT = process.env.RENDER_OUT || require('os').tmpdir() + '/render-out';
fs.mkdirSync(OUT, { recursive: true });
const blobs = {
  '/_blob/CSS': ROOT + '/assets/moonlight.css',
};
const only = process.argv[2];
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ deviceScaleFactor: 1 });
  const files = fs.readdirSync(PROJ).filter(f => f.endsWith('.dc.html') && (!only || f.startsWith(only)));
  const css = fs.readFileSync(ROOT + '/assets/moonlight.css', 'utf8');
  for (const f of files) {
    let h = fs.readFileSync(path.join(PROJ, f), 'utf8');
    h = h.replace('<script src="./support.js"></script>', '')
         .replace(/<link rel="stylesheet" href="\/_blob\/[^"]+">/, `<style>${css}</style><style>.dk{font-family:'DejaVu Sans','Noto Sans CJK KR',sans-serif!important}.ko{font-family:'Noto Sans CJK KR'!important}</style>`)
         .replace(/<link href="https:\/\/fonts[^>]+>/, '')
         .replace(/\/_blob\/2d9046cc4cee50649ae8d73ed1957d1a/g, 'file://' + ROOT + '/assets/scene.svg')
         .replace(/\/_blob\/79a97312d846945bff54c727d1df1e0c/g, 'file://' + ROOT + '/assets/liftcab.svg')
         .replace(/<script type="text\/x-dc"[\s\S]*?<\/script>/, '');
    const tmp = path.join(OUT, f.replace('.dc.html', '.html'));
    fs.writeFileSync(tmp, h);
    await p.goto('file://' + tmp);
    await p.waitForTimeout(150);
    const res = await p.evaluate(() => {
      const issues = [];
      const tile = document.querySelector('.tile');
      for (const e of [tile, ...tile.querySelectorAll('*')]) {
        const cs = getComputedStyle(e); const fs = parseFloat(cs.fontSize);
        const ls = cs.letterSpacing === 'normal' ? 0 : parseFloat(cs.letterSpacing);
        if (!e.classList.contains('ko')) e.style.letterSpacing = (ls + 0.045 * fs) + 'px';
      }
      const T = tile.getBoundingClientRect();
      const hidden = el => { for (let e = el; e && e !== document.body; e = e.parentElement) { const s = getComputedStyle(e); if (s.opacity === '0' || s.display === 'none' || s.pointerEvents === 'none' && e.tagName === 'svg') return true; } return false; };
      const name = el => (el.textContent || el.getAttribute('aria-label') || el.tagName).trim().replace(/\s+/g, ' ').slice(0, 40);
      // leaf boxes
      const leaves = [];
      const atomSel = '.stepper, button, [role=img], .key, .field, .tag';
      const atoms = [...tile.querySelectorAll(atomSel)].filter(e => !e.parentElement.closest(atomSel) && !hidden(e));
      atoms.forEach(e => leaves.push({ el: e, r: e.getBoundingClientRect(), n: name(e) }));
      const walker = document.createTreeWalker(tile, NodeFilter.SHOW_TEXT);
      let t;
      while ((t = walker.nextNode())) {
        if (!t.textContent.trim()) continue;
        const pe = t.parentElement;
        if (hidden(pe) || pe.closest('.cap')) continue;
        const rg = document.createRange(); rg.selectNodeContents(t);
        const r = rg.getBoundingClientRect();
        const atom = pe.closest(atomSel);
        if (atom) { // text must sit inside its atom with breathing room
          const a = atom.getBoundingClientRect();
          const isRound = atom.matches('.disc, [role=img]');
          const pad = atom.matches('.key,.tag,.tab') ? 3 : (isRound ? 0 : 10);
          if (r.left < a.left + pad - 0.5 || r.right > a.right - pad + 0.5 || r.top < a.top - 1 || r.bottom > a.bottom + 1)
            issues.push(`TEXT OVERFLOWS ${atom.tagName}.${atom.className} "${name(atom)}" text ${r.width.toFixed(0)} in ${a.width.toFixed(0)}`);
          continue;
        }
        leaves.push({ el: pe, r, n: t.textContent.trim().slice(0, 40) });
      }
      [...tile.querySelectorAll('svg')].filter(s => !s.closest(atomSel) && !hidden(s) && !s.closest('.scene')).forEach(s => leaves.push({ el: s, r: s.getBoundingClientRect(), n: 'svg' }));
      // pairwise clearance on the same line
      const isText = l => !(l.el.matches && l.el.matches('.stepper, button, [role=img], .key, .field, .tag, svg'));
      const isMark = l => l.el.matches && l.el.matches('svg, .key, .tag');
      for (let i = 0; i < leaves.length; i++) for (let j = i + 1; j < leaves.length; j++) {
        const a = leaves[i], b = leaves[j];
        if (a.el !== b.el && (a.el.contains(b.el) || b.el.contains(a.el))) continue;
        if (a.el.matches('.tab') && b.el.matches('.tab')) continue;
        const vOverlap = a.r.top < b.r.bottom - 2 && b.r.top < a.r.bottom - 2;
        if (!vOverlap) continue;
        const C = (isMark(a) || isMark(b)) ? 8 : ((isText(a) || isText(b)) ? 12 : 6);
        const gap = Math.max(b.r.left - a.r.right, a.r.left - b.r.right);
        if (gap < C - 0.5) issues.push(`TOO CLOSE (${gap.toFixed(0)}px < ${C}) "${a.n}" x "${b.n}"`);
      }
      // containment within nearest panel-ish container
      for (const l of leaves) {
        const box = l.el.closest('.panel, .plate, .brassbox, .seg, .glass');
        const tr = l.r;
        if (tr.left < T.left + 8 || tr.right > T.right - 8 || tr.top < T.top + 8 || tr.bottom > T.bottom - 8) issues.push(`NEAR/OUT OF TILE EDGE "${l.n}"`);
        if (!box || box === l.el) continue;
        const br = box.getBoundingClientRect();
        const m = box.matches('.panel') ? 10 : 4;
        if (tr.left < br.left + m || tr.right > br.right - m || tr.top < br.top + m - 4 || tr.bottom > br.bottom - m + 4)
          issues.push(`CROWDS CONTAINER EDGE "${l.n}" in .${box.className.split(' ').join('.')}`);
      }
      // content bottom
      let bottom = 0; leaves.forEach(l => bottom = Math.max(bottom, l.r.bottom));
      tile.querySelectorAll('.panel,.glass,.plate').forEach(e => bottom = Math.max(bottom, e.getBoundingClientRect().bottom));
      return { issues: [...new Set(issues)], bottom: Math.round(bottom - T.top), h: Math.round(T.height), w: Math.round(T.width) };
    });
    console.log(`\n== ${f} ${res.w}x${res.h} content-bottom ${res.bottom}`);
    res.issues.slice(0, 40).forEach(i => console.log('  ' + i));
    const el = await p.$('.tile');
    await el.screenshot({ path: path.join(OUT, f.replace('.dc.html', '.png')) });
  }
  await b.close();
})();
