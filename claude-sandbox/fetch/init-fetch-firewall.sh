#!/bin/sh
set -eu

# Allow Docker's internal DNS resolver before any blocking.
# NOTE: Docker's embedded DNS currently always uses 127.0.0.11 (IPv4 only).
# If Docker ever adds an IPv6 DNS resolver, an ip6tables rule would be needed
# here as well. Not critical today, but worth noting for future-proofing.
iptables -A OUTPUT -d 127.0.0.11 -p udp --dport 53 -j ACCEPT
iptables -A OUTPUT -d 127.0.0.11 -p tcp --dport 53 -j ACCEPT

# Block all private / internal IP ranges (SSRF protection)
iptables -A OUTPUT -d 10.0.0.0/8     -j REJECT
iptables -A OUTPUT -d 172.16.0.0/12  -j REJECT   # covers Docker bridge networks
iptables -A OUTPUT -d 192.168.0.0/16 -j REJECT
iptables -A OUTPUT -d 127.0.0.0/8    -j REJECT   # loopback (except DNS above)
iptables -A OUTPUT -d 169.254.0.0/16 -j REJECT   # link-local

# IPv6 equivalents
ip6tables -A OUTPUT -d ::1/128   -j REJECT
ip6tables -A OUTPUT -d fc00::/7  -j REJECT

echo "Fetch container SSRF firewall configured"
