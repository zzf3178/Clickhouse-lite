#!/bin/bash
# ClickHouse container entrypoint script
# Handles signal processing, configuration validation, dynamic config loading, and ClickHouse startup

set -e

# Trap signals for graceful shutdown
trap 'kill -TERM $CLICKHOUSE_PID; wait $CLICKHOUSE_PID' TERM INT

# Function to validate XML syntax
validate_xml() {
    local xml_file="$1"

    if [ ! -f "$xml_file" ]; then
        echo "Warning: $xml_file does not exist, skipping validation"
        return 0
    fi

    # Use xmllint for validation if available
    if command -v xmllint >/dev/null 2>&1; then
        if ! xmllint --noout "$xml_file" 2>/dev/null; then
            echo "ERROR: XML syntax error in $xml_file"
            xmllint --noout "$xml_file" 2>&1 || true
            return 1
        fi
    else
        # Fallback: basic XML validation using grep
        if ! grep -q '<clickhouse' "$xml_file"; then
            echo "ERROR: Invalid ClickHouse XML configuration in $xml_file"
            return 1
        fi
    fi

    echo "Valid: $xml_file"
    return 0
}

# Function to load operator configuration fragments
load_operator_configs() {
    local config_dir="/etc/clickhouse-server/config.xml.d"
    local users_dir="/etc/clickhouse-server/users.xml.d"

    # Load config fragments if they exist
    if [ -d "$config_dir" ] && [ "$(ls -A $config_dir 2>/dev/null)" ]; then
        echo "Loading configuration fragments from $config_dir"
        for config_file in "$config_dir"/*.xml; do
            if [ -f "$config_file" ]; then
                validate_xml "$config_file" || exit 1
                echo "  - $config_file"
            fi
        done
    else
        echo "No operator config fragments found in $config_dir"
    fi

    # Load user configuration fragments if they exist
    if [ -d "$users_dir" ] && [ "$(ls -A $users_dir 2>/dev/null)" ]; then
        echo "Loading user configuration fragments from $users_dir"
        for users_file in "$users_dir"/*.xml; do
            if [ -f "$users_file" ]; then
                validate_xml "$users_file" || exit 1
                echo "  - $users_file"
            fi
        done
    else
        echo "No operator user config fragments found in $users_dir"
    fi
}

# Function to handle SIGHUP for configuration reload
handle_sighup() {
    echo "Received SIGHUP, reloading configuration..."
    if [ -n "$CLICKHOUSE_PID" ]; then
        kill -HUP $CLICKHOUSE_PID
        echo "Configuration reload signal sent to ClickHouse (PID: $CLICKHOUSE_PID)"
    else
        echo "Warning: No ClickHouse PID found, cannot reload configuration"
    fi
}

# Setup signal handler for SIGHUP
trap 'handle_sighup' HUP

# Validate main configuration file
echo "Validating ClickHouse configuration..."
validate_xml "/etc/clickhouse-server/config.xml" || exit 1

# Validate and load operator configuration fragments
load_operator_configs

# Ensure data directories exist with proper permissions
echo "Ensuring data directories exist..."
mkdir -p /var/lib/clickhouse /var/log/clickhouse
chown -R clickhouse:clickhouse /var/lib/clickhouse /var/log/clickhouse

# Drop privileges and start ClickHouse
echo "Starting ClickHouse server..."
exec /usr/bin/clickhouse-server "$@" &
CLICKHOUSE_PID=$!

# Wait for ClickHouse process
wait $CLICKHOUSE_PID
