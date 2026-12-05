#!/usr/bin/env bash

# workspace-name: Huginn (agents that watch and act)

# Installed by the Huginn plugin (plugins.sh --install huginn); __WORKSPACE__ is the workspace it was installed into.
#
# Run Huginn's dated release (v2026.11.30) from its official image on GHCR, by digest, with the project's PostgreSQL 17.
# Its default seed is not run (its agents fetch other sites): with --install the admin ("admin") is made at the first
# start, its password in .webship-huginn/admin-password (0600). The workspace is container-based (DDEV by default, at
# https://<name>.ddev.site); --runtime docker, podman or kubernetes builds it on Docker Compose, Podman or a Kubernetes
# cluster instead.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="huginn";
distribution_title="Huginn";
distribution_webroot="";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} project in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/huginn/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/huginn/args/arg-huginn.sh || exit 1 ;

shift $#;

huginn_build ;
