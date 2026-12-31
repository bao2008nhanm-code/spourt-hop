#!/data/data/com.termux/files/usr/bin/bash
set -eu
cd "$HOME"
umask 077
command -v python >/dev/null || pkg install -y python </dev/tty
tmp=$(mktemp "$HOME/.lgb37.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
curl -fsSL --retry 2 https://raw.githubusercontent.com/bao2008nhanm-code/spourt-hop/effe65fbb42f04895fe83587d000a6e45da864b8/v37/lgb37.py -o "$tmp"
echo "71548946bd13fb9098afb5ba690e5374989f6f386ea965447ae0ec831dbb4519  $tmp" | sha256sum -c -
python -c 'import sys;compile(open(sys.argv[1],"rb").read(),"lgb37.py","exec")' "$tmp"
if [ -f lgb37.py ]; then cp -p lgb37.py "lgb37.py.bak.$(date +%s)"; fi
mv -f "$tmp" lgb37.py
trap - EXIT
exec python "$HOME/lgb37.py" </dev/tty
