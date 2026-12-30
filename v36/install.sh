#!/data/data/com.termux/files/usr/bin/bash
set -eu
cd "$HOME"
umask 077
command -v python >/dev/null || pkg install -y python </dev/tty
tmp=$(mktemp "$HOME/.lgb36.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
curl -fsSL --retry 2 https://raw.githubusercontent.com/bao2008nhanm-code/spourt-hop/40ff90771a6c348bb182072b3d36735cb2eaea2b/v36/lgb36.py -o "$tmp"
echo "5d6752da7a933016b9ce20f86ffeef61362f26f9f79df2ea51f2abc1c8ee33b0  $tmp" | sha256sum -c -
python -c 'import sys;compile(open(sys.argv[1],"rb").read(),"lgb36.py","exec")' "$tmp"
if [ -f lgb36.py ]; then cp -p lgb36.py "lgb36.py.bak.$(date +%s)"; fi
mv -f "$tmp" lgb36.py
trap - EXIT
exec python "$HOME/lgb36.py" </dev/tty
