const fs = require('fs'), d = __dirname + '/';
const page = fs.readFileSync(d + 'template.html', 'utf8').replace('/*GEN*/', () => fs.readFileSync(d + 'bays.js', 'utf8'));
fs.writeFileSync(d + 'sky-car-bays.html', page);
fs.writeFileSync(d + 'preview.html', '<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><style>body{margin:0;font-size:14px}[hidden]{display:none!important}</style></head><body>' + page + '</body></html>');
