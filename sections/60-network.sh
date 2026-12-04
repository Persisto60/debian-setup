# =================================================================
# 60 - NETWORK: NetworkManager (laptops), dock MAC, CIFS client mounts
# Version: 2026-12-03
# =================================================================

# --- NetworkManager (USE_NETWORKMANAGER=yes) ----------------------
if [ "$USE_NETWORKMANAGER" = "yes" ]; then
    log "Installing NetworkManager..."
    # Not pulled in automatically with Recommends disabled.
    apt install -y network-manager network-manager-gnome

    # The Debian installer writes the install-time NIC into
    # /etc/network/interfaces (ifupdown). NetworkManager then leaves it
    # "unmanaged" (that's why eno1 showed unmanaged on the P7530).
    # Reduce the file to loopback only; takes effect at the next reboot,
    # so an SSH session running this script isn't cut.
    IFACES=/etc/network/interfaces
    if [ -f "$IFACES" ] && grep -Eq '^[[:space:]]*(auto|allow-hotplug|iface)[[:space:]]+[^l]' "$IFACES"; then
        cp "$IFACES" "$IFACES.bak-$SETUP_VERSION"
        cat > "$IFACES" <<'EOF'
# Version: 2026-12-02 - all real interfaces are managed by NetworkManager
source /etc/network/interfaces.d/*

auto lo
iface lo inet loopback
EOF
        log "  /etc/network/interfaces reduced to loopback (backup: $IFACES.bak-$SETUP_VERSION)"
    fi
    if compgen -G "/etc/network/interfaces.d/*" >/dev/null; then
        mkdir -p /etc/network/interfaces.d.bak
        mv /etc/network/interfaces.d/* /etc/network/interfaces.d.bak/
        log "  moved /etc/network/interfaces.d/* to /etc/network/interfaces.d.bak/"
    fi
    systemctl enable NetworkManager

    # Dock Ethernet presents the built-in port's MAC -> same Freebox lease.
    # Profile matches the dock by its real MAC, whatever USB name it gets.
    if [ -n "$DOCK_NIC_MAC" ] && [ -n "$BUILTIN_NIC_MAC" ]; then
        DOCK_CON="Wired connection via Dock"
        nmcli connection delete "$DOCK_CON" >/dev/null 2>&1 || true
        nmcli connection add type ethernet con-name "$DOCK_CON" \
            802-3-ethernet.mac-address "$DOCK_NIC_MAC" \
            802-3-ethernet.cloned-mac-address "$BUILTIN_NIC_MAC" \
            ipv4.method auto ipv6.method auto connection.autoconnect yes
        log "  dock profile created: $DOCK_NIC_MAC presents as $BUILTIN_NIC_MAC"
        log "  (don't plug Ethernet into the laptop and the dock at the same time)"
    fi
fi

# --- CIFS client mounts of the other boxes' shares ----------------
log "Setting up CIFS mounts..."
apt install -y cifs-utils

# /etc/samba only exists once Samba is installed (section 80) - create it
mkdir -p "$(dirname "$CIFS_CREDENTIALS")"
if [ ! -f "$CIFS_CREDENTIALS" ]; then
    CIFS_PASS=""
    if [ -t 0 ]; then
        read -r -s -p "Samba password for '$TARGET_USER' on the other machines (Enter to skip): " CIFS_PASS
        echo
    fi
    umask 077
    printf 'username=%s\npassword=%s\n' "$TARGET_USER" "${CIFS_PASS:-CHANGE_ME}" > "$CIFS_CREDENTIALS"
    umask 022
    chmod 600 "$CIFS_CREDENTIALS"
    [ -z "$CIFS_PASS" ] && warn "Edit $CIFS_CREDENTIALS and set the Samba password (sudo micro $CIFS_CREDENTIALS)."
    unset CIFS_PASS
fi

for entry in "${CIFS_SHARES[@]}"; do
    IFS='|' read -r srv share mnt <<< "$entry"
    # Don't mount our own shares
    if [ "$srv" = "$LAN_IP" ] || ip -4 addr | grep -q "inet $srv/"; then
        log "  skipping //$srv/$share (this machine)"
        continue
    fi
    mkdir -p "$mnt"
    if ! grep -q "[[:space:]]${mnt}[[:space:]]" /etc/fstab; then
        echo "//$srv/$share $mnt cifs credentials=$CIFS_CREDENTIALS,uid=$TARGET_UID,gid=$TARGET_GID,iocharset=utf8,noauto,x-systemd.automount,x-systemd.idle-timeout=600,x-systemd.mount-timeout=15,_netdev,nofail 0 0" >> /etc/fstab
        log "  added //$srv/$share -> $mnt"
    fi
done
systemctl daemon-reload
systemctl restart remote-fs.target || true
