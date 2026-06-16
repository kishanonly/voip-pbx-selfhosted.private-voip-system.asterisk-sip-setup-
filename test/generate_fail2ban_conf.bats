#!/usr/bin/env bats

setup() {
    load 'test_helper/common-setup'
    _common_setup
}

# -----------------------------------------------------------
# generate_fail2ban_conf — DEFAULT section
# -----------------------------------------------------------

@test "generate_fail2ban_conf outputs [DEFAULT] section" {
    run generate_fail2ban_conf
    assert_success
    assert_line "[DEFAULT]"
}

@test "generate_fail2ban_conf sets default bantime to 86400 (24h)" {
    run generate_fail2ban_conf
    assert_success
    assert_output --partial "bantime  = 86400"
}

@test "generate_fail2ban_conf sets default findtime to 600 (10min)" {
    run generate_fail2ban_conf
    assert_success
    assert_line "findtime = 600"
}

@test "generate_fail2ban_conf sets default maxretry to 3" {
    run generate_fail2ban_conf
    assert_success
    assert_output --partial "maxretry = 3"
}

@test "generate_fail2ban_conf ignores localhost" {
    run generate_fail2ban_conf
    assert_success
    assert_line "ignoreip = 127.0.0.1/8"
}

# -----------------------------------------------------------
# generate_fail2ban_conf — asterisk jail
# -----------------------------------------------------------

@test "generate_fail2ban_conf defines [asterisk] jail" {
    run generate_fail2ban_conf
    assert_success
    assert_line "[asterisk]"
}

@test "generate_fail2ban_conf enables asterisk jail" {
    run generate_fail2ban_conf
    assert_success
    # Verify enabled=true appears in the output (at least once for asterisk)
    assert_output --partial "enabled  = true"
}

@test "generate_fail2ban_conf protects SIP ports 5060,5061 in asterisk jail" {
    run generate_fail2ban_conf
    assert_success
    assert_line "port     = 5060,5061"
}

@test "generate_fail2ban_conf uses udp protocol for asterisk jail" {
    run generate_fail2ban_conf
    assert_success
    assert_line "protocol = udp"
}

@test "generate_fail2ban_conf uses asterisk filter for asterisk jail" {
    run generate_fail2ban_conf
    assert_success
    assert_line "filter   = asterisk"
}

@test "generate_fail2ban_conf monitors asterisk messages log" {
    run generate_fail2ban_conf
    assert_success
    assert_line "logpath  = /var/log/asterisk/messages"
}

# -----------------------------------------------------------
# generate_fail2ban_conf — sshd jail
# -----------------------------------------------------------

@test "generate_fail2ban_conf defines [sshd] jail" {
    run generate_fail2ban_conf
    assert_success
    assert_line "[sshd]"
}

@test "generate_fail2ban_conf protects SSH port 22 in sshd jail" {
    run generate_fail2ban_conf
    assert_success
    assert_line "port     = 22"
}

@test "generate_fail2ban_conf uses sshd filter for sshd jail" {
    run generate_fail2ban_conf
    assert_success
    assert_line "filter   = sshd"
}

@test "generate_fail2ban_conf monitors auth log for sshd jail" {
    run generate_fail2ban_conf
    assert_success
    assert_line "logpath  = /var/log/auth.log"
}

# -----------------------------------------------------------
# generate_fail2ban_conf — completeness
# -----------------------------------------------------------

@test "generate_fail2ban_conf defines exactly 2 jail sections" {
    run generate_fail2ban_conf
    assert_success
    local count
    count=$(echo "$output" | grep -cE "^\[asterisk\]$|^\[sshd\]$")
    [ "$count" -eq 2 ]
}

@test "generate_fail2ban_conf enables both jails" {
    run generate_fail2ban_conf
    assert_success
    local count
    count=$(echo "$output" | grep -c "enabled  = true")
    [ "$count" -eq 2 ]
}
