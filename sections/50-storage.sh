# =================================================================
# 50 - LOCAL STORAGE: extra drives (LOCAL_MOUNTS in machines/*.conf), TRIM
# Version: 2026-12-04
# =================================================================
# Each LOCAL_MOUNTS entry: "UUID|mount point|type|options"
#   ext4 : noatime,defaults,nofail,x-systemd.device-timeout=5
#   NTFS : type ntfs3, options uid=1000,gid=1000,umask=022,windows_names,nofail,...
# Only the mount points listed are created (no empty /mnt/private etc.).
# A UUID already in /etc/fstab is left alone, so re-runs are safe.

log "Setting up local drives..."
# Old "mask home.mount" advice breaks services working under /home.
systemctl unmask home.mount 2>/dev/null || true
mkdir -p /media/cdrom0

if [ ${#LOCAL_MOUNTS[@]} -gt 0 ]; then
    [ -f /etc/fstab.bak-setup ] || cp /etc/fstab /etc/fstab.bak-setup
    for entry in "${LOCAL_MOUNTS[@]}"; do
        IFS='|' read -r uuid mnt fstype opts <<< "$entry"
        [ -n "$uuid" ] || continue
        mkdir -p "$mnt"
        if grep -q "UUID=$uuid" /etc/fstab; then
            log "  $mnt already in fstab"
            continue
        fi
        if ! blkid -U "$uuid" >/dev/null 2>&1; then
            warn "Drive $uuid for $mnt not found - fstab line added anyway (nofail)."
        fi
        pass=0; [ "$fstype" = "ext4" ] && pass=2
        echo "UUID=$uuid $mnt $fstype $opts 0 $pass" >> /etc/fstab
        log "  added $mnt ($fstype) to fstab"
    done
    systemctl daemon-reload
    mount -a || warn "Some drives did not mount - check: sudo mount -a"
    # ext4 drives belong to root when new: give the top folder to the user.
    # (NTFS ownership comes from the uid=/gid= mount options instead.)
    for entry in "${LOCAL_MOUNTS[@]}"; do
        IFS='|' read -r uuid mnt fstype opts <<< "$entry"
        if [ "$fstype" = "ext4" ] && mountpoint -q "$mnt"; then
            chown "$TARGET_USER:$TARGET_USER" "$mnt"
        fi
    done
else
    log "  no extra local drives for this machine."
fi

# Weekly TRIM for SSD/NVMe
systemctl enable --now fstrim.timer
