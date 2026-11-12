// usage: node measure.js <rendered.html> '<js expression returning JSON-able>'  (uses the .render.html from render.js)
const { execFileSync } = require('child_process'), fs = require('fs');
const CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const [file, expr] = process.argv.slice(2);
let h = fs.readFileSync(file, 'utf8');
h = h.replace('</body>', `<script>window.addEventListener('load',()=>setTimeout(()=>{const p=document.createElement('pre');p.id='mres';p.style.display='none';try{p.textContent=JSON.stringify(eval(${JSON.stringify(expr)}))}catch(e){p.textContent='ERR '+e}document.body.appendChild(p)},300));</script></body>`);
const tmp = file.replace('.render.html', '.measure.html'); fs.writeFileSync(tmp, h);
const dom = execFileSync(CHROME, ['--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1', '--window-size=1440,900', '--virtual-time-budget=4000', '--dump-dom', 'file://' + tmp], { encoding: 'utf8', maxBuffer: 64 << 20, stdio: ['ignore', 'pipe', 'ignore'] });
const m = dom.match(/<pre id="mres"[^>]*>([\s\S]*?)<\/pre>/);
console.log(m ? m[1].replace(/&gt;/g, '>').replace(/&lt;/g, '<').replace(/&amp;/g, '&').replace(/&quot;/g,'"') : 'none');
