#!/bin/bash
# Установщик hid-turing: фикс второй кнопки стилуса Turing Tablet T410.
set -euo pipefail

if [ "${EUID:-$(id -u)}" -ne 0 ]; then
    echo "Запустите через sudo: sudo $0" >&2
    exit 1
fi

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NAME=hid-turing
VER=1.0
KVER="$(uname -r)"
DKMS_SRC="/usr/src/${NAME}-${VER}"
REBIND_DIR=/usr/local/lib/hid-turing
DRV=/sys/bus/hid/drivers

echo "==> Модуль ${NAME} для ядра ${KVER}"

if command -v dkms >/dev/null 2>&1 && [ -d "/lib/modules/${KVER}/build" ]; then
    echo "==> Установка через DKMS"
    if dkms status -m "$NAME" -v "$VER" 2>/dev/null | grep -q .; then
        dkms remove -m "$NAME" -v "$VER" --all >/dev/null 2>&1 || true
    fi
    rm -rf "$DKMS_SRC"
    install -d "$DKMS_SRC"
    install -m644 "$SRC/hid-turing.c" "$SRC/Makefile" "$SRC/dkms.conf" "$DKMS_SRC/"
    dkms add -m "$NAME" -v "$VER"
    dkms install -m "$NAME" -v "$VER"
    depmod -a "$KVER"
else
    echo "==> Сборка без DKMS"
    BUILD_DIR="$(mktemp -d)"
    trap 'rm -rf "$BUILD_DIR"' EXIT
    cp "$SRC/hid-turing.c" "$SRC/Makefile" "$BUILD_DIR/"
    make -C "/lib/modules/${KVER}/build" M="$BUILD_DIR" modules
    install -d "/usr/lib/modules/${KVER}/extra"
    install -m644 "$BUILD_DIR/hid-turing.ko" "/usr/lib/modules/${KVER}/extra/hid-turing.ko"
    depmod -a "$KVER"
fi

echo "==> Автозагрузка, udev-правило и helper"
printf '%s\n' "$NAME" > /etc/modules-load.d/hid-turing.conf
install -d "$REBIND_DIR"
install -m755 "$SRC/rebind.sh" "$REBIND_DIR/rebind.sh"
cat > /etc/udev/rules.d/99-hid-turing.rules <<'EOF'
ACTION=="add", SUBSYSTEM=="hid", KERNEL=="0003:3866:F106.*", RUN+="/usr/local/lib/hid-turing/rebind.sh %k"
EOF
udevadm control --reload-rules 2>/dev/null || true

echo "==> Перезагрузка драйвера для подключённого планшета"
for p in /sys/bus/hid/devices/0003:3866:F106.*; do
    [ -d "$p" ] || continue
    d="$(basename "$p")"
    if [ -e "$p/driver" ]; then
        cur="$(basename "$(readlink -f "$p/driver")")"
        if [ -e "$DRV/$cur/$d" ]; then
            echo -n "$d" > "$DRV/$cur/unbind" 2>/dev/null || true
        fi
    fi
done

if lsmod | awk '{print $1}' | grep -qx 'hid_turing'; then
    rmmod hid_turing || true
fi

modprobe hid-turing
"$REBIND_DIR/rebind.sh" || true

matched=0
for p in /sys/bus/hid/devices/0003:3866:F106.*; do
    [ -d "$p" ] && matched=1
done
if [ "$matched" -eq 0 ]; then
    echo "==> Планшет сейчас не подключён — модуль применится при подключении."
    exit 0
fi

echo "==> Проверка"
found=0
for e in /sys/class/input/event*; do
    n="$(cat "$e/device/name" 2>/dev/null || true)"
    case "$n" in
        *Turing*Pen*)
            found=1
            printf '%s [%s] key=%s\n' "$(basename "$e")" "$n" "$(cat "$e/device/capabilities/key" 2>/dev/null)"
            ;;
    esac
done
if [ "$found" -eq 0 ]; then
    echo "ПРЕДУПРЕЖДЕНИЕ: устройства Pen не найдены. Проверьте dmesg." >&2
    exit 1
fi
echo "==> Готово. Вторая кнопка стилуса должна работать как BTN_STYLUS2."
echo "    После обновления ядра DKMS пересоберёт модуль автоматически."
