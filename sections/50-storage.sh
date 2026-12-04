# =================================================================
# 50 - LOCAL STORAGE: extra drives (by UUID), TRIM
# Version: 2026-12-02
# =================================================================

log "Setting up local drives and mount points..."
# Old "mask home.mount" advice breaks services working under /home.
systemctl unmask home.mount 2>/dev/null || true

mkdir -p /mnt/media /mnt/private /media/cdrom0
cp /etc/fstab /etc/fstab.bak

add_fstab_uuid() {   # uuid mountpoint
    if [ -n "$1" ] && ! grep -q "$1" /etc/fstab; then
        echo "UUID=$1 $2 ext4 noatime,defaults,nofail,x-systemd.device-timeout=5 0 2" >> /etc/fstab
        log "  added $2 to fstab"
    fi
}
add_fstab_uuid "$HOME_UUID"  /home
add_fstab_uuid "$MEDIA_UUID" /mnt/media     # NTFS: use ntfs3 + uid=1000,gid=1000
add_fstab_uuid "$PRIV_UUID"  /mnt/private

systemctl daemon-reload
mount -a || true

# Weekly TRIM for SSD/NVMe
systemctl enable --now fstrim.timer

# Ownership of the data drives (background - can be slow on big drives)
(
    chown -R "$TARGET_USER:$TARGET_USER" /mnt/media /mnt/private 2>/dev/null || true
    chmod -R 775 /mnt/media /mnt/private 2>/dev/null || true
) & disown
