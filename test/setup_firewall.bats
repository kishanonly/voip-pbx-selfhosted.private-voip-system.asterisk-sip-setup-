#!/usr/bin/env bats

setup() {
    load 'test_helper/common-setup'
    _common_setup

    # Create a temp dir for mock binaries
    MOCK_BIN="$(mktemp -d)"
    export PATH="$MOCK_BIN:$PATH"

    # Track ufw calls in a log file
    UFW_LOG="$(mktemp)"
    export UFW_LOG

    # Create mock ufw that logs every invocation
    cat > "$MOCK_BIN/ufw" << 'MOCK'
#!/bin/bash
echo "$@" >> "$UFW_LOG"
MOCK
    chmod +x "$MOCK_BIN/ufw"
}

teardown() {
    rm -rf "$MOCK_BIN" "$UFW_LOG"
}

# -----------------------------------------------------------
# setup_firewall — rule verification via mock
# -----------------------------------------------------------

@test "setup_firewall allows SSH on port 22/tcp" {
    run setup_firewall
    assert_success
    run grep "allow 22/tcp" "$UFW_LOG"
    assert_success
}

@test "setup_firewall allows SIP on port 5060/udp" {
    run setup_firewall
    assert_success
    run grep "allow 5060/udp" "$UFW_LOG"
    assert_success
}

@test "setup_firewall allows SIP on port 5060/tcp" {
    run setup_firewall
    assert_success
    run grep "allow 5060/tcp" "$UFW_LOG"
    assert_success
}

@test "setup_firewall allows RTP port range 10000:20000/udp" {
    run setup_firewall
    assert_success
    run grep "allow 10000:20000/udp" "$UFW_LOG"
    assert_success
}

@test "setup_firewall force-enables the firewall" {
    run setup_firewall
    assert_success
    run grep "\-\-force enable" "$UFW_LOG"
    assert_success
}

@test "setup_firewall opens exactly 4 allow rules" {
    run setup_firewall
    assert_success
    local count
    count=$(grep -c "^allow " "$UFW_LOG")
    [ "$count" -eq 4 ]
}

@test "setup_firewall prints step progress message" {
    run setup_firewall
    assert_success
    assert_output --partial "[6/6] Configuring firewall..."
}
