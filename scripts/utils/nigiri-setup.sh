#!/bin/bash
# Reset nigiri to an empty chain, create the sender and receiver wallets, then
# send the receiver 0.5 BTC. Every run ends at the same height with the same balances.
# nigiri stop --delete wipes the chain and every wallet. nigiri is left running.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"

amount="0.5"
# On an empty chain, nigiri's Chopsticks service mines this many blocks to fund its faucet.
faucet_blocks=101

# nigiri rpc exits 0 even when a call fails. A failed call prints nothing on
# stdout and its error on stderr, so empty output is the failure signal.
rpc() {
  local output
  output="$(nigiri rpc "$@")"
  [ -n "$output" ] || return 1
  printf '%s\n' "$output"
}

mine() {
  rpc generatetoaddress "$1" "$(rpc --rpcwallet=sender getnewaddress)" >/dev/null
}

faucet_funded() {
  local height
  height="$(rpc getblockcount 2>/dev/null)" || return 1
  [ "$height" -ge "$faucet_blocks" ]
}

reset_nigiri() {
  if ! docker info >/dev/null 2>&1; then
    error "Docker isn't running"
    exit 1
  fi
  info "Resetting nigiri"
  nigiri stop --delete
  nigiri start
  # Wait for Chopsticks to finish, or its blocks would land between ours and change the final height.
  local waited=0
  until faucet_funded; do
    if [ "$waited" -ge 60 ]; then
      error "Chopsticks didn't mine its $faucet_blocks blocks within 60 seconds"
      exit 1
    fi
    sleep 1
    waited=$((waited + 1))
  done
}

reset_nigiri

info "Creating wallets"
rpc createwallet receiver >/dev/null
rpc createwallet sender >/dev/null

info "Mining and sending $amount BTC to receiver"
mine 101
rpc --rpcwallet=sender sendtoaddress "$(rpc --rpcwallet=receiver getnewaddress)" "$amount" >/dev/null
mine 1

success "Height $(rpc getblockcount), sender $(rpc --rpcwallet=sender getbalance) BTC, receiver $(rpc --rpcwallet=receiver getbalance) BTC"
