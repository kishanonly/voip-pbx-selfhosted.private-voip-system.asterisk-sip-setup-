#!/bin/bash
# =============================================================
#  Asterisk PBX Setup Script
#  Platform : Ubuntu 22.04 LTS
#  Purpose  : Personal VoIP phone system using Asterisk
#  Usage    : bash asterisk-pbx-setup.sh
# =============================================================

set -e

# =============================================================
# Function: detect_server_ip
# =============================================================
detect_server_ip() {
    curl -s ifconfig.me
}

# =============================================================
# Function: update_system
# =============================================================
update_system() {
    echo "[1/6] Updating system..."
    apt-get update -y
    apt-get upgrade -y
}

# =============================================================
# Function: install_packages
# =============================================================
install_packages() {
    echo "[2/6] Installing Asterisk and Fail2Ban..."
    DEBIAN_FRONTEND=noninteractive apt-get install -y asterisk fail2ban
}

# =============================================================
# Function: generate_sip_conf
#   Args: $1 = SERVER_IP
#   Outputs the sip.conf content to stdout
# =============================================================
generate_sip_conf() {
    local server_ip="${1:?SERVER_IP required}"
    cat << SIPEOF
[general]
context=default
bindport=5060
bindaddr=0.0.0.0
transport=udp
disallow=all
allow=ulaw
allow=alaw
allow=g722
nat=force_rport,comedia
externip=$server_ip
localnet=10.0.0.0/255.255.0.0
directmedia=no
canreinvite=no
strictrtp=no
rtpchecksums=no

; -------------------------------------------------------
; Add your extensions below
; Copy this block and change the number for each user
; -------------------------------------------------------

[101]
type=friend
host=dynamic
secret=CHANGE_THIS_PASSWORD
context=internal
callerid=User-101 <101>
disallow=all
allow=ulaw
allow=alaw
nat=force_rport,comedia
directmedia=no
canreinvite=no

[102]
type=friend
host=dynamic
secret=CHANGE_THIS_PASSWORD
context=internal
callerid=User-102 <102>
disallow=all
allow=ulaw
allow=alaw
nat=force_rport,comedia
directmedia=no
canreinvite=no

[103]
type=friend
host=dynamic
secret=CHANGE_THIS_PASSWORD
context=internal
callerid=User-103 <103>
disallow=all
allow=ulaw
allow=alaw
nat=force_rport,comedia
directmedia=no
canreinvite=no

; Add more users by copying above block (104, 105, etc.)
SIPEOF
}

# =============================================================
# Function: write_sip_conf
#   Args: $1 = SERVER_IP
# =============================================================
write_sip_conf() {
    echo "[3/6] Configuring SIP extensions..."
    generate_sip_conf "$1" > /etc/asterisk/sip.conf
}

# =============================================================
# Function: generate_extensions_conf
#   Outputs the extensions.conf content to stdout
# =============================================================
generate_extensions_conf() {
    cat << EXTEOF
[general]
static=yes
writeprotect=no

[internal]
; --- User Extensions ---
exten => 101,1,Dial(SIP/101,30)
exten => 101,2,VoiceMail(101@default)
exten => 101,3,Hangup()

exten => 102,1,Dial(SIP/102,30)
exten => 102,2,VoiceMail(102@default)
exten => 102,3,Hangup()

exten => 103,1,Dial(SIP/103,30)
exten => 103,2,VoiceMail(103@default)
exten => 103,3,Hangup()

; Add more extensions here (copy above block)

; --- Conference Room ---
exten => 200,1,Answer()
exten => 200,2,MeetMe(200,dq)
exten => 200,3,Hangup()
EXTEOF
}

# =============================================================
# Function: write_extensions_conf
# =============================================================
write_extensions_conf() {
    echo "[4/6] Configuring dialplan..."
    generate_extensions_conf > /etc/asterisk/extensions.conf
}

# =============================================================
# Function: generate_voicemail_conf
#   Outputs the voicemail.conf content to stdout
# =============================================================
generate_voicemail_conf() {
    cat << VMEOF
[general]
format=wav49|gsm|wav
maxmsg=10
maxsecs=120

[default]
101 => 1234,User-101
102 => 1234,User-102
103 => 1234,User-103
; Add more: ext => PIN,Name
VMEOF
}

# =============================================================
# Function: write_voicemail_conf
# =============================================================
write_voicemail_conf() {
    echo "[5/6] Configuring voicemail..."
    generate_voicemail_conf > /etc/asterisk/voicemail.conf
}

# =============================================================
# Function: setup_firewall
# =============================================================
setup_firewall() {
    echo "[6/6] Configuring firewall..."
    ufw allow 22/tcp
    ufw allow 5060/udp
    ufw allow 5060/tcp
    ufw allow 10000:20000/udp
    ufw --force enable
}

# =============================================================
# Function: generate_fail2ban_conf
#   Outputs the jail.local content to stdout
# =============================================================
generate_fail2ban_conf() {
    cat << F2BEOF
[DEFAULT]
bantime  = 86400
findtime = 600
maxretry = 3
ignoreip = 127.0.0.1/8

[asterisk]
enabled  = true
port     = 5060,5061
protocol = udp
filter   = asterisk
logpath  = /var/log/asterisk/messages
maxretry = 3
bantime  = 86400

[sshd]
enabled  = true
port     = 22
filter   = sshd
logpath  = /var/log/auth.log
maxretry = 3
bantime  = 86400
F2BEOF
}

# =============================================================
# Function: write_fail2ban_conf
# =============================================================
write_fail2ban_conf() {
    echo "[7/7] Configuring Fail2Ban..."
    generate_fail2ban_conf > /etc/fail2ban/jail.local
}

# =============================================================
# Function: restart_services
# =============================================================
restart_services() {
    systemctl restart asterisk
    systemctl enable asterisk
    systemctl restart fail2ban
    systemctl enable fail2ban
}

# =============================================================
# Function: print_summary
#   Args: $1 = SERVER_IP
# =============================================================
print_summary() {
    local server_ip="${1:?SERVER_IP required}"
    echo ""
    echo "============================================"
    echo " SETUP COMPLETE!"
    echo "============================================"
    echo " Asterisk Version : $(asterisk -V)"
    echo " Server IP        : $server_ip"
    echo " SIP Port         : 5060"
    echo " RTP Ports        : 10000-20000"
    echo ""
    echo " Extensions Ready : 101, 102, 103"
    echo " Conference Room  : 200"
    echo ""
    echo " Asterisk Status  : $(systemctl is-active asterisk)"
    echo " Fail2Ban Status  : $(systemctl is-active fail2ban)"
    echo " Firewall Status  : $(ufw status | head -1)"
    echo "============================================"
    echo ""
    echo " NEXT STEP: Edit passwords in /etc/asterisk/sip.conf"
    echo " Change all CHANGE_THIS_PASSWORD to strong passwords"
    echo " Then run: asterisk -rx 'sip reload'"
    echo "============================================"
}

# =============================================================
# Main
# =============================================================
main() {
    local SERVER_IP
    SERVER_IP=$(detect_server_ip)
    echo "Detected Server IP: $SERVER_IP"

    update_system
    install_packages
    write_sip_conf "$SERVER_IP"
    write_extensions_conf
    write_voicemail_conf
    setup_firewall
    write_fail2ban_conf
    restart_services
    print_summary "$SERVER_IP"
}

# Only run main when executed directly, not when sourced
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
