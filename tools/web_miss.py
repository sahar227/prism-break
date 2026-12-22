# Writes web/miss.html: the game page, plus a list (window.miss) of shaders the recorded set did not cover. Test aid, not shipped.
s = open('web/index.html', encoding='utf8').read()
s = s.replace("else stat.missed++;", r"else { stat.missed++; const u = x => (x.split('void main() {')[1] || '').length; const body = src[1].match(/\n\t*\{\n([^#]{40,2500}?)albedo/i); (window.miss = window.miss || []).push(((window.gave || new Set()).has(k) ? 'DUPLICATE ' : 'UNKNOWN ') + src.map(x => x.length) + ' ' + src[1].split('\n').slice(0, 24).filter(x => /define (USE_I|USE_A|MODE|DISABLE_LIGHT_OMNI)/.test(x)).map(x => x.slice(8)).join(',')); (window.srcs = window.srcs || []).push(src[1]); }")
s = s.replace("ready.delete(k);", "ready.delete(k); (window.gave = window.gave || new Set()).add(k);")
open('web/miss.html', 'w', encoding='utf8', newline='\n').write(s)
