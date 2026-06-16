#!/bin/bash
# =============================================================
#  Asterisk PBX Setup Script
#  Platform : Ubuntu 22.04 LTS
#  Purpose  : Personal VoIP phone system using Asterisk
#  Usage    : bash asterisk-pbx-setup.sh
# =============================================================

set -euo pipefail

# --- Generate unique random passwords for each extension ---
generate_password() { tr -dc 'A-Za-z0-9' </dev/urandom | head -c 16; }
generate_pin()      { tr -dc '0-9'      </dev/urandom | head -c 6;  }

PASS_101=$(generate_password)
PASS_102=$(generate_password)
PASS_103=$(generate_password)
PIN_101=$(generate_pin)
PIN_102=$(generate_pin)
PIN_103=$(generate_pin)
CONF_PIN=$(generate_pin)

SERVER_IP=$(curl -s https://ifconfig.me)

# Basic validation: ensure we got an IP-like string
if ! [[ "$SERVER_IP" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "ERROR: Could not detect a valid public IP. Got: '$SERVER_IP'" >&2
  exit 1
fi
echo "Detected Server IP: $SERVER_IP"

# =============================================================
# STEP 1 - System Update
# =============================================================
echo "[1/6] Updating system..."
apt-get update -y
apt-get upgrade -y

# =============================================================
# STEP 2 - Install Asterisk & Fail2Ban
# =============================================================
echo "[2/6] Installing Asterisk and Fail2Ban..."
DEBIAN_FRONTEND=noninteractive apt-get install -y asterisk fail2ban

# =============================================================
# STEP 3 - Configure SIP (sip.conf)
# =============================================================
echo "[3/6] Configuring SIP extensions..."
cat > /etc/asterisk/sip.conf << SIPEOF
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
strictrtp=yes
rtpchecksums=yes
allowguest=no
alwaysauthreject=yes

; -------------------------------------------------------
; Add your extensions below
; Copy this block and change the number for each user
; -------------------------------------------------------

[101]
type=friend
host=dynamic
secret=$PASS_101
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
secret=$PASS_102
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
secret=$PASS_103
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

# =============================================================
# STEP 4 - Configure Dialplan (extensions.conf)
# =============================================================
echo "[4/6] Configuring dialplan..."
cat > /etc/asterisk/extensions.conf << EXTEOF
[general]
static=yes
writeprotect=yes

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

; --- Conference Room (PIN-protected) ---
exten => 200,1,Answer()
exten => 200,2,MeetMe(200,dqp)
exten => 200,3,Hangup()

; --- Restrictive default context (drops all calls) ---
[default]
exten => _X.,1,NoOp(Dropping unauthenticated call to \${EXTEN})
exten => _X.,n,Hangup()
EXTEOF

# =============================================================
# STEP 5 - Configure Voicemail (voicemail.conf)
# =============================================================
echo "[5/6] Configuring voicemail..."
cat > /etc/asterisk/voicemail.conf << VMEOF
[general]
format=wav49|gsm|wav
maxmsg=10
maxsecs=120

[default]
101 => $PIN_101,User-101
102 => $PIN_102,User-102
103 => $PIN_103,User-103
; Add more: ext => PIN,Name
VMEOF

# =============================================================
# STEP 5b - Configure Conference (meetme.conf)
# =============================================================
echo "[5b/7] Configuring conference room..."
cat > /etc/asterisk/meetme.conf << MEETEOF
[general]

[rooms]
conf => 200,$CONF_PIN
MEETEOF

# =============================================================
# STEP 6 - Firewall Setup (UFW)
# =============================================================
echo "[6/6] Configuring firewall..."
ufw allow 22/tcp
ufw allow 5060/udp
ufw allow 10000:20000/udp
ufw --force enable

# =============================================================
# STEP 7 - Fail2Ban for Asterisk & SSH
# =============================================================
echo "[7/7] Configuring Fail2Ban..."
cat > /etc/fail2ban/jail.local << F2BEOF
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

# =============================================================
# Restart Services
# =============================================================
systemctl restart asterisk
systemctl enable asterisk
systemctl restart fail2ban
systemctl enable fail2ban

# =============================================================
# Verify
# =============================================================
echo ""
echo "============================================"
echo " SETUP COMPLETE!"
echo "============================================"
echo " Asterisk Version : $(asterisk -V)"
echo " Server IP        : $SERVER_IP"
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
echo " Generated SIP Passwords (SAVE THESE):"
echo "   101 : $PASS_101"
echo "   102 : $PASS_102"
echo "   103 : $PASS_103"
echo ""
echo " Voicemail PINs:"
echo "   101 : $PIN_101"
echo "   102 : $PIN_102"
echo "   103 : $PIN_103"
echo ""
echo " Conference PIN : $CONF_PIN"
echo "============================================"
echo " IMPORTANT: Save these credentials now."
echo " They were randomly generated and are not stored elsewhere."
echo "============================================"
