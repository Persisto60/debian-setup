# Changelog

## 2026-12-04

- **Home Assistant shares (section 60):** the HA Samba add-on's `config`, `share`, `media` and `backup` shares are mounted at `/mnt/HA-*`. They use their own credentials file, `/etc/samba/credentials-ha`. Any CIFS share can now name its own credentials file, and shares with no server IP set are skipped.
- **Local drives (section 50):** `HOME_UUID`, `MEDIA_UUID` and `PRIV_UUID` are replaced by a `LOCAL_MOUNTS` list that can hold any number of drives, ext4 or NTFS. Only the mount points listed are created. The P7530's list has the 1 TB NVMe on `/mnt/media` and `Win_Data_Shared` on `/mnt/Win_Data_Shared`, and there is no longer a local `/mnt/private` on it.
- **Dual boot (section 20):** a new `DUAL_BOOT` setting, set to "yes" on the Z640 and P7530. When it's on, the script installs `os-prober` and sets `GRUB_DISABLE_OS_PROBER=false` so that GRUB lists Windows, and moves debian back to first place in the UEFI boot order.
- **Flameshot (section 99):** added the full explanation of `--clipboard --accept-on-select` to the script. Flameshot is now reinstalled if section 70 was skipped or failed. Ownership of each file is now set explicitly.
- **GitHub:** the scripts moved to github.com/Persisto60/debian-setup, so the download link is now permanent. The README has been updated.
- **Speed:** section 99 no longer runs `chown -R` on the whole home folder, which could be slow on a large `/home`.

## 2026-12-03

- **Fix:** section 60 stopped with `/etc/samba/credentials-cifs: No such file or directory`. `/etc/samba` only exists after Samba is installed in section 80, so section 60 now creates it.
- **New:** `sudo ./setup.sh 60+` runs one section and every section after it.
- **README:** files are now fetched from Google Drive with `wget` (fixed link). git isn't needed for the bootstrap.

## 2026-12-02

Restructured from the single `20260916_post_install` script into shared sections and per-machine config files. The P7530 is added.

**Fixes for issues seen on the P7530:**
- **Clock:** `systemd-timesyncd` is now installed explicitly and set to use fr.pool.ntp.org. `set-local-rtc 0` is forced and the BIOS clock is written in UTC once NTP has synced. Before this, time sync could sit "Idle" without ever syncing.
- **NumLock:** it is now also switched on after login, in the Cinnamon autostart, as well as at the LightDM login screen.
- **Networking (laptops):** NetworkManager is now installed explicitly, because with Recommends disabled it can be missing. `/etc/network/interfaces` is reduced to loopback only, which fixes eno1 showing as "unmanaged".
- **Dock:** the dock's Ethernet now uses the built-in port's MAC (8c:04:ba:02:bf:4c), so the Freebox gives the same lease (.34) whether you use the dock or a direct cable.

**Other fixes:**
- **NVIDIA on laptops:** a new `nvidia-laptop` profile. It does not write the xorg file that forces the nvidia driver, which could break the internal screen on Optimus. In hybrid mode it adds an `nvrun` command and also warns if Secure Boot is on.
- **Firmware:** it is now detected automatically. Debian 13 split the Intel GPU firmware into `firmware-intel-graphics`. `firmware-iwlwifi` and `firmware-realtek` are also covered.
- **sysctl:** the `vm.dirty_*` tuning moved to `/etc/sysctl.d/90-io-tuning.conf`. Debian 13 no longer reads `/etc/sysctl.conf`, and the settings used to be duplicated on every re-run.
- **Re-runs:** `gpg --dearmor` now uses `--batch --yes`, so running the script again no longer aborts in the apps section.
- **Samba binding:** Samba now binds to the LAN subnet (192.168.0.0/24) instead of an interface name. This works with eno1, the dock or Wi-Fi.
- **Media/Private shares:** these are exported only on machines where `SAMBA_SHARE_MEDIA_PRIVATE=yes`.
- **CIFS mounts:** new mounts of the Z640/Z420 shares, using automount so the machine doesn't hang at boot when it's away from home. A machine skips its own shares.
- **Firewall:** the ports opened now follow each machine's roles.
