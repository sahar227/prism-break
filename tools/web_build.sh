#!/bin/sh
# Builds the browser version into web/
GD=${GODOT:-/d/Programs/Godot/Godot_v4.8-stable_win64_console.exe}; mkdir -p web; touch web/.gdignore
timeout 110 $GD --headless --path . --export-${1:-release} Web web/index.html 2>&1 | grep -iE "error|warn|at: " | grep -vE "leaked|cleanup|still in use|clear \(" | head -20
# record the shaders the new build uses, so the loading page can compile them in parallel (see tools/web_shaders.js)
curl -s -o /dev/null -m 2 http://localhost:8060/ || { python tools/web_serve.py 8060 >/dev/null 2>&1 & SRV=$!; sleep 1; }
timeout 100 node tools/web_shaders.js ${SECS:-22}
[ -n "$SRV" ] && kill $SRV
ls -la web | awk '{print $5, $9}'
