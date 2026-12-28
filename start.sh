#!/usr/bin/env bash
set -euo pipefail

cd "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

PROJECT_DIR="$(pwd)"
PORT="${PORT:-3000}"
DIST_DIR="$PROJECT_DIR/dist"
mkdir -p "$DIST_DIR"

/usr/bin/time -p mkdir -p "$DIST_DIR"

cat > "$DIST_DIR/index.html" <<'EOF'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
  <title>RIDGE: ARCHIVE 09</title>
  <style>
    :root { color-scheme: dark; --snow:#dce7ea; --ice:#91aab2; --red:#b64d43; --ink:#090d0f; }
    * { box-sizing:border-box }
    html,body { width:100%; height:100%; margin:0; overflow:hidden; background:#050707 }
    body { font-family: "Courier New", monospace; color:var(--snow); }
    #game { position:relative; width:100%; height:100%; background:
      linear-gradient(180deg,rgba(174,194,201,.12),transparent 38%),
      radial-gradient(ellipse at 50% 76%,#53666b 0,#29383b 28%,#101719 58%,#050707 100%); }
    #game:before { content:""; position:absolute; inset:-20%; opacity:.18; pointer-events:none;
      background-image:radial-gradient(circle,#fff 0 1px,transparent 1.5px); background-size:11px 13px;
      animation:snow 7s linear infinite }
    #game:after { content:""; position:absolute; inset:0; pointer-events:none; opacity:.13;
      background:repeating-linear-gradient(0deg,transparent 0 3px,#000 4px); mix-blend-mode:multiply }
    .ridge { position:absolute; left:-5%; right:-5%; bottom:17%; height:43%; clip-path:polygon(0 78%,11% 57%,21% 69%,32% 38%,45% 63%,58% 27%,72% 59%,84% 43%,100% 74%,100% 100%,0 100%);
      background:linear-gradient(150deg,#8e9da0,#37484c 45%,#11191a); filter:drop-shadow(0 -12px 20px rgba(211,228,232,.14)) }
    .ridge.back { bottom:28%; height:35%; opacity:.55; filter:blur(.5px); transform:scaleX(.94) }
    .station { position:absolute; width:min(42vw,520px); height:min(22vw,260px); left:50%; bottom:17%; transform:translateX(-50%);
      background:linear-gradient(155deg,#8a9697 0 48%,#3d4849 49% 68%,#1d2728 69%); border:2px solid #0b1011;
      clip-path:polygon(12% 20%,88% 20%,100% 100%,0 100%); box-shadow:0 20px 60px #000 }
    .station:before { content:""; position:absolute; left:44%; top:48%; width:12%; height:52%; background:#111718; border:3px solid #6f7d7e }
    .sign { position:absolute; left:50%; top:8%; transform:translateX(-50%); width:70%; padding:10px 8px 8px; text-align:center;
      color:#bac7c8; border:1px solid #69797b; background:#1a2425; letter-spacing:.25em; font-weight:bold; font-size:clamp(11px,1.4vw,18px) }
    .hud { position:absolute; z-index:3; inset:0; padding:24px 28px; pointer-events:none }
    .chapter { font-size:12px; letter-spacing:.22em; color:#bdcacb }
    .objective { position:absolute; left:28px; bottom:28px; padding:12px 14px; border-left:2px solid var(--red); background:rgba(4,7,7,.62); font-size:12px }
    .status { position:absolute; right:28px; bottom:28px; text-align:right; font-size:11px; line-height:1.8 }
    .title { position:absolute; z-index:4; left:50%; top:6%; transform:translateX(-50%); text-align:center; white-space:nowrap;
      text-shadow:0 3px 14px #000; letter-spacing:.14em }
    .title h1 { margin:0; font-size:clamp(18px,3vw,38px) }.title p { margin:8px 0; color:#95a7a9; font-size:11px }
    #start { pointer-events:auto; cursor:pointer; margin-top:10px; border:1px solid #89999b; background:rgba(13,18,19,.82); color:#dce7ea;
      padding:10px 16px; font-family:inherit; letter-spacing:.14em }
    #start:hover { background:#dce7ea; color:#111 }
    @keyframes snow { to { transform:translate3d(-2%,18%,0) } }
    @media (max-width:600px){ .hud{padding:16px}.objective{left:16px;bottom:16px}.status{right:16px;bottom:16px}.station{width:72vw;height:38vw}.sign{letter-spacing:.12em}}
  </style>
</head>
<body>
  <main id="game">
    <div class="ridge back"></div><div class="ridge"></div>
    <div class="station"><div class="sign">RELAY 09 // CLOSED</div></div>
    <div class="title"><h1>RIDGE: ARCHIVE 09</h1><p>BLACK RIDGE / EVIDENCE RECOVERY</p><button id="start">ENTER ARCHIVE</button></div>
    <div class="hud"><div class="chapter">CHAPTER I — THE ASCENT</div><div class="objective">PRIMARY // Reach the lower relay</div><div class="status">O₂  84%<br>WIND  42 KM/H</div></div>
  </main>
  <script>
    const button=document.querySelector('#start');
    button.addEventListener('click',()=>{button.textContent='ARCHIVE LOADED';document.querySelector('.objective').textContent='PRIMARY // Find the relay key';});
  </script>
</body>
</html>
EOF

if [[ -n "${OPENCODE_WEB_DIR:-}" ]]; then
  mkdir -p "$OPENCODE_WEB_DIR"
  /usr/bin/time -p python3 - <<PY
import json
from pathlib import Path
Path("$OPENCODE_WEB_DIR/deployment-output.json").write_text(json.dumps({"project":"$PROJECT_DIR","directory":"$DIST_DIR"}))
PY
fi

exec python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$DIST_DIR"
