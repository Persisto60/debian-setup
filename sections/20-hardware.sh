# =================================================================
# 20 - HARDWARE-SPECIFIC FIXES (by HW_PROFILE in machines/*.conf)
# Version: 2026-12-04
# =================================================================

case "$HW_PROFILE" in
hp-z)
    log "Applying HP Z-series ACPI shutdown fixes..."
    if ! grep -q "reboot=pci" /etc/default/grub; then
        cp /etc/default/grub /etc/default/grub.bak
        sed -i 's/GRUB_CMDLINE_LINUX_DEFAULT="/GRUB_CMDLINE_LINUX_DEFAULT="acpi=force reboot=pci pci=noaer /' /etc/default/grub
        update-grub
    fi
    # Modules causing shutdown hangs / hp_bioscfg console flood (Z640)
    cat > /etc/modprobe.d/hp-workstation-fixes.conf <<'EOF'
blacklist gspca_vc032x
blacklist hp_bioscfg
blacklist hp_wmi
EOF
    update-initramfs -u
    ;;
dell-laptop)
    log "Dell laptop: no extra kernel fixes needed."
    # Place for laptop-only tweaks later (power management, etc.)
    ;;
*)
    log "No hardware profile fixes for '$HW_PROFILE'."
    ;;
esac

# --- Dual boot with Windows (DUAL_BOOT=yes in machines/*.conf) ---
# Debian 13's GRUB doesn't look for other systems by default, and
# os-prober is only a Recommend (Recommends are switched off).
if [ "${DUAL_BOOT:-no}" = "yes" ]; then
    log "Dual boot: enabling os-prober so GRUB lists Windows..."
    apt install -y os-prober
    mkdir -p /etc/default/grub.d
    echo 'GRUB_DISABLE_OS_PROBER=false' > /etc/default/grub.d/os-prober.cfg
    update-grub

    # Installing Windows (or a big Windows update) puts Windows Boot
    # Manager first in the UEFI order, so GRUB never shows. Put debian
    # back in front, keeping the rest of the order.
    DEB_ENTRY=$(efibootmgr | sed -nE 's/^Boot([0-9A-Fa-f]{4})\*? debian.*/\1/p' | head -1)
    CUR_ORDER=$(efibootmgr | sed -nE 's/^BootOrder: //p')
    if [ -n "$DEB_ENTRY" ] && [ -n "$CUR_ORDER" ] && [ "${CUR_ORDER%%,*}" != "$DEB_ENTRY" ]; then
        NEW_ORDER="$DEB_ENTRY,$(echo "$CUR_ORDER" | tr ',' '\n' | grep -vx "$DEB_ENTRY" | paste -sd,)"
        efibootmgr -o "${NEW_ORDER%,}" >/dev/null
        log "  UEFI boot order: $CUR_ORDER -> ${NEW_ORDER%,} (debian first)"
    fi
    log "  Windows side: set RealTimeIsUniversal=1 and turn off Fast Startup."
fi

# Informational only: EFI boot entries, handy to compare later.
log "Current EFI boot entries (informational):"
efibootmgr || true
