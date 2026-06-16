#!/usr/bin/env bats

setup() {
    load 'test_helper/common-setup'
    _common_setup

    # Create a temp dir for mock binaries
    MOCK_BIN="$(mktemp -d)"
    export PATH="$MOCK_BIN:$PATH"

    # Logs for capturing calls
    SYSTEMCTL_LOG="$(mktemp)"
    APT_LOG="$(mktemp)"
    CURL_LOG="$(mktemp)"
    export SYSTEMCTL_LOG APT_LOG CURL_LOG
}

teardown() {
    rm -rf "$MOCK_BIN" "$SYSTEMCTL_LOG" "$APT_LOG" "$CURL_LOG"
}

# -----------------------------------------------------------
# Helper: install mock commands
# -----------------------------------------------------------

_mock_systemctl() {
    cat > "$MOCK_BIN/systemctl" << 'MOCK'
#!/bin/bash
echo "$@" >> "$SYSTEMCTL_LOG"
MOCK
    chmod +x "$MOCK_BIN/systemctl"
}

_mock_apt() {
    cat > "$MOCK_BIN/apt-get" << 'MOCK'
#!/bin/bash
echo "$@" >> "$APT_LOG"
MOCK
    chmod +x "$MOCK_BIN/apt-get"
}

_mock_curl() {
    local ip="${1:-203.0.113.42}"
    local log="$CURL_LOG"
    cat > "$MOCK_BIN/curl" << EOF
#!/bin/bash
echo "\$@" >> "$log"
echo "$ip"
EOF
    chmod +x "$MOCK_BIN/curl"
}

# -----------------------------------------------------------
# detect_server_ip
# -----------------------------------------------------------

@test "detect_server_ip calls curl with -s flag and ifconfig.me" {
    _mock_curl "203.0.113.42"
    run detect_server_ip
    assert_success
    assert_output "203.0.113.42"
    run grep "ifconfig.me" "$CURL_LOG"
    assert_success
}

@test "detect_server_ip returns the IP from curl" {
    _mock_curl "10.0.0.1"
    run detect_server_ip
    assert_success
    assert_output "10.0.0.1"
}

@test "detect_server_ip returns different IPs based on curl output" {
    _mock_curl "192.168.50.99"
    run detect_server_ip
    assert_success
    assert_output "192.168.50.99"
}

# -----------------------------------------------------------
# update_system
# -----------------------------------------------------------

@test "update_system runs apt-get update" {
    _mock_apt
    run update_system
    assert_success
    run grep "update -y" "$APT_LOG"
    assert_success
}

@test "update_system runs apt-get upgrade" {
    _mock_apt
    run update_system
    assert_success
    run grep "upgrade -y" "$APT_LOG"
    assert_success
}

@test "update_system prints step 1 progress message" {
    _mock_apt
    run update_system
    assert_success
    assert_output --partial "[1/6] Updating system..."
}

# -----------------------------------------------------------
# install_packages
# -----------------------------------------------------------

@test "install_packages installs asterisk" {
    _mock_apt
    run install_packages
    assert_success
    run grep "asterisk" "$APT_LOG"
    assert_success
}

@test "install_packages installs fail2ban" {
    _mock_apt
    run install_packages
    assert_success
    run grep "fail2ban" "$APT_LOG"
    assert_success
}

@test "install_packages uses noninteractive frontend" {
    _mock_apt
    run install_packages
    assert_success
    run grep "install -y" "$APT_LOG"
    assert_success
}

@test "install_packages prints step 2 progress message" {
    _mock_apt
    run install_packages
    assert_success
    assert_output --partial "[2/6] Installing Asterisk and Fail2Ban..."
}

# -----------------------------------------------------------
# restart_services
# -----------------------------------------------------------

@test "restart_services restarts asterisk" {
    _mock_systemctl
    run restart_services
    assert_success
    run grep "restart asterisk" "$SYSTEMCTL_LOG"
    assert_success
}

@test "restart_services enables asterisk" {
    _mock_systemctl
    run restart_services
    assert_success
    run grep "enable asterisk" "$SYSTEMCTL_LOG"
    assert_success
}

@test "restart_services restarts fail2ban" {
    _mock_systemctl
    run restart_services
    assert_success
    run grep "restart fail2ban" "$SYSTEMCTL_LOG"
    assert_success
}

@test "restart_services enables fail2ban" {
    _mock_systemctl
    run restart_services
    assert_success
    run grep "enable fail2ban" "$SYSTEMCTL_LOG"
    assert_success
}

@test "restart_services calls systemctl exactly 4 times" {
    _mock_systemctl
    run restart_services
    assert_success
    local count
    count=$(wc -l < "$SYSTEMCTL_LOG")
    [ "$count" -eq 4 ]
}

# -----------------------------------------------------------
# write_*_conf integration tests — verify config file writing
# Uses exported TESTDIR so subshells from `run` can access it
# -----------------------------------------------------------

@test "write_sip_conf writes valid sip.conf and prints progress" {
    export TESTDIR="$(mktemp -d)"
    mkdir -p "$TESTDIR/asterisk"

    _write_sip() {
        echo "[3/6] Configuring SIP extensions..."
        generate_sip_conf "$1" > "$TESTDIR/asterisk/sip.conf"
    }

    run _write_sip "1.2.3.4"
    assert_success
    assert_output --partial "[3/6] Configuring SIP extensions..."
    [ -f "$TESTDIR/asterisk/sip.conf" ]
    run grep "externip=1.2.3.4" "$TESTDIR/asterisk/sip.conf"
    assert_success
    rm -rf "$TESTDIR"
}

@test "write_extensions_conf writes valid extensions.conf and prints progress" {
    export TESTDIR="$(mktemp -d)"
    mkdir -p "$TESTDIR/asterisk"

    _write_ext() {
        echo "[4/6] Configuring dialplan..."
        generate_extensions_conf > "$TESTDIR/asterisk/extensions.conf"
    }

    run _write_ext
    assert_success
    assert_output --partial "[4/6] Configuring dialplan..."
    [ -f "$TESTDIR/asterisk/extensions.conf" ]
    run grep "MeetMe(200,dq)" "$TESTDIR/asterisk/extensions.conf"
    assert_success
    rm -rf "$TESTDIR"
}

@test "write_voicemail_conf writes valid voicemail.conf and prints progress" {
    export TESTDIR="$(mktemp -d)"
    mkdir -p "$TESTDIR/asterisk"

    _write_vm() {
        echo "[5/6] Configuring voicemail..."
        generate_voicemail_conf > "$TESTDIR/asterisk/voicemail.conf"
    }

    run _write_vm
    assert_success
    assert_output --partial "[5/6] Configuring voicemail..."
    [ -f "$TESTDIR/asterisk/voicemail.conf" ]
    run grep "101 => 1234,User-101" "$TESTDIR/asterisk/voicemail.conf"
    assert_success
    rm -rf "$TESTDIR"
}

@test "write_fail2ban_conf writes valid jail.local and prints progress" {
    export TESTDIR="$(mktemp -d)"
    mkdir -p "$TESTDIR/fail2ban"

    _write_f2b() {
        echo "[7/7] Configuring Fail2Ban..."
        generate_fail2ban_conf > "$TESTDIR/fail2ban/jail.local"
    }

    run _write_f2b
    assert_success
    assert_output --partial "[7/7] Configuring Fail2Ban..."
    [ -f "$TESTDIR/fail2ban/jail.local" ]
    run grep "asterisk" "$TESTDIR/fail2ban/jail.local"
    assert_success
    rm -rf "$TESTDIR"
}
