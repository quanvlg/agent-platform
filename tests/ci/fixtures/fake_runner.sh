#!/usr/bin/env bash
# Runner giả cho test: thoát với mã ghi trong <dir>/.rc (mặc định 0).
dir="${!#}"
exit "$(cat "$dir/.rc" 2>/dev/null || echo 0)"
