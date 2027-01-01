#!/data/data/com.termux/files/usr/bin/bash
set -eu
cd "$HOME"
umask 077
command -v python >/dev/null || pkg install -y python </dev/tty
tmp=$(mktemp "$HOME/.lgb37c1.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
curl -fsSL --retry 2 https://raw.githubusercontent.com/bao2008nhanm-code/spourt-hop/1ea6dbc51462a1a5e433301da50018b003d54f01/v37c1/lgb37c1.py -o "$tmp"
echo "d476251aef53ab79b7ca6b3fc6ce7394eea42a5ba47466d702b1adf0199203ba  $tmp" | sha256sum -c -
python -c 'import sys;compile(open(sys.argv[1],"rb").read(),"lgb37c1.py","exec")' "$tmp"
if [ -f lgb37c1.py ]; then cp -p lgb37c1.py "lgb37c1.py.bak.$(date +%s)"; fi
mv -f "$tmp" lgb37c1.py
trap - EXIT
exec python "$HOME/lgb37c1.py" </dev/tty
