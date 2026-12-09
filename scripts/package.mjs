import { readFile, mkdir, writeFile } from 'node:fs/promises';
import { Script } from 'node:vm';
const root = new URL('../', import.meta.url);
const read = p => readFile(new URL(p, root), 'utf8');
const [html, css, engine, renderer, app, icon] = await Promise.all(['index.html', 'src/style.css', 'src/engine.mjs', 'src/render.mjs', 'src/app.mjs', 'assets/icon.svg'].map(read));
const strip = text => text.replace(/^import .*?;\s*$/gm, '').replace(/^export /gm, '');
const js = [engine, renderer, app].map(strip).join('\n');
new Script(js, { filename: 'Forkfoundry.inline.js' });
let output = html
  .replace('<link rel="stylesheet" href="./src/style.css">', `<style>${css}</style>`)
  .replace('<script type="module" src="./src/app.mjs"></script>', () => `<script type="module">\n${js.replace(/<\/script/gi, '<\\/script')}\n</script>`)
  .replace('href="./assets/icon.svg"', `href="data:image/svg+xml,${encodeURIComponent(icon)}"`);
// Keep both CSS and Canvas assets in the distributable: the HTML works without a server.
for (const file of ['battlefield-art.png', 'desert-art.png', 'tundra-art.png', 'campaign-art.png', 'towers-atlas.png', 'enemies-atlas.png']) {
  const bytes = await readFile(new URL(`assets/${file}`, root));
  const uri = `data:image/png;base64,${bytes.toString('base64')}`;
  output = output.split(`../assets/${file}`).join(uri).split(`./assets/${file}`).join(uri);
}
await mkdir(new URL('dist/', root), { recursive: true });
await writeFile(new URL('dist/Forkfoundry.html', root), output);
console.log('Built dist/Forkfoundry.html — standalone, offline, no dependencies.');
