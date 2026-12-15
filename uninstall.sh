#!/bin/bash
# Удаление hid-turing из системы.
set -euo pipefail

if [ "${EUID:-$(id -u)}" -ne 0 ]; then
    echo "Запустите через sudo: sudo $0" >&2
    exit 1
fi

NAME=hid-turing
VER=1.0
KVER="$(uname -r)"
DRV=/sys/bus/hid/drivers

echo "==> Отключение устройств от hid-turing"
for p in /sys/bus/hid/devices/0003:3866:F106.*; do
    [ -d "$p" ] || continue
    d="$(basename "$p")"
    if [ -e "$p/driver" ]; then
        cur="$(basename "$(readlink -f "$p/driver")")"
        if [ "$cur" = "hid-turing" ] && [ -e "$DRV/hid-turing/$d" ]; then
            echo -n "$d" > "$DRV/hid-turing/unbind" 2>/dev/null || true
        fi
    fi
done

if lsmod | awk '{print $1}' | grep -qx 'hid_turing'; then
    rmmod hid_turing || true
fi

echo "==> Удаление конфигурации"
rm -f /etc/modules-load.d/hid-turing.conf
rm -f /etc/udev/rules.d/99-hid-turing.rules
rm -rf /usr/local/lib/hid-turing
udevadm control --reload-rules 2>/dev/null || true

if command -v dkms >/dev/null 2>&1; then
    dkms remove -m "$NAME" -v "$VER" --all >/dev/null 2>&1 || true
fi
rm -rf "/usr/src/${NAME}-${VER}"
rm -f "/usr/lib/modules/${KVER}/extra/hid-turing.ko"
depmod -a "$KVER"

echo "==> Возврат устройств к hid-generic"
for p in /sys/bus/hid/devices/0003:3866:F106.*; do
    [ -d "$p" ] || continue
    d="$(basename "$p")"
    if [ ! -e "$p/driver" ]; then
        echo -n "$d" > "$DRV/hid-generic/bind" 2>/dev/null || true
    fi
done

echo "==> Готово, hid-turing удалён."
