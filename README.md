# Asterisk PBX — Personal VoIP Setup

A simple script to set up a **free personal VoIP phone system** on a cloud server using **Asterisk PBX**.

Make calls between your phones over the internet — no monthly calling charges.

---

## What This Sets Up

- Asterisk PBX (open-source telephony engine)
- SIP extensions (101, 102, 103) — expandable to as many as you need
- Internal calling between all extensions
- Conference room (dial 200)
- Voicemail for each extension
- Firewall rules (UFW)
- Fail2Ban — auto-blocks brute force attackers

---

## Requirements

- A cloud server running **Ubuntu 22.04 LTS** (e.g. DigitalOcean, AWS, Vultr)
- Minimum **1GB RAM, 1 vCPU** — $6/month on DigitalOcean is enough
- SSH root access

---

## Quick Start

```bash
# 1. SSH into your server
ssh root@YOUR_SERVER_IP

# 2. Download and run the script
bash asterisk-pbx-setup.sh
```

---

## After Setup — Configure Your Phones

Use any **SIP softphone app** (recommended: **Zoiper** — free on Android & iOS)

| Setting | Value |
|---------|-------|
| SIP Server | `YOUR_SERVER_IP` |
| Port | `5060` |
| Transport | `UDP` |
| Username | `101` (or 102, 103) |
| Password | (auto-generated — shown after setup) |

**Zoiper username format:** `101@YOUR_SERVER_IP`

---

## Adding More Users

Edit `/etc/asterisk/sip.conf` and add a new block (use a strong, unique password):

```ini
[104]
type=friend
host=dynamic
secret=<generate-a-strong-random-password>
context=internal
callerid=User-104 <104>
disallow=all
allow=ulaw
allow=alaw
nat=force_rport,comedia
directmedia=no
canreinvite=no
```

Then add to `/etc/asterisk/extensions.conf`:

```ini
exten => 104,1,Dial(SIP/104,30)
exten => 104,2,VoiceMail(104@default)
exten => 104,3,Hangup()
```

Then reload:

```bash
asterisk -rx 'sip reload'
asterisk -rx 'dialplan reload'
```

---

## Useful Commands

```bash
# Check who is online
asterisk -rx 'sip show peers'

# Restart Asterisk
systemctl restart asterisk

# Check blocked IPs (Fail2Ban)
fail2ban-client status asterisk

# Unblock an IP
fail2ban-client set asterisk unbanip X.X.X.X

# Enter Asterisk CLI
asterisk -r
```

---

## Cost

| Item | Cost |
|------|------|
| Asterisk | Free (open source) |
| Zoiper app | Free |
| Cloud server (1GB) | ~$6/month |
| Internal calls | Free (unlimited) |

---

## Important Notes

- The setup script **auto-generates unique passwords** for each extension and voicemail PIN — save them when displayed
- The conference room (ext 200) requires a PIN, also auto-generated
- Guest/unauthenticated SIP calls are **blocked by default**
- This setup is for **internal calling only** — no calls to mobile/landline numbers
- For external calling, a SIP trunk (e.g. Twilio) is needed separately

---

## Tech Stack

- **OS:** Ubuntu 22.04 LTS
- **PBX:** Asterisk 18.x
- **Security:** Fail2Ban + UFW
- **Client App:** Zoiper (Android/iOS)
