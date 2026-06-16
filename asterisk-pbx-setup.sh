#!/bin/bash
# =============================================================
#  Asterisk PBX Setup Script
#  Platform : Ubuntu 22.04 LTS
#  Purpose  : Personal VoIP phone system using Asterisk
#  Usage    : bash asterisk-pbx-setup.sh
# =============================================================

set -euo pipefail

LOG_FILE="/var/log/asterisk-pbx-setup.log"

log_info() {
    echo "$1"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] INFO: $1" >> "$LOG_FILE"
}

log_error() {
    echo "ERROR: $1" >&2
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: $1" >> "$LOG_FILE"
}

cleanup_on_error() {
    local exit_code=$?
    local line_number=${1:-unknown}
    log_error "Script failed at line $line_number with exit code $exit_code"
    log_error "Check $LOG_FILE for details"
    exit "$exit_code"
}

trap 'cleanup_on_error ${LINENO}' ERR

# =============================================================
# PRE-FLIGHT CHECKS
# =============================================================
if [[ $EUID -ne 0 ]]; then
    log_error "This script must be run as root (use sudo)"
    exit 1
fi

for cmd in curl apt-get systemctl; do
    if ! command -v "$cmd" &>/dev/null; then
        log_error "Required command not found: $cmd"
        exit 1
    fi
done

touch "$LOG_FILE" 2>/dev/null || {
    log_error "Cannot write to log file: $LOG_FILE"
    exit 1
}

# =============================================================
# STEP 1 - Detect Server IP
# =============================================================
log_info "[1/8] Detecting server IP..."
SERVER_IP=$(curl -s --max-time 10 ifconfig.me) || {
    log_error "Failed to detect server IP (curl to ifconfig.me failed)"
    log_error "Check your internet connection or set SERVER_IP manually"
    exit 1
}

if [[ -z "$SERVER_IP" ]]; then
    log_error "Server IP detection returned empty result"
    log_error "Set SERVER_IP manually and re-run, or check network connectivity"
    exit 1
fi

if ! [[ "$SERVER_IP" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    log_error "Invalid server IP detected: '$SERVER_IP'"
    exit 1
fi

log_info "Detected Server IP: $SERVER_IP"

# =============================================================
# STEP 2 - System Update
# =============================================================
log_info "[2/8] Updating system..."
if ! apt-get update -y >> "$LOG_FILE" 2>&1; then
    log_error "apt-get update failed — check network and sources list"
    exit 1
fi

if ! apt-get upgrade -y >> "$LOG_FILE" 2>&1; then
    log_error "apt-get upgrade failed — check $LOG_FILE for details"
    exit 1
fi

# =============================================================
# STEP 3 - Install Asterisk & Fail2Ban
# =============================================================
log_info "[3/8] Installing Asterisk and Fail2Ban..."
if ! DEBIAN_FRONTEND=noninteractive apt-get install -y asterisk fail2ban >> "$LOG_FILE" 2>&1; then
    log_error "Package installation failed — check $LOG_FILE for details"
    exit 1
fi

if ! command -v asterisk &>/dev/null; then
    log_error "Asterisk binary not found after installation"
    exit 1
fi

# =============================================================
# STEP 4 - Configure SIP (sip.conf)
# =============================================================
log_info "[4/8] Configuring SIP extensions..."

SIP_CONF="/etc/asterisk/sip.conf"
if [[ -f "$SIP_CONF" ]]; then
    cp "$SIP_CONF" "${SIP_CONF}.bak.$(date +%s)" || log_error "Could not backup $SIP_CONF (continuing anyway)"
fi

cat > "$SIP_CONF" << SIPEOF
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
externip=$SERVER_IP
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

if [[ ! -s "$SIP_CONF" ]]; then
    log_error "Failed to write SIP configuration — $SIP_CONF is empty"
    exit 1
fi

# =============================================================
# STEP 5 - Configure Dialplan (extensions.conf)
# =============================================================
log_info "[5/8] Configuring dialplan..."

EXT_CONF="/etc/asterisk/extensions.conf"
if [[ -f "$EXT_CONF" ]]; then
    cp "$EXT_CONF" "${EXT_CONF}.bak.$(date +%s)" || log_error "Could not backup $EXT_CONF (continuing anyway)"
fi

cat > "$EXT_CONF" << EXTEOF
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

if [[ ! -s "$EXT_CONF" ]]; then
    log_error "Failed to write dialplan configuration — $EXT_CONF is empty"
    exit 1
fi

# =============================================================
# STEP 6 - Configure Voicemail (voicemail.conf)
# =============================================================
log_info "[6/8] Configuring voicemail..."

VM_CONF="/etc/asterisk/voicemail.conf"
if [[ -f "$VM_CONF" ]]; then
    cp "$VM_CONF" "${VM_CONF}.bak.$(date +%s)" || log_error "Could not backup $VM_CONF (continuing anyway)"
fi

cat > "$VM_CONF" << VMEOF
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

if [[ ! -s "$VM_CONF" ]]; then
    log_error "Failed to write voicemail configuration — $VM_CONF is empty"
    exit 1
fi

# =============================================================
# STEP 7 - Firewall Setup (UFW)
# =============================================================
log_info "[7/8] Configuring firewall..."

if ! command -v ufw &>/dev/null; then
    log_error "UFW is not installed — install it with: apt-get install ufw"
    exit 1
fi

if ! ufw allow 22/tcp >> "$LOG_FILE" 2>&1; then
    log_error "Failed to add UFW rule for SSH (port 22) — aborting firewall setup to prevent lockout"
    exit 1
fi

ufw allow 5060/udp >> "$LOG_FILE" 2>&1 || log_error "Failed to add UFW rule for SIP UDP/5060 (non-fatal)"
ufw allow 5060/tcp >> "$LOG_FILE" 2>&1 || log_error "Failed to add UFW rule for SIP TCP/5060 (non-fatal)"
ufw allow 10000:20000/udp >> "$LOG_FILE" 2>&1 || log_error "Failed to add UFW rule for RTP range (non-fatal)"

if ! ufw --force enable >> "$LOG_FILE" 2>&1; then
    log_error "Failed to enable UFW firewall"
    exit 1
fi

# =============================================================
# STEP 8 - Fail2Ban for Asterisk & SSH
# =============================================================
log_info "[8/8] Configuring Fail2Ban..."

F2B_CONF="/etc/fail2ban/jail.local"
cat > "$F2B_CONF" << F2BEOF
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

if [[ ! -s "$F2B_CONF" ]]; then
    log_error "Failed to write Fail2Ban configuration — $F2B_CONF is empty"
    exit 1
fi

# =============================================================
# Restart Services
# =============================================================
log_info "Restarting services..."

if ! systemctl restart asterisk; then
    log_error "Failed to restart Asterisk — check: journalctl -u asterisk"
    exit 1
fi

if ! systemctl enable asterisk >> "$LOG_FILE" 2>&1; then
    log_error "Failed to enable Asterisk on boot"
    exit 1
fi

if ! systemctl restart fail2ban; then
    log_error "Failed to restart Fail2Ban — check: journalctl -u fail2ban"
    exit 1
fi

if ! systemctl enable fail2ban >> "$LOG_FILE" 2>&1; then
    log_error "Failed to enable Fail2Ban on boot"
    exit 1
fi

# =============================================================
# Verify
# =============================================================
log_info "Verifying installation..."

ASTERISK_VERSION=$(asterisk -V 2>/dev/null) || ASTERISK_VERSION="UNKNOWN (asterisk -V failed)"
ASTERISK_STATUS=$(systemctl is-active asterisk 2>/dev/null) || ASTERISK_STATUS="UNKNOWN"
FAIL2BAN_STATUS=$(systemctl is-active fail2ban 2>/dev/null) || FAIL2BAN_STATUS="UNKNOWN"
FIREWALL_STATUS=$(ufw status 2>/dev/null | head -1) || FIREWALL_STATUS="UNKNOWN"

if [[ "$ASTERISK_STATUS" != "active" ]]; then
    log_error "Asterisk is not running (status: $ASTERISK_STATUS)"
    log_error "Debug with: journalctl -u asterisk --no-pager -n 50"
    exit 1
fi

if [[ "$FAIL2BAN_STATUS" != "active" ]]; then
    log_error "Fail2Ban is not running (status: $FAIL2BAN_STATUS)"
    log_error "Debug with: journalctl -u fail2ban --no-pager -n 50"
    exit 1
fi

echo ""
echo "============================================"
echo " SETUP COMPLETE!"
echo "============================================"
echo " Asterisk Version : $ASTERISK_VERSION"
echo " Server IP        : $SERVER_IP"
echo " SIP Port         : 5060"
echo " RTP Ports        : 10000-20000"
echo ""
echo " Extensions Ready : 101, 102, 103"
echo " Conference Room  : 200"
echo ""
echo " Asterisk Status  : $ASTERISK_STATUS"
echo " Fail2Ban Status  : $FAIL2BAN_STATUS"
echo " Firewall Status  : $FIREWALL_STATUS"
echo "============================================"
echo ""
echo " NEXT STEP: Edit passwords in /etc/asterisk/sip.conf"
echo " Change all CHANGE_THIS_PASSWORD to strong passwords"
echo " Then run: asterisk -rx 'sip reload'"
echo "============================================"
echo ""
echo " Full setup log: $LOG_FILE"
echo "============================================"

log_info "Setup completed successfully"
