#!/usr/bin/with-contenv bashio
# ==============================================================================
# GPSD Add-on: run.sh
# Starts gpsd in foreground mode with options from the add-on configuration
# ==============================================================================

declare device
declare baud
declare gpsd_options

# Read add-on options
device=$(bashio::config 'device')
baud=$(bashio::config 'baud')
gpsd_options=$(bashio::config 'gpsd_options')

# Validate the device exists
if [ ! -e "${device}" ]; then
    bashio::log.fatal "GPS device not found: ${device}"
    bashio::log.fatal "Check your device path. Common paths:"
    bashio::log.fatal "  /dev/ttyUSB0"
    bashio::log.fatal "  /dev/ttyACM0"
    bashio::log.fatal "  /dev/serial/by-id/usb-..."
    bashio::exit.nok
fi

# ---------------------------------------------------------------------------
# Diagnostics — helps identify permission/AppArmor/cgroup issues
# ---------------------------------------------------------------------------
bashio::log.info "--- device diagnostics ---"
bashio::log.info "Running as:  $(id)"

# Resolve symlink if applicable
if [ -L "${device}" ]; then
    real_device=$(readlink -f "${device}")
    bashio::log.info "Symlink:     ${device} -> ${real_device}"
else
    real_device="${device}"
fi

bashio::log.info "Device stat: $(stat -c '%F %a %U(%u) %G(%g) %n' "${real_device}" 2>&1)"
bashio::log.info "Device raw:  $(ls -la "${real_device}" 2>&1)"

# Enumerate all tty-like devices visible in the container
bashio::log.info "Visible serial devices:"
ls -la /dev/ttyUSB* /dev/ttyACM* /dev/ttyS0 /dev/serial/ 2>/dev/null | \
    while IFS= read -r line; do bashio::log.info "  ${line}"; done || true

# Test actual read access (the kernel error message reveals AppArmor denials)
bashio::log.info "Read-access test: $(dd if="${real_device}" bs=1 count=1 2>&1 | head -c 200 || true)"

# Check AppArmor status if available
if [ -f /sys/kernel/security/apparmor/profiles ]; then
    bashio::log.info "AppArmor:    enabled (check host dmesg/kern.log for 'DENIED' entries)"
else
    bashio::log.info "AppArmor:    not visible inside container"
fi
bashio::log.info "--- end diagnostics ---"
# ---------------------------------------------------------------------------

bashio::log.info "Starting gpsd..."
bashio::log.info "  Device:  ${device}"
bashio::log.info "  Baud:    ${baud}"
bashio::log.info "  Options: ${gpsd_options}"

# Start gpsd in foreground
#   -N  Do not daemonize (stay in foreground)
#   -G  Listen on all interfaces (allow remote clients)
#   -S  Set the TCP port
#   -b  Read-only mode (do not write to GPS device)
#   -s  Set baud rate
# shellcheck disable=SC2086
exec gpsd -N -G -S 2947 -b -s "${baud}" ${gpsd_options} "${device}"
