#!/usr/bin/env bash
#
# nbt-wireless-tune.sh — measure and tune wireless CarPlay connect time on the NBT.
#
# Why this exists: wireless CarPlay on the NBT connects in ~32-34s (coding-off baseline).
# Static source analysis of nbt-wireless v2026.12.25 found the time splits into:
#   - ~5-12s  iPhone rejoining the car's Bluetooth + one poll  (Apple/BMW, not ours)
#   - ~6-8s   a dead wait our code does ONLY when BTAS_IAP is un-coded  (removable: code BTAS_IAP=aktiv)
#   - rest    host nbt_carplay init + Apple Wi-Fi/iAP2 join  (unbounded from source — MEASURE it)
# This tool measures that "rest" per-step, so we know whether anything chaseable is left
# or the connection is already at its practical floor.
#
# The NBT runs an old SSH server; modern macOS OpenSSH refuses its kex/host-key/ciphers
# unless the legacy algorithms below are allowed. (The GUI app sidesteps this with russh.)
#
# Usage:
#   tools/nbt-wireless-tune.sh [host] measure   # pull wifi.log + bt.log, print per-step durations
#   tools/nbt-wireless-tune.sh [host] logs      # pull every wireless/host log to a dated folder
#   tools/nbt-wireless-tune.sh [host] faster    # set IDLE=5 -> IDLE=2 in the installed controller (~1.5s)
#   tools/nbt-wireless-tune.sh [host] stock     # revert IDLE back to 5
#
#   host defaults to 169.254.199.99 (DEFAULT_HOST). Password: type it once when prompted,
#   or export NBT_PASSWORD and install `sshpass` to skip the prompt. Default pw: ts&SK412
#
# Note: `faster` edits a file the app installs from upstream unchanged, so a later
# re-Install of the wireless add-on reverts it — just run `faster` again after.

set -euo pipefail

HOST="${1:-169.254.199.99}"
CMD="${2:-measure}"
USER_NAME="root"

# Remote paths (nbt-wireless v2026.12.25).
H="/var/opt/hmi/data/rw/NbtAndroidAutoRT/nbt-wireless"   # installed controller + kept bundles
RAM="/fs/ram3/nbt-wl"                                     # live logs (RAM; gone on NBT restart)
HOSTRAM="/fs/ram3/nbt-aa-native"                          # host nbt_carplay / native_service logs

# Legacy SSH algorithms the NBT's old server needs, plus connection multiplexing so the
# password is asked only once per run.
SSHOPTS=(
  -o StrictHostKeyChecking=no
  -o UserKnownHostsFile=/dev/null
  -o KexAlgorithms=+diffie-hellman-group1-sha1,diffie-hellman-group14-sha1,diffie-hellman-group-exchange-sha1
  -o HostKeyAlgorithms=+ssh-rsa,ssh-dss
  -o PubkeyAcceptedAlgorithms=+ssh-rsa
  -o Ciphers=+aes128-cbc,3des-cbc,aes256-cbc
  -o MACs=+hmac-sha1
  -o ConnectTimeout=10
  -o ControlMaster=auto
  -o ControlPath=/tmp/nbtw-%r@%h:%p
  -o ControlPersist=120
)

# Wrap ssh/scp so NBT_PASSWORD + sshpass are used when available, otherwise ssh prompts.
if [ -n "${NBT_PASSWORD:-}" ] && command -v sshpass >/dev/null 2>&1; then
  SSH() { sshpass -e ssh "${SSHOPTS[@]}" "$@"; }
  SCP() { sshpass -e scp "${SSHOPTS[@]}" "$@"; }
  export SSHPASS="$NBT_PASSWORD"
else
  SSH() { ssh "${SSHOPTS[@]}" "$@"; }
  SCP() { scp "${SSHOPTS[@]}" "$@"; }
fi

open_master() {
  echo "Connecting to $USER_NAME@$HOST (password: ts&SK412 unless changed)..."
  SSH "$USER_NAME@$HOST" true
}

# Print per-step durations from a local wifi.log using the sec.ms timestamp (field $1).
print_timing() {
  local log="$1"
  awk '
    /radio on: MCUFW/            {t5s=$1}
    /announcing "/               {t5e=$1}
    /nbt_carplay is ready:/      {t7e=$1}
    /joined the Wi-Fi: station/  {t9e=$1}
    END{
      if (t5s=="" ){print "  (no connect found in this log — connect once, then re-run)"; exit}
      printf "  step5 AP up (chip+fw+beacon) : %7.3f s\n", t5e-t5s;
      printf "  step7 host nbt_carplay ready : %7.3f s\n", t7e-t5e;
      printf "  step9 iPhone Wi-Fi + iAP2     : %7.3f s\n", t9e-t7e;
      printf "  ---\n";
      printf "  step5+7+9 (begin -> on screen): %7.3f s\n", t9e-t5s;
    }' "$log"
}

case "$CMD" in
  measure)
    open_master
    out="./nbt-wireless-logs/$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$out"
    echo "Pulling logs to $out ..."
    SCP "$USER_NAME@$HOST:$RAM/wifi.log" "$out/" 2>/dev/null || echo "  (no wifi.log yet)"
    SCP "$USER_NAME@$HOST:$RAM/bt.log"   "$out/" 2>/dev/null || echo "  (no bt.log yet)"
    echo
    echo "Per-step connect timing (from wifi.log):"
    [ -f "$out/wifi.log" ] && print_timing "$out/wifi.log" || echo "  (no wifi.log — get in car, let CarPlay connect once, re-run)"
    echo
    if [ -f "$out/bt.log" ]; then
      echo "Bluetooth / iAP2 (step 8) from bt.log:"
      grep -E "IAP connected|iAP2 answered|back with IAP" "$out/bt.log" | tail -5 | sed 's/^/  /' || true
    fi
    echo
    echo "Saved: $out  (holds Bluetooth addresses + phone names — keep private)"
    ;;

  logs)
    open_master
    out="./nbt-wireless-logs/$(date +%Y%m%d-%H%M%S)-full"
    mkdir -p "$out"
    echo "Pulling all wireless + host logs to $out ..."
    for p in "$RAM/wifi.log" "$RAM/wifi.log.prev" "$RAM/bt.log" "$RAM/log" \
             "$HOSTRAM/native.log" "$HOSTRAM"/carplay-*.log; do
      SCP "$USER_NAME@$HOST:$p" "$out/" 2>/dev/null || true
    done
    ls -1 "$out" | sed 's/^/  /'
    echo "Saved: $out  (private — Bluetooth addresses + phone names inside)"
    ;;

  faster)
    open_master
    echo "Setting IDLE=5 -> IDLE=2 in $H/wireless.sh ..."
    SSH "$USER_NAME@$HOST" "sed 's/^IDLE=5\$/IDLE=2/' $H/wireless.sh > $H/wireless.sh.tmp && mv $H/wireless.sh.tmp $H/wireless.sh && chmod 700 $H/wireless.sh && grep -n '^IDLE=' $H/wireless.sh"
    echo "Done. Restart the head unit (hold the volume knob until it reboots) for it to take effect."
    ;;

  stock)
    open_master
    echo "Reverting IDLE back to 5 in $H/wireless.sh ..."
    SSH "$USER_NAME@$HOST" "sed 's/^IDLE=2\$/IDLE=5/' $H/wireless.sh > $H/wireless.sh.tmp && mv $H/wireless.sh.tmp $H/wireless.sh && chmod 700 $H/wireless.sh && grep -n '^IDLE=' $H/wireless.sh"
    echo "Done. Restart the head unit for it to take effect."
    ;;

  *)
    echo "usage: $0 [host] {measure|logs|faster|stock}" >&2
    exit 2
    ;;
esac
