# =================================================================
# 30 - GRAPHICS (by GPU_PROFILE in machines/*.conf)
# Version: 2026-12-02
#   nvidia-desktop : Z640 (Quadro P4000), Z420 (Quadro P620)
#   nvidia-laptop  : P7530 (Intel iGPU + Quadro, Optimus or discrete)
#   amd            : M4800 (FirePro)
# =================================================================

nvidia_install() {
    export DEBIAN_FRONTEND=noninteractive
    # Fallback first, so a failed proprietary install still leaves a display.
    apt install -y xserver-xorg-video-nouveau
    if apt install -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" \
        nvidia-driver firmware-nvidia-gsp; then
        log "NVIDIA driver installed."
        dkms autoinstall || true
        return 0
    fi
    warn "nvidia-driver installation failed - continuing with nouveau." \
         "Check the card and whether Debian's driver still supports Pascal."
    dpkg --configure -a || true
    apt --fix-broken install -y || true
    return 1
}

secure_boot_check() {
    if command -v mokutil >/dev/null && mokutil --sb-state 2>/dev/null | grep -qi enabled; then
        warn "Secure Boot is ON: the NVIDIA DKMS module must be signed (MOK)." \
             "Either enrol the DKMS key when prompted at reboot, or disable Secure Boot in the BIOS."
    fi
}

case "$GPU_PROFILE" in
nvidia-desktop)
    log "NVIDIA desktop card: $GPU_INFO"
    if nvidia_install; then
        # High-RAM I/O tuning. Debian 13 no longer reads /etc/sysctl.conf,
        # so it goes in sysctl.d (also no duplicates on re-run).
        cat > /etc/sysctl.d/90-io-tuning.conf <<'EOF'
vm.dirty_ratio = 10
vm.dirty_background_ratio = 5
vm.dirty_expire_centisecs = 3000
EOF
        sysctl --system >/dev/null
        # Anti-tearing under Cinnamon/Muffin - DESKTOPS ONLY (single GPU).
        mkdir -p /etc/X11/xorg.conf.d
        cat > /etc/X11/xorg.conf.d/20-nvidia-composition.conf <<'EOF'
Section "Device"
    Identifier "Nvidia Card"
    Driver "nvidia"
    Option "ForceFullCompositionPipeline" "On"
EndSection
EOF
    fi
    secure_boot_check
    ;;

nvidia-laptop)
    # NO xorg.conf file here: on an Optimus laptop the internal screen is
    # wired to the Intel GPU, and forcing Driver "nvidia" can give a black
    # or broken display. Xorg auto-configures both hybrid and discrete modes.
    rm -f /etc/X11/xorg.conf.d/20-nvidia-composition.conf
    if lspci | grep -iE 'vga' | grep -qi intel && echo "$GPU_INFO" | grep -qi nvidia; then
        GPU_MODE="hybrid"
    else
        GPU_MODE="discrete"
    fi
    log "NVIDIA laptop GPU, BIOS mode detected: $GPU_MODE"
    apt install -y mokutil || true
    if nvidia_install; then
        # Keeps GPU state across suspend/resume (package name may vary).
        apt_install_available nvidia-suspend-common
        if [ "$GPU_MODE" = "hybrid" ]; then
            # Run one program on the NVIDIA GPU:  nvrun <program>
            cat > /usr/local/bin/nvrun <<'EOF'
#!/bin/sh
# Version: 2026-12-02 - run a program on the NVIDIA GPU (PRIME offload)
export __NV_PRIME_RENDER_OFFLOAD=1
export __GLX_VENDOR_LIBRARY_NAME=nvidia
export __VK_LAYER_NV_optimus=NVIDIA_only
exec "$@"
EOF
            chmod 755 /usr/local/bin/nvrun
            log "Hybrid mode: desktop runs on Intel; use 'nvrun <program>' for the NVIDIA GPU."
        fi
    fi
    secure_boot_check
    ;;

amd)
    log "AMD graphics: installing firmware for dual display support..."
    apt install -y firmware-amd-graphics firmware-linux-nonfree \
        xserver-xorg-video-amdgpu xserver-xorg-video-radeon autorandr
    update-initramfs -u
    ;;

*)
    log "No GPU profile - nothing to do."
    ;;
esac
