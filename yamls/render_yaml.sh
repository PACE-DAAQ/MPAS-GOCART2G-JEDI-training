#!/bin/bash
# Fill in the @TOKENS@ of a tutorial YAML template with the values from
# setups/case_settings.sh, and write the result to standard output.
#
# Usage (after: source setups/case_settings.sh):
#   bash yamls/render_yaml.sh yamls/hofx3d_aod.yaml > $WORK_DIR/hofx/hofx3d_aod.yaml
#
# JEDI does not expand shell variables inside YAML files, which is why we use
# this small script instead of writing $VARIABLES in the YAML.

set -e
template=$1
if [ -z "$template" ] || [ ! -f "$template" ]; then
  echo "usage: $0 <template.yaml>" >&2
  exit 1
fi
if [ -z "$CASE_DATA" ]; then
  echo "ERROR: source setups/case_settings.sh first" >&2
  exit 1
fi

sed -e "s|@ANA_DATE@|${ANA_DATE}|g" \
    -e "s|@ANA_FILEDATE@|${ANA_FILEDATE}|g" \
    -e "s|@ANA_YMDH@|${ANA_YMDH}|g" \
    -e "s|@WINDOW_BEGIN@|${WINDOW_BEGIN}|g" \
    -e "s|@WINDOW_LENGTH@|${WINDOW_LENGTH}|g" \
    -e "s|@MESH_RES@|${MESH_RES}|g" \
    -e "s|@NMEMBERS@|${NMEMBERS}|g" \
    -e "s|@LOC_PREFIX@|${LOC_PREFIX}|g" \
    -e "s|@B_STRATEGY@|${B_STRATEGY}|g" \
    -e "s|@CASE_DATA@|${CASE_DATA}|g" \
    -e "s|@CRTM_COEFFS@|${CRTM_COEFFS}|g" \
    -e "s|@OBS_DIR@|${OBS_DIR}|g" \
    "$template"
