# Debian 13 setup – Z640 / Z420 / M4800 / P7530

**Version: 2026-12-04** (replaces `20260916_post_install`)

## Layout

```
setup.sh                 run this – detects the machine, loads its config, runs the sections
config/common.conf       shared: timezone/NTP, LAN subnet, workgroup, CIFS shares
machines/z640.conf       per-machine DATA only: GPU, roles, UUIDs, MACs, IP
machines/z420.conf
machines/m4800.conf
machines/p7530.conf
sections/10-base.sh      repos, core utils, firmware (auto-detected), clock/NTP, home folders
sections/20-hardware.sh  HP Z ACPI/GRUB fixes (hp-z) / laptop placeholder
sections/30-gpu.sh       nvidia-desktop | nvidia-laptop | amd
sections/40-desktop.sh   Cinnamon, LightDM, NumLock at login
sections/50-storage.sh   local drives by UUID, TRIM
sections/60-network.sh   NetworkManager + dock MAC (laptops), CIFS mounts of the other boxes
sections/70-apps.sh      Chrome, VS Code, Claude Desktop, NAPS2, apps, Flatpaks
sections/80-samba-server.sh  printing, Samba server, wsdd2
sections/90-ha-glances-firewall.sh  groups, HA shutdown, Glances fork, ufw
sections/99-user-session.sh  Flameshot key + NumLock after login, cleanup
```

Rule: **code goes in sections, machine differences go in `machines/*.conf`.**
A fix written once applies to all four machines.

## Fresh install

The scripts live on GitHub: https://github.com/Persisto60/debian-setup
The download line below never changes and always gets the latest version.

1. Install Debian 13, reboot, log in as pete.
2. Bootstrap sudo:
   ```
   su -
   apt install sudo wget unzip
   adduser pete sudo
   exit
   ```
   Log out and back in (so the sudo group applies).
3. Download and run:
   ```
   wget -O debian-setup.zip https://github.com/Persisto60/debian-setup/archive/refs/heads/main.zip
   unzip -o debian-setup.zip
   cd debian-setup-main
   chmod +x setup.sh
   sudo ./setup.sh 2>&1 | tee ~/setup-$(date +%Y%m%d-%H%M).log
   ```
   The machine is detected from the BIOS product name. To force it: `sudo MACHINE=p7530 ./setup.sh`
   The script ends with "SETUP COMPLETE"; if not, the log shows where it stopped.
4. Afterwards: `sudo smbpasswd -a pete`, check `/etc/samba/credentials-cifs`, reboot.
5. SSH keys (same keys on every machine) - copy them from the Z640.
   Never put them in this repo, it is public.
   ```
   scp -rp pete@192.168.0.20:.ssh/. ~/.ssh/
   chmod 700 ~/.ssh
   chmod 600 ~/.ssh/id_* ~/.ssh/config ~/.ssh/authorized_keys 2>/dev/null
   chmod 644 ~/.ssh/*.pub ~/.ssh/known_hosts 2>/dev/null
   ```
   Test: `ssh pete@192.168.0.22` logs in without a password.
   Don't copy `/etc/ssh/ssh_host_*` (each machine keeps its own identity).
   On the Z640 itself: skip this step (it is the source).

## Dual boot (P7530, Z640) - install order matters

Lesson from the P7530, 2026-12-04: Windows was installed first and put its
boot files on the *Debian* EFI partition on the other disk; reinstalling
Debian then wiped them (Windows itself stayed intact).

- Windows' disk must have **its own EFI partition**. Check in Debian:
  `lsblk -o NAME,SIZE,FSTYPE,PARTTYPENAME` - the Windows disk should show an
  "EFI System" partition.
- If it's missing, repair from the Windows USB (Repair your computer ->
  Troubleshoot -> Command Prompt):
  ```
  diskpart
  list disk  /  select disk N  /  list volume  /  select volume <Win_Data>
  shrink desired=300
  create partition efi size=260
  format quick fs=fat32 label="EFI"
  assign letter=S
  exit
  bcdboot D:\Windows /s S: /f UEFI      (D: = WIn_Sys's letter in repair mode)
  ```
- Reinstalling Windows later: it will reuse its own EFI partition.
- Reinstalling Debian: choose manual partitioning on the NVMe only; never
  touch the Windows disk. Section 20 (DUAL_BOOT=yes) then adds Windows to
  GRUB and puts debian first in the UEFI boot order.
- On Windows: RealTimeIsUniversal=1 (registry) and Fast Startup off.

## Re-running one section

```
sudo ./setup.sh 60-network     # just that section
sudo ./setup.sh 30             # prefix works too
sudo ./setup.sh 60+            # section 60 and everything after it
```

Every section can be run again safely.

## Before first use – check

- `config/common.conf` → the CIFS mount point names (`/mnt/Z640-1-Shared` …) should match what you use today.
- `machines/*.conf` → LOCAL_MOUNTS: extra local drives (UUIDs from `lsblk -f`).
- `machines/m4800.conf` → LAN_IP if it has a Freebox lease.
- Windows (dual-boot machines): registry `RealTimeIsUniversal` = 1 (DWORD) in
  `HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation`.

## Adding a machine

Copy the closest `machines/*.conf`, edit it, and add its BIOS product name to the
`case` block in `setup.sh` (or always run it with `MACHINE=<name>`).
