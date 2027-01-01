#!/data/data/com.termux/files/usr/bin/bash
set -eu
cd "$HOME"
umask 077
command -v python >/dev/null || pkg install -y python </dev/tty
tmp=$(mktemp "$HOME/.lgb37c2.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
curl -fsSL --retry 2 https://raw.githubusercontent.com/bao2008nhanm-code/spourt-hop/715fa86365bc82f5e262116386d3c25f486af59c/v37c2/lgb37c2.py -o "$tmp"
echo "b360d3bba04aeb8ec39dece3ab7be4e04238641789fa7529f06a61729ae27718  $tmp" | sha256sum -c -
python -c 'import sys;compile(open(sys.argv[1],"rb").read(),"lgb37c2.py","exec")' "$tmp"
if [ -f lgb37c2.py ]; then cp -p lgb37c2.py "lgb37c2.py.bak.$(date +%s)"; fi
mv -f "$tmp" lgb37c2.py
trap - EXIT
exec python "$HOME/lgb37c2.py" </dev/tty
