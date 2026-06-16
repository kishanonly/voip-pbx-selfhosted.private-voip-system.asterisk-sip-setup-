#!/usr/bin/env bats

setup() {
    load 'test_helper/common-setup'
    _common_setup
}

# -----------------------------------------------------------
# generate_voicemail_conf — general section
# -----------------------------------------------------------

@test "generate_voicemail_conf outputs [general] section" {
    run generate_voicemail_conf
    assert_success
    assert_line "[general]"
}

@test "generate_voicemail_conf sets format to wav49|gsm|wav" {
    run generate_voicemail_conf
    assert_success
    assert_line "format=wav49|gsm|wav"
}

@test "generate_voicemail_conf sets maxmsg to 10" {
    run generate_voicemail_conf
    assert_success
    assert_line "maxmsg=10"
}

@test "generate_voicemail_conf sets maxsecs to 120" {
    run generate_voicemail_conf
    assert_success
    assert_line "maxsecs=120"
}

# -----------------------------------------------------------
# generate_voicemail_conf — default context
# -----------------------------------------------------------

@test "generate_voicemail_conf defines [default] context" {
    run generate_voicemail_conf
    assert_success
    assert_line "[default]"
}

@test "generate_voicemail_conf defines mailbox for ext 101 with PIN 1234" {
    run generate_voicemail_conf
    assert_success
    assert_line "101 => 1234,User-101"
}

@test "generate_voicemail_conf defines mailbox for ext 102 with PIN 1234" {
    run generate_voicemail_conf
    assert_success
    assert_line "102 => 1234,User-102"
}

@test "generate_voicemail_conf defines mailbox for ext 103 with PIN 1234" {
    run generate_voicemail_conf
    assert_success
    assert_line "103 => 1234,User-103"
}

# -----------------------------------------------------------
# generate_voicemail_conf — completeness
# -----------------------------------------------------------

@test "generate_voicemail_conf defines exactly 3 mailboxes" {
    run generate_voicemail_conf
    assert_success
    local count
    count=$(echo "$output" | grep -cE "^[0-9]+ => ")
    [ "$count" -eq 3 ]
}

@test "generate_voicemail_conf uses consistent PIN across all mailboxes" {
    run generate_voicemail_conf
    assert_success
    local count
    count=$(echo "$output" | grep -c "=> 1234,")
    [ "$count" -eq 3 ]
}
