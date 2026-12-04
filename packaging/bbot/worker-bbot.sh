#!/bin/sh
# Give BBOT a writable, task-local home while keeping its installed tools in
# the read-only worker image. ARTEX mounts /home/exec as tmpfs and /workspace rw.
set -eu

worker_home="${HOME:-/home/exec}"
bbot_home=/workspace/.bbot
config_dir="$worker_home/.config/bbot"
mkdir -p "$bbot_home" "$config_dir"

for dir in tools lib; do
  if [ -d "/opt/bbot-deps/$dir" ] && [ ! -e "$bbot_home/$dir" ] && [ ! -L "$bbot_home/$dir" ]; then
    ln -s "/opt/bbot-deps/$dir" "$bbot_home/$dir"
  fi
done

if [ ! -f "$config_dir/bbot.yml" ]; then
  {
    printf 'home: /workspace/.bbot\n'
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
