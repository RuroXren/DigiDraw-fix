#!/bin/sh
# Rebind Turing Tablet HID devices to hid-turing.
# Usage: rebind.sh [0003:3866:F106.0006]
# Without arguments scans all matching devices.
set -u
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

DRV=/sys/bus/hid/drivers

rebind_one() {
    d="$1"
    DEV="/sys/bus/hid/devices/$d"

    [ -d "$DEV" ] || return 0
    case "$d" in
        0003:3866:F106.*)
            case "$d" in */*) return 1 ;; esac
            ;;
        *)
            return 1
            ;;
    esac

    cur=""
    if [ -e "$DEV/driver" ]; then
        cur="$(basename "$(readlink -f "$DEV/driver")")"
    fi
    [ "$cur" = "hid-turing" ] && return 0

    modprobe hid-turing 2>/dev/null || return 0

    if [ -n "$cur" ] && [ -e "$DRV/$cur/$d" ]; then
        echo -n "$d" > "$DRV/$cur/unbind" 2>/dev/null || true
    fi

    if [ ! -e "$DEV/driver" ] && [ -e "$DRV/hid-turing/$d" ]; then
        echo -n "$d" > "$DRV/hid-turing/bind" 2>/dev/null || true
    fi
    return 0
}

if [ "$#" -gt 0 ]; then
    rebind_one "$1"
    exit $?
fi

for p in /sys/bus/hid/devices/0003:3866:F106.*; do
    [ -d "$p" ] || continue
    rebind_one "$(basename "$p")" || true
done
exit 0
