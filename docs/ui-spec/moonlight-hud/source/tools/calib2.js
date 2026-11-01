// Build-environment tool. Paths point at the working folders used while designing; edit ROOT/PKG to rerun elsewhere.
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch(); const p = await b.newPage();
  // [text, px, tracking em, measured Montserrat css width]
  const S = [['PORK AND BEEF FOR THE TABLE', 12, .06, 226], ['MOONLIGHT SET', 14, .08, 137],
             ['ORIGINAL, SERVED ICE COLD', 12, .16, 226], ['INVITE TO YOUR TABLE', 12, .16, 180], ['PRIVATE ROOMS', 12, .16, 127]];
  await p.setContent('<body></body>');
  const r = await p.evaluate((S) => S.map(([s, px, ls, w]) => {
    const e = document.createElement('span'); e.textContent = s;
    e.style.cssText = `font-family:'DejaVu Sans';font-size:${px}px;letter-spacing:${ls}em;white-space:nowrap`;
    document.body.appendChild(e); const m = e.getBoundingClientRect().width; e.remove();
    return [s, m.toFixed(1), w, ((w - m) / s.length / px).toFixed(4)];
  }), S);
  r.forEach(x => console.log(x.join(' | ')));
  await b.close();
})();
