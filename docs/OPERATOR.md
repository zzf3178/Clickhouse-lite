# ClickHouse Operator Compatibility Notes

This document describes compatibility requirements with ClickHouse Operator 0.25.6.

## Directory Structure

The image provides the following directories required by the operator:

- `/var/lib/clickhouse/` - Data directory (mounted as PVC)
- `/var/log/clickhouse/` - Log directory (mounted as PVC)
- `/etc/clickhouse-server/` - Configuration directory (mounted from ConfigMaps)

## Ports

The following ports are exposed for operator communication:

- `9000` (TCP) - Native protocol
- `8123` (HTTP) - HTTP interface
- `8443` (HTTPS/Metrics) - Monitoring interface

## User and Permissions

The container runs as the `clickhouse` user with UID/GID 101.

## Configuration

The operator can override configuration by mounting files to:

- `/etc/clickhouse-server/config.xml.d/` - Additional configuration
- `/etc/clickhouse-server/users.xml.d/` - User configuration

TODO: Add more operator compatibility details
