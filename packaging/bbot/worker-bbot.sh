#!/bin/sh
# Give BBOT a writable, task-local home while keeping its installed tools in
# the read-only worker image. ARTEX mounts /home/exec as tmpfs and /workspace rw.
set -eu

worker_home="${HOME:-/home/exec}"
bbot_home=/workspace/.bbot
config_dir="$worker_home/.config/bbot"
mkdir -p "$bbot_home" "$config_dir"

if [ -d /opt/bbot-deps/cache ]; then
  mkdir -p "$bbot_home/cache/depsinstaller"
  for marker in /opt/bbot-deps/cache/*; do
    [ -f "$marker" ] || continue
    dest="$bbot_home/cache/${marker##*/}"
    [ -e "$dest" ] || cp "$marker" "$dest"
  done
  if [ ! -f "$bbot_home/cache/depsinstaller/setup_status.json" ]; then
    cp /opt/bbot-deps/cache/depsinstaller/setup_status.json "$bbot_home/cache/depsinstaller/setup_status.json"
  fi
fi

for dir in tools lib; do
  if [ -d "/opt/bbot-deps/$dir" ]; then
    mkdir -p "$bbot_home/$dir"
    # BBOT creates temporary entries in these directories even with --no-deps.
    # Keep the directories writable and link only their preinstalled contents.
    for artifact in /opt/bbot-deps/"$dir"/* /opt/bbot-deps/"$dir"/.[!.]* /opt/bbot-deps/"$dir"/..?*; do
      [ -e "$artifact" ] || continue
      dest="$bbot_home/$dir/${artifact##*/}"
      if [ ! -e "$dest" ] && [ ! -L "$dest" ]; then
        ln -s "$artifact" "$dest"
      fi
    done
  fi
done

if [ ! -f "$config_dir/bbot.yml" ]; then
  {
    printf 'home: /workspace/.bbot\n'
    # Dependencies are installed into the image at build time. The worker
    # cannot write to /opt/bbot and must not install packages during a task.
    printf 'deps:\n  behavior: disable\n'
    proxy_url="${HTTPS_PROXY:-${https_proxy:-}}"
    if [ -n "$proxy_url" ]; then
      printf 'web:\n  http_proxy: "%s"\n' "$proxy_url"
    fi
    if command -v chromium >/dev/null 2>&1; then
      printf 'modules:\n  gowitness:\n    chrome_path: /usr/bin/chromium\n'
    fi
  } > "$config_dir/bbot.yml"
fi

if [ -d /opt/bbot-deps/tools ]; then
  PATH="/opt/bbot-deps/tools:$PATH"
  export PATH
fi
exec /opt/bbot/bin/bbot "$@"
