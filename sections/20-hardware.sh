# =================================================================
# 20 - HARDWARE-SPECIFIC FIXES (by HW_PROFILE in machines/*.conf)
# Version: 2026-12-02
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

# Informational only: EFI boot entries, handy to compare later.
log "Current EFI boot entries (informational):"
efibootmgr -v || true
