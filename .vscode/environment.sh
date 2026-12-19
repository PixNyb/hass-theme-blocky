#!/bin/bash

set -euo pipefail

PROJECT_FOLDER="${PROJECT_FOLDER:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
HA_VERSION="${HA_VERSION:-2026.12.2}"
PYTHON_VERSION="3.14.2"
VENV_DIR="$PROJECT_FOLDER/.venv"
HA_CONFIG_DIR="$HOME/.homeassistant"
HA_THEMES_DIR="$HA_CONFIG_DIR/themes"
HA_PID_FILE="$HA_CONFIG_DIR/hass.pid"

export PATH="$HOME/.local/bin:$PATH"

# Install Home Assistant Core dependencies
sudo apt-get update
sudo apt-get install -y \
    curl \
    wget \
    python3 \
    python3-dev \
    python3-venv \
    python3-pip \
    bluez \
    libffi-dev \
    libssl-dev \
    libjpeg-dev \
    zlib1g-dev \
    autoconf \
    build-essential \
    libopenjp2-7 \
    libtiff6 \
    libturbojpeg0-dev \
    tzdata \
    ffmpeg \
    liblapack3 \
    liblapack-dev \
    libatlas-base-dev

if command -v uv >/dev/null 2>&1; then
    if ! uv self update; then
        printf 'uv could not self-update; installing the current standalone version.\n' >&2
        curl -LsSf https://astral.sh/uv/install.sh | sh
    fi
else
    curl -LsSf https://astral.sh/uv/install.sh | sh
fi

hash -r
UV_BIN="$(command -v uv)"

# Python versions available to uv depend on the uv release.
printf 'Using %s\n' "$("$UV_BIN" --version)"
"$UV_BIN" python install "$PYTHON_VERSION"

# Rebuild the venv when it was created with a Python version Home Assistant no longer supports.
if [[ ! -x "$VENV_DIR/bin/python" ]] || ! "$VENV_DIR/bin/python" -c \
    "import sys; raise SystemExit(sys.version_info[:3] != (3, 14, 2))"; then
    "$UV_BIN" venv --clear --python "$PYTHON_VERSION" "$VENV_DIR"
fi

"$UV_BIN" pip install --python "$VENV_DIR/bin/python" --upgrade "homeassistant==$HA_VERSION"

INSTALLED_HA_VERSION="$("$VENV_DIR/bin/python" -c \
    'from importlib.metadata import version; print(version("homeassistant"))')"
if [[ "$INSTALLED_HA_VERSION" != "$HA_VERSION" ]]; then
    printf 'Expected Home Assistant %s, found %s\n' "$HA_VERSION" "$INSTALLED_HA_VERSION" >&2
    exit 1
fi
printf 'Using Home Assistant %s with Python %s\n' "$INSTALLED_HA_VERSION" "$PYTHON_VERSION"

mkdir -p "$HA_CONFIG_DIR"
HA_LOG="$HA_CONFIG_DIR/hass.log"

start_homeassistant() {
    "$VENV_DIR/bin/hass" --config "$HA_CONFIG_DIR" >"$HA_LOG" 2>&1 &
    HASS_PID=$!
    printf '%s\n' "$HASS_PID" > "$HA_PID_FILE"

    for ((attempt = 0; attempt < 180; attempt++)); do
        if ! kill -0 "$HASS_PID" 2>/dev/null; then
            break
        fi
        if curl -fsS http://localhost:8123/ >/dev/null; then
            return 0
        fi
        sleep 1
    done

    kill "$HASS_PID" 2>/dev/null || true
    wait "$HASS_PID" 2>/dev/null || true
    rm -f "$HA_PID_FILE"
    printf 'Home Assistant did not start; see %s\n' "$HA_LOG" >&2
    return 1
}

start_homeassistant
kill "$HASS_PID"
wait "$HASS_PID" 2>/dev/null || true
rm -f "$HA_PID_FILE"

# Add the following to the configuration.yaml file
CONFIG_FILE="$HA_CONFIG_DIR/configuration.yaml"
touch "$CONFIG_FILE"
grep -qxF 'demo:' "$CONFIG_FILE" || echo "demo:" >> "$CONFIG_FILE"
grep -qxF 'http:' "$CONFIG_FILE" || echo "http:" >> "$CONFIG_FILE"
grep -qxF '  use_x_forwarded_for: true' "$CONFIG_FILE" || echo "  use_x_forwarded_for: true" >> "$CONFIG_FILE"
grep -qxF '  trusted_proxies:' "$CONFIG_FILE" || echo "  trusted_proxies:" >> "$CONFIG_FILE"
grep -qxF '    - 127.0.0.1' "$CONFIG_FILE" || echo "    - 127.0.0.1" >> "$CONFIG_FILE"
grep -qxF '    - ::1' "$CONFIG_FILE" || echo "    - ::1" >> "$CONFIG_FILE"
grep -qxF '    - 172.0.0.0/8' "$CONFIG_FILE" || echo "    - 172.0.0.0/8" >> "$CONFIG_FILE"
grep -qxF '    - 10.0.0.0/8' "$CONFIG_FILE" || echo "    - 10.0.0.0/8" >> "$CONFIG_FILE"
grep -qxF '    - 192.168.0.0/16' "$CONFIG_FILE" || echo "    - 192.168.0.0/16" >> "$CONFIG_FILE"

python3 - "$CONFIG_FILE" <<'PY'
from pathlib import Path
import re
import sys

config_path = Path(sys.argv[1])
lines = config_path.read_text(encoding="utf-8").splitlines()
theme_include = "  themes: !include_dir_merge_named themes"

frontend_index = next(
    (index for index, line in enumerate(lines) if re.fullmatch(r"frontend:\s*(?:#.*)?", line)),
    None,
)
if frontend_index is None:
    if any(re.match(r"^frontend:", line) for line in lines):
        raise SystemExit(
            "Cannot add the theme include: frontend is configured using a non-mapping value."
        )
    lines.extend(["", "frontend:", theme_include])
else:
    section_end = next(
        (
            index
            for index in range(frontend_index + 1, len(lines))
            if lines[index] and not lines[index][0].isspace() and not lines[index].startswith("#")
        ),
        len(lines),
    )
    theme_lines = [
        line for line in lines[frontend_index + 1 : section_end]
        if re.match(r"^\s+themes\s*:", line)
    ]
    if theme_lines and theme_lines != [theme_include]:
        raise SystemExit(
            "The frontend themes setting already exists with a different value; "
            "update it to !include_dir_merge_named themes to test this theme."
        )
    if not theme_lines:
        lines.insert(frontend_index + 1, theme_include)

config_path.write_text("\n".join(lines).rstrip() + "\n", encoding="utf-8")
PY

# HACS is incompatible with Home Assistant 2026.11.0 and newer.
if "$VENV_DIR/bin/python" - "$INSTALLED_HA_VERSION" <<'PY'
import sys
from awesomeversion import AwesomeVersion

unsupported = AwesomeVersion(sys.argv[1]) >= AwesomeVersion("2026.11.0")
raise SystemExit(0 if unsupported else 1)
PY
then
    printf 'Skipping HACS; Home Assistant %s uses the native Marketplace.\n' "$INSTALLED_HA_VERSION"
else
    printf 'Installing HACS for Home Assistant %s.\n' "$INSTALLED_HA_VERSION"
    wget -O - https://get.hacs.xyz | bash -
fi

# Link the project themes without nesting a link when setup is rerun.
PROJECT_THEMES_DIR="$(cd "$PROJECT_FOLDER/themes" && pwd -P)"
if [[ -L "$HA_THEMES_DIR" ]]; then
    if [[ "$(readlink -f "$HA_THEMES_DIR")" != "$PROJECT_THEMES_DIR" ]]; then
        printf '%s points to a different themes directory; refusing to replace it.\n' "$HA_THEMES_DIR" >&2
        exit 1
    fi
elif [[ -d "$HA_THEMES_DIR" ]]; then
    THEME_LINK="$HA_THEMES_DIR/blocky.yaml"
    if [[ -e "$THEME_LINK" || -L "$THEME_LINK" ]]; then
        if [[ "$(readlink -f "$THEME_LINK")" != "$PROJECT_THEMES_DIR/blocky.yaml" ]]; then
            printf '%s already exists and is not this project theme; refusing to replace it.\n' "$THEME_LINK" >&2
            exit 1
        fi
    else
        ln -s "$PROJECT_THEMES_DIR/blocky.yaml" "$THEME_LINK"
    fi
else
    ln -s "$PROJECT_THEMES_DIR" "$HA_THEMES_DIR"
fi

# Activate the test environment in new interactive shells.
touch "$HOME/.bashrc"
ACTIVATE_LINE="source \"$VENV_DIR/bin/activate\""
grep -Fqx "$ACTIVATE_LINE" "$HOME/.bashrc" || printf '\n%s\n' "$ACTIVATE_LINE" >> "$HOME/.bashrc"

# Add repeatable commands for managing this test instance.
BASHRC_MARKER="# hass-theme-blocky test commands"
if ! grep -Fqx "$BASHRC_MARKER" "$HOME/.bashrc"; then
    {
        printf '\n%s\n' "$BASHRC_MARKER"
        printf 'export HA_THEME_VENV=%q\n' "$VENV_DIR"
        printf 'export HA_THEME_CONFIG=%q\n' "$HA_CONFIG_DIR"
        cat <<'BASHRC'
        ha_is_running() {
            local pid_file="$HA_THEME_CONFIG/hass.pid"
            local pid
            [[ -r "$pid_file" ]] || return 1
            read -r pid < "$pid_file"
            [[ "$pid" =~ ^[0-9]+$ ]] || return 1
            kill -0 "$pid" 2>/dev/null || return 1
            ps -p "$pid" -o args= 2>/dev/null | grep -Fq "$HA_THEME_VENV"
        }

ha_start() {
    local pid_file="$HA_THEME_CONFIG/hass.pid"
            if ha_is_running; then
                printf 'Home Assistant is already running.\n'
        return 0
    fi
    "$HA_THEME_VENV/bin/hass" --config "$HA_THEME_CONFIG" \
        >"$HA_THEME_CONFIG/hass.log" 2>&1 &
    printf '%s\n' "$!" > "$pid_file"
}

ha_stop() {
    local pid_file="$HA_THEME_CONFIG/hass.pid"
    if [[ ! -f "$pid_file" ]]; then
        printf 'No Home Assistant PID file found.\n'
        return 0
    fi
    if ha_is_running; then
        local pid
        read -r pid < "$pid_file"
        kill "$pid"
    fi
    rm -f "$pid_file"
}

ha_restart() {
    ha_stop
    ha_start
}

alias start=ha_start
alias stop=ha_stop
alias restart=ha_restart
BASHRC
    } >> "$HOME/.bashrc"
fi

# Start Home Assistant
start_homeassistant
