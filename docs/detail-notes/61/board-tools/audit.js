// usage: node audit.js <render.html...>: per board, text style combos (size/spacing/alpha) with sample text, and MOON-word prices
const { execFileSync } = require('child_process'), fs = require('fs'), path = require('path');
const expr = `(()=>{const out={};for(const e of document.querySelectorAll('body *')){const t=[...e.childNodes].filter(n=>n.nodeType===3).map(n=>n.textContent.trim()).join(' ').trim();if(!t||e.closest('[style*="text-transform: none"]'))continue;const cs=getComputedStyle(e);const ls=(parseFloat(cs.letterSpacing)/parseFloat(cs.fontSize)).toFixed(2);const k=cs.fontSize+' ls'+ls;(out[k]=out[k]||[]).push(t.slice(0,28))}const r={};for(const k in out)r[k]=[out[k].length,[...new Set(out[k])].slice(0,14).join(' | ')];r.MOONWORD=[...document.body.innerText.matchAll(/MOON [0-9][0-9,]*/g)].map(m=>m[0]).slice(0,10);return r})()`;
for (const f of process.argv.slice(2)) {
  const r = execFileSync('node', [path.join(__dirname, 'measure.js'), f, expr], { encoding: 'utf8' });
  const o = JSON.parse(r); console.log('== ' + path.basename(f));
  for (const k in o) console.log('  ' + k + ': ' + JSON.stringify(o[k]));
}
