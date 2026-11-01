// Build-environment tool. Paths point at the working folders used while designing; edit ROOT/PKG to rerun elsewhere.
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch(); const p = await b.newPage();
  const samples = [['ORIGINAL, SERVED ICE COLD', 226], ['INVITE TO YOUR TABLE', 180], ['PRIVATE ROOMS', 127]];
  const fonts = ['DejaVu Sans', 'Inter', 'FreeSans', 'Carlito'];
  await p.setContent('<div id=x></div>');
  for (const f of fonts) {
    const r = await p.evaluate(([f, samples]) => samples.map(([s, w]) => {
      const e = document.createElement('span'); e.textContent = s;
      e.style.cssText = `font-family:'${f}';font-weight:500;font-size:12px;letter-spacing:.16em;white-space:nowrap`;
      document.body.appendChild(e); const m = e.getBoundingClientRect().width; e.remove(); return (m / w).toFixed(3);
    }), [f, samples]);
    console.log(f, r.join(' '));
  }
  await b.close();
})();
