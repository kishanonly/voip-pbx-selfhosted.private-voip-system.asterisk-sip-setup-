#!/usr/bin/env bats

setup() {
    load 'test_helper/common-setup'
    _common_setup
}

# -----------------------------------------------------------
# generate_extensions_conf — general section
# -----------------------------------------------------------

@test "generate_extensions_conf outputs [general] section" {
    run generate_extensions_conf
    assert_success
    assert_line "[general]"
}

@test "generate_extensions_conf sets static=yes" {
    run generate_extensions_conf
    assert_success
    assert_line "static=yes"
}

@test "generate_extensions_conf sets writeprotect=no" {
    run generate_extensions_conf
    assert_success
    assert_line "writeprotect=no"
}

# -----------------------------------------------------------
# generate_extensions_conf — internal context
# -----------------------------------------------------------

@test "generate_extensions_conf defines [internal] context" {
    run generate_extensions_conf
    assert_success
    assert_line "[internal]"
}

# -----------------------------------------------------------
# generate_extensions_conf — user extensions dial rules
# -----------------------------------------------------------

@test "generate_extensions_conf dials extension 101 via SIP with 30s timeout" {
    run generate_extensions_conf
    assert_success
    assert_line "exten => 101,1,Dial(SIP/101,30)"
}

@test "generate_extensions_conf routes ext 101 to voicemail on no answer" {
    run generate_extensions_conf
    assert_success
    assert_line "exten => 101,2,VoiceMail(101@default)"
}

@test "generate_extensions_conf hangs up after ext 101 voicemail" {
    run generate_extensions_conf
    assert_success
    assert_line "exten => 101,3,Hangup()"
}

@test "generate_extensions_conf dials extension 102 via SIP with 30s timeout" {
    run generate_extensions_conf
    assert_success
    assert_line "exten => 102,1,Dial(SIP/102,30)"
}

@test "generate_extensions_conf routes ext 102 to voicemail on no answer" {
    run generate_extensions_conf
    assert_success
    assert_line "exten => 102,2,VoiceMail(102@default)"
}

@test "generate_extensions_conf hangs up after ext 102 voicemail" {
    run generate_extensions_conf
    assert_success
    assert_line "exten => 102,3,Hangup()"
}

@test "generate_extensions_conf dials extension 103 via SIP with 30s timeout" {
    run generate_extensions_conf
    assert_success
    assert_line "exten => 103,1,Dial(SIP/103,30)"
}

@test "generate_extensions_conf routes ext 103 to voicemail on no answer" {
    run generate_extensions_conf
    assert_success
    assert_line "exten => 103,2,VoiceMail(103@default)"
}

@test "generate_extensions_conf hangs up after ext 103 voicemail" {
    run generate_extensions_conf
    assert_success
    assert_line "exten => 103,3,Hangup()"
}

# -----------------------------------------------------------
# generate_extensions_conf — conference room
# -----------------------------------------------------------

@test "generate_extensions_conf sets up conference room at extension 200" {
    run generate_extensions_conf
    assert_success
    assert_line "exten => 200,1,Answer()"
}

@test "generate_extensions_conf uses MeetMe for conference room 200" {
    run generate_extensions_conf
    assert_success
    assert_line "exten => 200,2,MeetMe(200,dq)"
}

@test "generate_extensions_conf hangs up after conference room" {
    run generate_extensions_conf
    assert_success
    assert_line "exten => 200,3,Hangup()"
}

# -----------------------------------------------------------
# generate_extensions_conf — completeness
# -----------------------------------------------------------

@test "generate_extensions_conf defines exactly 3 Dial actions" {
    run generate_extensions_conf
    assert_success
    local count
    count=$(echo "$output" | grep -c ",1,Dial(SIP/")
    [ "$count" -eq 3 ]
}

@test "generate_extensions_conf defines exactly 3 VoiceMail actions" {
    run generate_extensions_conf
    assert_success
    local count
    count=$(echo "$output" | grep -c "VoiceMail(")
    [ "$count" -eq 3 ]
}

@test "generate_extensions_conf uses 30 second dial timeout for all extensions" {
    run generate_extensions_conf
    assert_success
    local count
    count=$(echo "$output" | grep -c ",30)")
    [ "$count" -eq 3 ]
}
