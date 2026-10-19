#!/usr/bin/env bash
# prefix+S: ask for a session name in a one-line popup, then pick its start directory with fzf.
# popups can't nest and the name popup is one line tall, so the picker opens in a second popup.

popup_style='fg=#91d7e3,bg=#363a4f'

if [ "$1" != pick ]; then
  printf "New Session: "
  read -r name && [ -n "$name" ] || exit 0
  if tmux has-session -t="$name" 2>/dev/null; then
    tmux switch-client -t="$name"
    exit 0
  fi
  # give this popup a moment to close before opening the next one, tmux ignores a second popup
  tmux run-shell -b "sleep 0.05; tmux display-popup -E -B -x 0 -y '#{client_height}' -w 100% -h 40% \
    -s '$popup_style' $(printf '%q' "$0") pick $(printf '%q' "$name")"
  exit 0
fi

name=$2
# zoxide's frecent dirs first, then everything under $HOME
dir=$(
  { zoxide query -l 2>/dev/null; fd --type d --hidden --exclude .git --exclude node_modules . "$HOME"; } |
    sed -e 's|/$||' -e "s|^$HOME|~|" | awk '!seen[$0]++' |
    fzf --prompt "$name dir: " --layout reverse --no-info \
      --color 'bg:#363a4f,bg+:#494d64,fg:#cad3f5,hl:#91d7e3,hl+:#91d7e3,prompt:#91d7e3,pointer:#f4dbd6,border:#91d7e3' \
      --preview "eza -1 --icons --group-directories-first --color=always \"\$(sed 's|^~|$HOME|' <<< {})\"" \
      --preview-window right,40%,border-left
) || exit 0
dir=${dir/#\~/$HOME}

tmux new-session -d -s "$name" -c "$dir" && tmux switch-client -t="$name"
