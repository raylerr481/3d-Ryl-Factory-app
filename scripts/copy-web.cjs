const fs = require('node:fs');
const path = require('node:path');
const out = path.join(process.cwd(), 'www');
fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(out, { recursive: true });
for (const file of ['index.html', 'manifest.webmanifest', 'sw.js']) {
  if (fs.existsSync(file)) fs.copyFileSync(file, path.join(out, file));
}
