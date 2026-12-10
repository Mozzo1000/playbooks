#!/bin/bash
# Reboot notification script - deployed by vall (reboot-notify.yml)

REBOOT_FILE="/var/run/reboot-required"
NOTIFICATION_SENT_FILE="/tmp/reboot-notification-sent"
NTFY_TOPIC="{{ ntfy_topic }}"
NTFY_SERVER="https://ntfy.sh"

HOSTNAME=$(hostname)
SERVER_IP=$(hostname -I | awk '{print $1}')

if [ -f "$REBOOT_FILE" ] && [ ! -f "$NOTIFICATION_SENT_FILE" ]; then
    PACKAGES=""
    if [ -f "/var/run/reboot-required.pkgs" ]; then
        PACKAGES=$(cat /var/run/reboot-required.pkgs | tr '\n' ' ')
    fi

    UPTIME=$(uptime -p)

    MESSAGE="Server $HOSTNAME ($SERVER_IP) requires a reboot after recent updates.

Current uptime: $UPTIME
Packages requiring reboot:
$PACKAGES

"

    curl -s -H "Title: $HOSTNAME Restart Required" \
         -H "Priority: high" \
         -H "Tags: warning,server,reboot" \
         -d "$MESSAGE" \
         "$NTFY_SERVER/$NTFY_TOPIC"

    touch "$NOTIFICATION_SENT_FILE"
    logger "Reboot notification sent for packages: $PACKAGES"
fi

# Clear the flag (and confirm) once the reboot is done
if [ ! -f "$REBOOT_FILE" ] && [ -f "$NOTIFICATION_SENT_FILE" ]; then
    rm "$NOTIFICATION_SENT_FILE"

    curl -s -H "Title: ✅ $HOSTNAME Reboot Completed" \
         -H "Priority: low" \
         -H "Tags: success,server" \
         -d "Server $HOSTNAME no longer requires a reboot. System is up to date." \
         "$NTFY_SERVER/$NTFY_TOPIC"
fi
