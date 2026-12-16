import { build } from 'esbuild';
import { mkdir, writeFile } from 'node:fs/promises';
const result=await build({entryPoints:['src/index.jsx'],bundle:true,write:false,outdir:'out',minify:true,jsx:'automatic',target:'safari17',legalComments:'inline',define:{'process.env.NODE_ENV':'"production"'}});
const js=result.outputFiles.find(f=>f.path.endsWith('.js'))?.text;
const css=result.outputFiles.find(f=>f.path.endsWith('.css'))?.text;
if(!js||!css) throw new Error('Missing local UI bundle');
// No network requests are permitted from the bundled WebKit document.
const policy="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data: blob:; font-src data:; connect-src 'none'; media-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'";
const html='<!doctype html><html lang="ar"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover"><meta http-equiv="Content-Security-Policy" content="'+policy+'"><style>'+css.replace(/<\/style/gi,'<\\/style')+'</style></head><body><div id="root"></div><script>'+js.replace(/<\/script/gi,'<\\/script')+'</script></body></html>';
await mkdir('../App/Resources',{recursive:true});
await writeFile('../App/Resources/AlphaWebUI.html',html);
console.log('Local AlphaWebUI built:',Buffer.byteLength(html),'bytes');
