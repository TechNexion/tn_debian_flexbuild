#!/bin/bash
# Board files are Make includes and shell assignments. Resolve Make's include
# directive relative to the project root when loading them from shell scripts.
load_board_config() {
    include() {
        source "${FBDIR}/$1"
    }
    local board_config_status=0
    source "$1" || board_config_status=$?
    unset -f include
    return "$board_config_status"
}
