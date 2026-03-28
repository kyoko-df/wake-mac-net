#!/bin/bash

set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  wake-mac.sh -m MAC_ADDRESS -a TARGET_IP -u SSH_USER [options]

Required:
  -m MAC_ADDRESS   Target Mac MAC address, e.g. AA:BB:CC:DD:EE:FF
  -a TARGET_IP     Target Mac LAN IP address
  -u SSH_USER      SSH username on the target Mac

Optional:
  -p PORT          Wake-on-LAN UDP port (default: 9)
  -w WAIT_SECONDS  Seconds to wait for SSH to come up (default: 90)
  -t DISPLAY_SECS  Seconds to keep the display awake (default: 60)
  -s SSH_PORT      SSH port on target Mac (default: 22)
  -n               Only send Wake-on-LAN packet, skip SSH/display wake
  -h               Show this help

Examples:
  wake-mac.sh -m AA:BB:CC:DD:EE:FF -a 192.168.1.23 -u alice
  wake-mac.sh -m AA-BB-CC-DD-EE-FF -a 192.168.1.23 -u alice -t 120
  wake-mac.sh -m AA:BB:CC:DD:EE:FF -a 192.168.1.23 -u alice -n
EOF
}

mac_address=""
target_ip=""
ssh_user=""
wol_port=9
wait_seconds=90
display_seconds=60
ssh_port=22
wol_only=0

while getopts ":m:a:u:p:w:t:s:nh" opt; do
  case "$opt" in
    m) mac_address="$OPTARG" ;;
    a) target_ip="$OPTARG" ;;
    u) ssh_user="$OPTARG" ;;
    p) wol_port="$OPTARG" ;;
    w) wait_seconds="$OPTARG" ;;
    t) display_seconds="$OPTARG" ;;
    s) ssh_port="$OPTARG" ;;
    n) wol_only=1 ;;
    h)
      usage
      exit 0
      ;;
    :)
      echo "Missing value for option: -$OPTARG" >&2
      usage >&2
      exit 1
      ;;
    \?)
      echo "Unknown option: -$OPTARG" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ -z "$mac_address" || -z "$target_ip" || -z "$ssh_user" ]]; then
  echo "Missing required arguments." >&2
  usage >&2
  exit 1
fi

if ! [[ "$wol_port" =~ ^[0-9]+$ && "$wait_seconds" =~ ^[0-9]+$ && "$display_seconds" =~ ^[0-9]+$ && "$ssh_port" =~ ^[0-9]+$ ]]; then
  echo "Port and timeout values must be integers." >&2
  exit 1
fi

normalized_mac="${mac_address//-/:}"
if ! [[ "$normalized_mac" =~ ^([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}$ ]]; then
  echo "Invalid MAC address: $mac_address" >&2
  exit 1
fi

send_magic_packet() {
  perl -MSocket -e '
    my ($mac, $ip, $port) = @ARGV;
    my @octets = split /:/, $mac;
    my $hwaddr = pack("C6", map { hex($_) } @octets);
    my $packet = ("\xFF" x 6) . ($hwaddr x 16);

    socket(my $sock, PF_INET, SOCK_DGRAM, getprotobyname("udp")) or die "socket: $!";
    setsockopt($sock, SOL_SOCKET, SO_BROADCAST, 1) or die "setsockopt: $!";
    my $dest = sockaddr_in($port, inet_aton($ip));
    send($sock, $packet, 0, $dest) or die "send: $!";
  ' "$normalized_mac" "$target_ip" "$wol_port"
}

wait_for_ssh() {
  local deadline=$((SECONDS + wait_seconds))

  while (( SECONDS < deadline )); do
    if ssh \
      -o BatchMode=yes \
      -o ConnectTimeout=5 \
      -o StrictHostKeyChecking=accept-new \
      -p "$ssh_port" \
      "$ssh_user@$target_ip" "exit" >/dev/null 2>&1; then
      return 0
    fi
    sleep 3
  done

  return 1
}

wake_display() {
  ssh \
    -o BatchMode=yes \
    -o ConnectTimeout=5 \
    -o StrictHostKeyChecking=accept-new \
    -p "$ssh_port" \
    "$ssh_user@$target_ip" \
    "caffeinate -u -t $display_seconds"
}

echo "Sending Wake-on-LAN packet to $target_ip ($normalized_mac) on UDP port $wol_port..."
send_magic_packet
echo "Magic packet sent."

if (( wol_only == 1 )); then
  echo "Skipping SSH/display wake because -n was provided."
  exit 0
fi

echo "Waiting up to $wait_seconds seconds for SSH on $target_ip:$ssh_port..."
if ! wait_for_ssh; then
  echo "Target Mac did not become reachable over SSH in time." >&2
  echo "Check: Wake for network access, Remote Login, IP/MAC correctness, and same-LAN reachability." >&2
  exit 1
fi

echo "SSH is up. Waking the display for $display_seconds seconds..."
wake_display
echo "Done."
