#!/bin/bash
# Turns a fresh Ubuntu 24.04 server into a desktop you open in your browser:
# Xfce, files, Firefox and Docker. Made for Oracle Cloud's free ARM machine;
# also works on x86. Paste it as the cloud-init script when you create the
# instance, or run it on the machine with: sudo bash setup.sh
# Safe to run again. Progress: /var/log/cloud-desktop.log
#
# Nothing is opened to the internet: the desktop only listens on the machine
# itself, and you reach it through SSH (see README.md).
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
	echo "Run it with sudo: sudo bash setup.sh" >&2
	exit 1
fi
exec > >(tee -a /var/log/cloud-desktop.log) 2>&1
trap 'echo "CLOUD DESKTOP FAILED at line $LINENO"' ERR

DESKTOP_USER="${SUDO_USER:-ubuntu}"
[ "$DESKTOP_USER" = root ] && DESKTOP_USER=ubuntu
DESKTOP_HOME="$(getent passwd "$DESKTOP_USER" | cut -d: -f6)"
export DEBIAN_FRONTEND=noninteractive

# Waits for Ubuntu's own first-boot updates instead of failing on their lock.
apt_get() { apt-get -o DPkg::Lock::Timeout=600 -y "$@"; }

echo "== Desktop and Docker"
apt_get update
apt_get install --no-install-recommends \
	xfce4-session xfce4-panel xfwm4 xfdesktop4 xfce4-settings xfce4-terminal \
	thunar mousepad ristretto xarchiver adwaita-icon-theme librsvg2-common fonts-noto-core \
	dbus-x11 at-spi2-core xdg-utils x11-xserver-utils \
	tigervnc-standalone-server tigervnc-tools novnc websockify \
	docker.io docker-compose-v2 docker-buildx \
	ca-certificates curl gnupg openssl unzip
usermod -aG docker "$DESKTOP_USER"
systemctl enable --now docker

# Ubuntu's own Firefox is a snap, which doesn't start in a remote desktop like
# this one, so it comes from Mozilla. The key is checked before it is trusted.
echo "== Browser"
install_firefox() {
	local key fingerprint
	key="$(mktemp)"
	curl -fsSL --retry 3 https://packages.mozilla.org/apt/repo-signing-key.gpg -o "$key" || return 1
	fingerprint="$(gpg --show-keys --with-colons "$key" 2>/dev/null | awk -F: '/^fpr/ {print $10; exit}')"
	if [ "$fingerprint" != 35BAA0B33E9EB396F59CA838C0BA5CE6DC6315A3 ]; then
		echo "Mozilla's key doesn't match its published fingerprint; not using it"
		return 1
	fi
	install -D -m 644 "$key" /etc/apt/keyrings/packages.mozilla.org.asc
	echo "deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.asc] https://packages.mozilla.org/apt mozilla main" \
		> /etc/apt/sources.list.d/mozilla.list
	printf 'Package: *\nPin: origin packages.mozilla.org\nPin-Priority: 1000\n' > /etc/apt/preferences.d/mozilla
	apt_get update && apt_get install --allow-downgrades firefox
}
browser=ok
if ! install_firefox; then
	browser=missing
	rm -f /etc/apt/sources.list.d/mozilla.list /etc/apt/preferences.d/mozilla
	apt_get update
fi

# Any web page open on your laptop could try to talk to the tunnel, so the
# desktop keeps its own password.
echo "== Password"
install -d -m 700 -o "$DESKTOP_USER" -g "$DESKTOP_USER" "$DESKTOP_HOME/.cloud-desktop"
if [ ! -s "$DESKTOP_HOME/.cloud-desktop/password.txt" ]; then
	password="$(openssl rand -hex 4)" # VNC uses 8 characters at most
	(umask 077
		echo "$password" > "$DESKTOP_HOME/.cloud-desktop/password.txt"
		echo "$password" | tigervncpasswd -f > "$DESKTOP_HOME/.cloud-desktop/vnc")
	chown "$DESKTOP_USER:$DESKTOP_USER" "$DESKTOP_HOME"/.cloud-desktop/*
fi

echo "== Services"
cat > /usr/local/bin/cloud-desktop-session <<'EOF'
#!/bin/sh
unset SESSION_MANAGER DBUS_SESSION_BUS_ADDRESS
export XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=XFCE
xset s off
exec dbus-launch --exit-with-session xfce4-session
EOF
chmod 755 /usr/local/bin/cloud-desktop-session

cat > /etc/systemd/system/cloud-desktop.service <<EOF
[Unit]
Description=Cloud desktop
After=network.target

[Service]
User=$DESKTOP_USER
WorkingDirectory=$DESKTOP_HOME
ExecStart=/usr/bin/tigervncserver :1 -fg -localhost yes -geometry 1600x900 -depth 24 -SecurityTypes VncAuth -PasswordFile $DESKTOP_HOME/.cloud-desktop/vnc -xstartup /usr/local/bin/cloud-desktop-session
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

cat > /etc/systemd/system/cloud-desktop-web.service <<'EOF'
[Unit]
Description=Cloud desktop in the browser (this machine only)
After=cloud-desktop.service

[Service]
DynamicUser=yes
ExecStart=/usr/bin/websockify --web /usr/share/novnc 127.0.0.1:6080 127.0.0.1:5901
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable cloud-desktop cloud-desktop-web
systemctl restart cloud-desktop cloud-desktop-web

echo "== Check"
for _ in $(seq 30); do
	if curl -fsS -o /dev/null http://127.0.0.1:6080/vnc.html 2>/dev/null && ss -ltn | grep -q '127.0.0.1:5901 '; then
		if [ "$browser" = missing ]; then
			echo "CLOUD DESKTOP READY, BUT WITHOUT FIREFOX (run this script again to retry)"
		else
			echo "CLOUD DESKTOP READY"
		fi
		exit 0
	fi
	sleep 1
done
echo "The desktop didn't start; look at: journalctl -u cloud-desktop -u cloud-desktop-web"
exit 1
