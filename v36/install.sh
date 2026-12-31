#!/data/data/com.termux/files/usr/bin/bash
set -eu
cd "$HOME"
umask 077
command -v python >/dev/null || pkg install -y python </dev/tty
dir=$(mktemp -d "$HOME/.lgb36.XXXXXXXX")
trap 'rm -rf "$dir"' EXIT
base=https://raw.githubusercontent.com/bao2008nhanm-code/spourt-hop/a775457f61f45e6d67ca44179bec6dc901dca5fa
curl -fsSL --retry 2 "$base/v36/lgb36.py" -o "$dir/lgb36.py"
curl -fsSL --retry 2 "$base/atlasalt" -o "$dir/atlasalt"
(cd "$dir"
echo "e350f3f7f2b5b5e2b1280762096fde08dd570ca145333595d40a68374e3261dd  lgb36.py" | sha256sum -c -
echo "6cc985761b33887e376d65348ae3c74ffa3ab216a8bc98f83040139c565438fa  atlasalt" | sha256sum -c -
python -m py_compile lgb36.py)
for f in lgb36.py atlasalt; do
  if [ -f "$f" ]; then cp -p "$f" "$f.bak.$(date +%s).$$"; fi
  mv -f "$dir/$f" "$f"
done
su -c 'set -eu
d=/storage/emulated/0/Delta/Autoexecute
if [ ! -d "$d" ] && [ -d /storage/emulated/0/Delta/Autoexec ]; then d=/storage/emulated/0/Delta/Autoexec; fi
mkdir -p "$d"
cd "$d"
for f in *; do
  [ -f "$f" ] || continue
  case "$f" in LGB34_join.lua|LGB32_10.lua|LGB28_notify.lua) continue;; esac
  echo "Đã có script $f. Giữ nguyên Autoexecute để tránh chạy trùng. Atlas mới ở ~/atlasalt."
  exit 0
done
set -C
cat > Atlas_LGB36.lua
echo "Đã cài Atlas vào $d"' < "$HOME/atlasalt"
rm -rf "$dir"
trap - EXIT
exec python "$HOME/lgb36.py" </dev/tty
