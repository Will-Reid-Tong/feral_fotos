#!/bin/bash

source /etc/environment

# Selphy takes 46 seconds.
DELAY=50

# All output goes to stdout/stderr, which systemd captures in the journal.
# View it with:  journalctl -u feral_fotos_client -f
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') [feral_fotos_client] $*"
}

check_server() {
    log "Checking ${FERAL_FOTOS_HOST}/photo_available"

    # Ask the server if there's something there
    local available
    available=$(curl -s "$FERAL_FOTOS_HOST/photo_available")
    local curl_status=$?
    log "photo_available -> '${available}' (curl exit code ${curl_status})"

    if [[ "$available" != "1" ]]; then
        sleep 1s
        return
    fi

    # If there's a photo to download, grab it
    log "Photo available; downloading ${FERAL_FOTOS_HOST}/get_photo"
    wget -O temporary_photo.jpg "$FERAL_FOTOS_HOST"/get_photo?read_api_key="$API_KEY"
    local wget_status=$?
    if [[ $wget_status -ne 0 ]]; then
        log "ERROR: wget failed (exit code ${wget_status})"
        rm -f ./temporary_photo.jpg
        sleep 1s
        return
    fi
    log "Downloaded temporary_photo.jpg ($(stat -c%s temporary_photo.jpg 2>/dev/null || echo '?') bytes)"

    # Reset
    log "Running: lp -o fit-to-page -o PageSize=Postcard -o orientation-requested=3 ./temporary_photo.jpg"
    local lp_output
    lp_output=$(lp \
        -o fit-to-page \
        -o PageSize=Postcard \
        -o orientation-requested=3 \
        ./temporary_photo.jpg 2>&1)
    local lp_status=$?
    log "lp output: ${lp_output}"
    log "lp exit code: ${lp_status}"
    if [[ $lp_status -ne 0 ]]; then
        log "ERROR: lp failed (exit code ${lp_status})"
    fi

    rm -f ./temporary_photo.jpg
    sleep "$DELAY"s
    return
}

log "Starting feral_fotos_client (host=${FERAL_FOTOS_HOST})"
log "Default printer: $(lpstat -d 2>&1)"
while true; do
    check_server
done
