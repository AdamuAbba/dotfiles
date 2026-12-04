gen_ssh_key() {
  if [ -z "$1" ]; then
    echo "Usage: gen_ssh_key <name>"
    return 1
  fi

  local KEY_NAME="id_ed25519_$1"
  local EMAIL="abbaadamu302@icloud.com"
  local KEY_PATH="$HOME/.ssh/$KEY_NAME"

  ssh-keygen -t ed25519 -C "$EMAIL" -f "$KEY_PATH" -N "" || return 1
  chmod 600 "$KEY_PATH"

  echo "Key generated at: $KEY_PATH"
  echo
  echo "Public key (copied to clipboard):"
  cat "$KEY_PATH.pub"
  tr -d '\n' < "$KEY_PATH.pub" | pbcopy
}
