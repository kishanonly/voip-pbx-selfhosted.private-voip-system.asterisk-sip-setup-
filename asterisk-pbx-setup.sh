#!/bin/bash
# =============================================================
#  Asterisk PBX Setup Script
#  Platform : Ubuntu 22.04 LTS
#  Purpose  : Personal VoIP phone system using Asterisk
#  Usage    : bash asterisk-pbx-setup.sh
# =============================================================

set -e

# =============================================================
# CONFIGURATION — Edit this section to add/remove extensions
# =============================================================
EXTENSIONS=(101 102 103)
DEFAULT_PASSWORD="CHANGE_THIS_PASSWORD"
VOICEMAIL_PIN="1234"
CONFERENCE_ROOM=200
SIP_PORT=5060
RTP_PORT_START=10000
RTP_PORT_END=20000

# =============================================================
# SHARED UTILITIES
# =============================================================

TOTAL_STEPS=7
CURRENT_STEP=0

log_step() {
    CURRENT_STEP=$((CURRENT_STEP + 1))
    echo "[$CURRENT_STEP/$TOTAL_STEPS] $1"
}

manage_service() {
    local service="$1"
    systemctl restart "$service"
    systemctl enable "$service"
}

generate_sip_extension() {
    local ext="$1"
    local password="$2"
    cat <<EOF

[$ext]
type=friend
host=dynamic
secret=$password
context=internal
callerid=User-$ext <$ext>
disallow=all
allow=ulaw
allow=alaw
nat=force_rport,comedia
directmedia=no
canreinvite=no
EOF
}

generate_dialplan_entry() {
    local ext="$1"
    cat <<EOF
exten => $ext,1,Dial(SIP/$ext,30)
exten => $ext,2,VoiceMail($ext@default)
exten => $ext,3,Hangup()

EOF
}

generate_voicemail_entry() {
    local ext="$1"
    local pin="$2"
    echo "$ext => $pin,User-$ext"
}

# =============================================================
# MAIN SCRIPT
# =============================================================

SERVER_IP=$(curl -s ifconfig.me)
echo "Detected Server IP: $SERVER_IP"

# =============================================================
# STEP 1 - System Update
# =============================================================
log_step "Updating system..."
apt-get update -y
apt-get upgrade -y

# =============================================================
# STEP 2 - Install Asterisk & Fail2Ban
# =============================================================
log_step "Installing Asterisk and Fail2Ban..."
DEBIAN_FRONTEND=noninteractive apt-get install -y asterisk fail2ban

# =============================================================
# STEP 3 - Configure SIP (sip.conf)
# =============================================================
log_step "Configuring SIP extensions..."
cat > /etc/asterisk/sip.conf <<SIPEOF
[general]
context=default
bindport=$SIP_PORT
bindaddr=0.0.0.0
transport=udp
disallow=all
allow=ulaw
allow=alaw
allow=g722
nat=force_rport,comedia
externip=$SERVER_IP
localnet=10.0.0.0/255.255.0.0
directmedia=no
canreinvite=no
strictrtp=no
rtpchecksums=no

; -------------------------------------------------------
; Extensions — auto-generated from EXTENSIONS array
; -------------------------------------------------------
SIPEOF

for ext in "${EXTENSIONS[@]}"; do
    generate_sip_extension "$ext" "$DEFAULT_PASSWORD" >> /etc/asterisk/sip.conf
done

echo "" >> /etc/asterisk/sip.conf
echo "; Add more users by adding extension numbers to EXTENSIONS array" >> /etc/asterisk/sip.conf

# =============================================================
# STEP 4 - Configure Dialplan (extensions.conf)
# =============================================================
log_step "Configuring dialplan..."
cat > /etc/asterisk/extensions.conf <<EXTEOF
[general]
static=yes
writeprotect=no

[internal]
; --- User Extensions (auto-generated) ---
EXTEOF

for ext in "${EXTENSIONS[@]}"; do
    generate_dialplan_entry "$ext" >> /etc/asterisk/extensions.conf
done

cat >> /etc/asterisk/extensions.conf <<EXTEOF
; --- Conference Room ---
exten => $CONFERENCE_ROOM,1,Answer()
exten => $CONFERENCE_ROOM,2,MeetMe($CONFERENCE_ROOM,dq)
exten => $CONFERENCE_ROOM,3,Hangup()
EXTEOF

# =============================================================
# STEP 5 - Configure Voicemail (voicemail.conf)
# =============================================================
log_step "Configuring voicemail..."
cat > /etc/asterisk/voicemail.conf <<VMEOF
[general]
format=wav49|gsm|wav
maxmsg=10
maxsecs=120

[default]
VMEOF

for ext in "${EXTENSIONS[@]}"; do
    generate_voicemail_entry "$ext" "$VOICEMAIL_PIN" >> /etc/asterisk/voicemail.conf
done

echo "; Add more: ext => PIN,Name" >> /etc/asterisk/voicemail.conf

# =============================================================
# STEP 6 - Firewall Setup (UFW)
# =============================================================
log_step "Configuring firewall..."
ufw allow 22/tcp
ufw allow ${SIP_PORT}/udp
ufw allow ${SIP_PORT}/tcp
ufw allow ${RTP_PORT_START}:${RTP_PORT_END}/udp
ufw --force enable

# =============================================================
# STEP 7 - Fail2Ban for Asterisk & SSH
# =============================================================
log_step "Configuring Fail2Ban..."
cat > /etc/fail2ban/jail.local <<F2BEOF
[DEFAULT]
bantime  = 86400
findtime = 600
maxretry = 3
ignoreip = 127.0.0.1/8

[asterisk]
enabled  = true
port     = $SIP_PORT,5061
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

# =============================================================
# Restart Services
# =============================================================
manage_service asterisk
manage_service fail2ban

# =============================================================
# Verify
# =============================================================
echo ""
echo "============================================"
echo " SETUP COMPLETE!"
echo "============================================"
echo " Asterisk Version : $(asterisk -V)"
echo " Server IP        : $SERVER_IP"
echo " SIP Port         : $SIP_PORT"
echo " RTP Ports        : $RTP_PORT_START-$RTP_PORT_END"
echo ""
echo " Extensions Ready : ${EXTENSIONS[*]}"
echo " Conference Room  : $CONFERENCE_ROOM"
echo ""
echo " Asterisk Status  : $(systemctl is-active asterisk)"
echo " Fail2Ban Status  : $(systemctl is-active fail2ban)"
echo " Firewall Status  : $(ufw status | head -1)"
echo "============================================"
echo ""
echo " NEXT STEP: Edit passwords in /etc/asterisk/sip.conf"
echo " Change all $DEFAULT_PASSWORD to strong passwords"
echo " Then run: asterisk -rx 'sip reload'"
echo "============================================"
