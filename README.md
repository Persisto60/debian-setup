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

## Re-running one section

```
sudo ./setup.sh 60-network     # just that section
sudo ./setup.sh 30             # prefix works too
sudo ./setup.sh 60+            # section 60 and everything after it
```

Every section can be run again safely.

## Before first use – check

- `config/common.conf` → the CIFS mount point names (`/mnt/Z640-1-Shared` …) should match what you use today.
- `machines/z640.conf` → MEDIA_UUID / PRIV_UUID once the drives are in.
- `machines/m4800.conf` → LAN_IP if it has a Freebox lease.
- Windows (dual-boot machines): registry `RealTimeIsUniversal` = 1 (DWORD) in
  `HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation`.

## Adding a machine

Copy the closest `machines/*.conf`, edit it, and add its BIOS product name to the
`case` block in `setup.sh` (or always run it with `MACHINE=<name>`).
