// Records every shader the browser build links and writes web/shaders.json, which the loading page compiles in parallel up front.
// node tools/web_shaders.js [seconds]   (needs tools/web_serve.py running, and playwright)
const { execSync } = require('child_process'), path = require('path'), fs = require('fs');
const { chromium } = require(path.join(execSync('npm root -g').toString().trim(), 'playwright'));
(async () => {
	const jobs = ['--bot,--god,--depth=6,--hero=2,--room=elite,--speed=2', '--bot,--god,--depth=4,--hero=1,--room=wyrm,--speed=2', '--bot,--god,--depth=8,--hero=3,--room=rampart,--speed=2', '--bot,--god,--depth=10,--hero=0,--room=final'];
	const b = await chromium.launch({ headless: true, channel: 'chromium', args: ['--ignore-gpu-blocklist', '--enable-gpu', '--use-angle=gl'] });   // OpenGL compiles these far quicker than Direct3D
	const all = new Map(); let attrs = {}; const secs = +(process.argv[2] || 22);
	const one = async a => {
		const p = await b.newPage({ viewport: { width: 320, height: 180 } });
		await p.exposeFunction('recAttrs', s => { attrs = JSON.parse(s); });
		await p.exposeFunction('rec', s => { all.set(s, 1); });
		await p.addInitScript(() => {
			const G = HTMLCanvasElement.prototype.getContext; HTMLCanvasElement.prototype.getContext = function (t, x) { if (this.id === 'canvas' && t === 'webgl2') window.recAttrs(JSON.stringify(x || {})); return G.call(this, t, x); };
			const P = WebGL2RenderingContext.prototype, src = new WeakMap(), pr = new WeakMap(), wrap = (k, f) => { const o = P[k]; P[k] = function (...x) { f(...x); return o.apply(this, x); }; };
			const get = p => pr.get(p) || (pr.set(p, { s: [], b: [], t: null }), pr.get(p));
			wrap('shaderSource', (s, t) => src.set(s, t)); wrap('attachShader', (p, s) => get(p).s.push(src.get(s))); wrap('bindAttribLocation', (p, i, n) => get(p).b.push([i, n]));
			wrap('transformFeedbackVaryings', (p, v, m) => get(p).t = [v, m]); wrap('linkProgram', p => window.rec(JSON.stringify(get(p))));
		});
		await p.goto('http://localhost:8060/?nowarm=1&args=' + a); await p.waitForTimeout(secs * 1000); console.log(a, all.size); await p.close().catch(() => {});
	};
	const lane = async l => { for (const a of l) await one(a); };
	await Promise.all([lane(jobs.filter((_, i) => i % 2)), lane(jobs.filter((_, i) => i % 2 === 0))]);   // two at a time
	// lines are stored once; every source is a list of [first line, count] runs into them
	const lines = [], at = new Map(), enc = t => {
		const L = t.split('\n'), out = []; let i = 0;
		while (i < L.length) {
			let best = 0, bs = 0;
			for (const s of at.get(L[i]) || []) { let n = 0; while (i + n < L.length && lines[s + n] === L[i + n]) n++; if (n > best) { best = n; bs = s; } }
			if (!best) { bs = lines.length; lines.push(L[i]); at.set(L[i], [bs]); best = 1; const o = out; if (o.length && o[o.length - 2] + o[o.length - 1] === bs) { o[o.length - 1]++; i++; continue; } }
			out.push(bs, best); i += best;
		}
		return out;
	};
	const progs = [...all.keys()].sort((x, y) => y.length - x.length).map(k => JSON.parse(k)).map(p => ({ s: p.s.sort((x, y) => /gl_Position/.test(y) - /gl_Position/.test(x)).map(enc), b: p.b, t: p.t }));
	fs.writeFileSync(path.join(__dirname, '../web/shaders.json'), JSON.stringify({ lines, progs, attrs })); console.log(progs.length, 'programs,', lines.length, 'lines,', fs.statSync(path.join(__dirname, '../web/shaders.json')).size >> 10, 'KB'); await Promise.race([b.close(), new Promise(r => setTimeout(r, 4000))]); process.exit();
})();
