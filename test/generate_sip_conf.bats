#!/usr/bin/env bats

setup() {
    load 'test_helper/common-setup'
    _common_setup
}

# -----------------------------------------------------------
# generate_sip_conf — basic structure
# -----------------------------------------------------------

@test "generate_sip_conf outputs [general] section header" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_line "[general]"
}

@test "generate_sip_conf embeds the provided server IP in externip" {
    run generate_sip_conf "10.20.30.40"
    assert_success
    assert_line "externip=10.20.30.40"
}

@test "generate_sip_conf sets bindport to 5060" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_line "bindport=5060"
}

@test "generate_sip_conf sets bindaddr to 0.0.0.0" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_line "bindaddr=0.0.0.0"
}

@test "generate_sip_conf sets transport to udp" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_line "transport=udp"
}

@test "generate_sip_conf disallows all codecs by default in general" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_output --partial "disallow=all"
}

@test "generate_sip_conf allows ulaw, alaw, and g722 codecs" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_output --partial "allow=ulaw"
    assert_output --partial "allow=alaw"
    assert_output --partial "allow=g722"
}

@test "generate_sip_conf sets NAT traversal options" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_output --partial "nat=force_rport,comedia"
}

@test "generate_sip_conf sets localnet to 10.0.0.0/255.255.0.0" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_line "localnet=10.0.0.0/255.255.0.0"
}

@test "generate_sip_conf disables directmedia" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_output --partial "directmedia=no"
}

# -----------------------------------------------------------
# generate_sip_conf — SIP extensions
# -----------------------------------------------------------

@test "generate_sip_conf defines extension 101" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_output --partial "[101]"
}

@test "generate_sip_conf defines extension 102" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_output --partial "[102]"
}

@test "generate_sip_conf defines extension 103" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_output --partial "[103]"
}

@test "generate_sip_conf sets all extensions as type=friend" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    local count
    count=$(echo "$output" | grep -c "type=friend")
    [ "$count" -eq 3 ]
}

@test "generate_sip_conf sets all extensions with host=dynamic" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    local count
    count=$(echo "$output" | grep -c "host=dynamic")
    [ "$count" -eq 3 ]
}

@test "generate_sip_conf sets placeholder password for extensions" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    local count
    count=$(echo "$output" | grep -c "secret=CHANGE_THIS_PASSWORD")
    [ "$count" -eq 3 ]
}

@test "generate_sip_conf sets internal context for all extensions" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    local count
    count=$(echo "$output" | grep -c "context=internal")
    [ "$count" -eq 3 ]
}

@test "generate_sip_conf sets callerid for extension 101" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_output --partial 'callerid=User-101 <101>'
}

@test "generate_sip_conf sets callerid for extension 102" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_output --partial 'callerid=User-102 <102>'
}

@test "generate_sip_conf sets callerid for extension 103" {
    run generate_sip_conf "1.2.3.4"
    assert_success
    assert_output --partial 'callerid=User-103 <103>'
}

# -----------------------------------------------------------
# generate_sip_conf — error handling
# -----------------------------------------------------------

@test "generate_sip_conf fails when no server IP is provided" {
    run generate_sip_conf
    assert_failure
}

@test "generate_sip_conf uses different IPs correctly" {
    run generate_sip_conf "192.168.1.100"
    assert_success
    assert_line "externip=192.168.1.100"
    refute_output --partial "externip=1.2.3.4"
}
