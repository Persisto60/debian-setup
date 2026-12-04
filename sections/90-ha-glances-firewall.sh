# =================================================================
# 90 - GROUPS, HOME ASSISTANT SHUTDOWN, GLANCES, FIREWALL
# Version: 2026-12-02
# =================================================================

log "User groups..."
usermod -aG sudo,lpadmin,lp,scanner,cdrom "$TARGET_USER"

if [ "$ENABLE_GLANCES" = "yes" ]; then
    log "Passwordless shutdown for Home Assistant (via SSH)..."
    echo "$TARGET_USER ALL=(ALL) NOPASSWD: /sbin/shutdown, /sbin/poweroff, /sbin/reboot" \
        > "/etc/sudoers.d/$TARGET_USER-shutdown"
    chmod 0440 "/etc/sudoers.d/$TARGET_USER-shutdown"

    # Pete's Glances fork (UserIdle plugin read via the X11 session).
    # Installed once; upgrade by hand with install_glances.sh.
    GLANCES_DIR="$USER_HOME/glances-prod"
    GLANCES_REPO="https://github.com/Persisto60/glances.git"
    if [ ! -d "$GLANCES_DIR/venv" ]; then
        log "First-time install of the Glances fork..."
        sudo -u "$TARGET_USER" git clone "$GLANCES_REPO" "$GLANCES_DIR"
        sudo -u "$TARGET_USER" python3 -m venv "$GLANCES_DIR/venv"
        sudo -u "$TARGET_USER" bash -c "source '$GLANCES_DIR/venv/bin/activate' && pip install -r '$GLANCES_DIR/webui-requirements.txt'"
        sudo -u "$TARGET_USER" bash -c "source '$GLANCES_DIR/venv/bin/activate' && (pip uninstall -y glances || true) && pip install 'git+$GLANCES_REPO'"
        # Starlette 1.0.0 breaks the web UI ('unhashable type: dict')
        sudo -u "$TARGET_USER" bash -c "source '$GLANCES_DIR/venv/bin/activate' && pip install 'starlette<1.0.0'"
    else
        log "Glances already installed at $GLANCES_DIR - skipped."
    fi

    cat > /etc/systemd/system/glances.service <<EOF
# Version: 2026-12-02
[Unit]
Description=Glances with Custom UserIdle Plugin
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=$TARGET_USER
Group=$TARGET_USER
WorkingDirectory=$GLANCES_DIR
ExecStart=$GLANCES_DIR/venv/bin/python3 -m glances -w
Environment="DISPLAY=:0"
Environment="XAUTHORITY=$USER_HOME/.Xauthority"
Restart=always
RestartSec=15

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable glances.service
    systemctl start glances.service || warn "glances.service failed to start - check: systemctl status glances"
fi

log "Firewall..."
if command -v ufw >/dev/null; then
    ufw allow ssh
    [ "$ENABLE_GLANCES" = "yes" ] && ufw allow 61208/tcp   # Glances
    if [ "$SAMBA_SERVER" = "yes" ]; then
        ufw allow Samba
        ufw allow 3702/udp   # wsdd2 WS-Discovery
        ufw allow 3702/tcp
        ufw allow 5357/tcp   # WSD metadata exchange
        ufw allow 5358/tcp
    fi
    ufw --force enable
fi
