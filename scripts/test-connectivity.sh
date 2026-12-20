#!/usr/bin/env bash

set -u

WEB_SERVER="${WEB_SERVER:-192.168.20.10}"
LAN_GATEWAY="${LAN_GATEWAY:-192.168.10.1}"
EXTERNAL_HOST="${EXTERNAL_HOST:-ubuntu.com}"
EXTERNAL_IP="${EXTERNAL_IP:-1.1.1.1}"

PASS=0
FAIL=0
REVIEW=0

pass() {
    printf '[PASS] %s\n' "$1"
    PASS=$((PASS + 1))
}

fail() {
    printf '[FAIL] %s\n' "$1"
    FAIL=$((FAIL + 1))
}

review() {
    printf '[REVIEW] %s\n' "$1"
    REVIEW=$((REVIEW + 1))
}

for tool in curl nc ping getent timeout; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        printf 'Missing dependency: %s\n' "$tool"
        exit 2
    fi
done

printf '\nEnterprise Firewall - Connectivity Tests\n'
printf 'Run from CLIENT01-LAN\n'
printf '========================================\n\n'

# Test 1: DNS resolution
if timeout 10 getent ahostsv4 "$EXTERNAL_HOST" >/dev/null; then
    pass "DNS resolution"
else
    fail "DNS resolution"
fi

# Test 2: HTTP access to the DMZ web server
http_code=$(curl -4 -s --noproxy '*' --max-time 5 \
    -o /dev/null -w '%{http_code}' \
    "http://${WEB_SERVER}")

if [[ "$http_code" == "200" ]]; then
    pass "DMZ HTTP access - status 200"
else
    fail "DMZ HTTP access - status ${http_code}"
fi

# Test 3: External HTTPS access
if curl -4 -fsSI --noproxy '*' --max-time 10 \
    "https://${EXTERNAL_HOST}" >/dev/null 2>&1; then
    pass "External HTTPS access"
else
    fail "External HTTPS access"
fi

# Test 4: SSH restriction
if nc -z -w 3 "$WEB_SERVER" 22 >/dev/null 2>&1; then
    fail "Unexpected SSH access to WEB01"
else
    review "SSH unreachable - confirm firewall logs and SSH listener"
fi

# Test 5: External ICMP restriction
ping -c 3 -W 2 "$EXTERNAL_IP" >/dev/null 2>&1
ping_status=$?

case "$ping_status" in
    0) fail "Unexpected external ICMP response" ;;
    1) review "No ICMP reply - confirm firewall logs" ;;
    *) fail "ICMP test execution error" ;;
esac

# Test 6: Firewall administration port
if nc -z -w 3 "$LAN_GATEWAY" 443 >/dev/null 2>&1; then
    pass "Firewall management TCP port reachable"
else
    fail "Firewall management TCP port unreachable"
fi

printf '\n========================================\n'
printf 'Passed: %d\n' "$PASS"
printf 'Failed: %d\n' "$FAIL"
printf 'Manual review: %d\n' "$REVIEW"
printf '========================================\n'

if (( FAIL > 0 )); then
    exit 1
fi

if (( REVIEW > 0 )); then
    exit 3
fi

exit 0
