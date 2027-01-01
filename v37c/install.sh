#!/data/data/com.termux/files/usr/bin/bash
set -eu
cd "$HOME"
umask 077
command -v python >/dev/null || pkg install -y python </dev/tty
tmp=$(mktemp "$HOME/.lgb37c.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
curl -fsSL --retry 2 https://raw.githubusercontent.com/bao2008nhanm-code/spourt-hop/e930159613a4d61a8e456f66ec873ba357dc1007/v37c/lgb37c.py -o "$tmp"
echo "f321ed75e76a7e923ddd971473056e4d2c7aaef2b97848ab85ebf78a1fc66497  $tmp" | sha256sum -c -
python -c 'import sys;compile(open(sys.argv[1],"rb").read(),"lgb37c.py","exec")' "$tmp"
if [ -f lgb37c.py ]; then cp -p lgb37c.py "lgb37c.py.bak.$(date +%s)"; fi
mv -f "$tmp" lgb37c.py
trap - EXIT
exec python "$HOME/lgb37c.py" </dev/tty
