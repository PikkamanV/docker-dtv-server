#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

STATE_DIR="${STATE_DIR:-EDCB/edcb}"
KONOMITV_DATA_DIR="${KONOMITV_DATA_DIR:-KonomiTV/server/data}"
RECORD_DIR="${RECORD_DIR:-/mnt/sdb1/raw_videos/raw_videos}"
RECORD_INFO_DIR="${RECORD_INFO_DIR:-/mnt/sdb1/raw_videos/raw_videos_info}"
BACKUP_ROOT="${BACKUP_ROOT:-${HOME}/dtv-backup}"

usage() {
  cat <<'USAGE'
Usage:
  scripts/record-storage-maintenance.sh prepare
  scripts/record-storage-maintenance.sh copy <new-record-dir> <new-record-info-dir>
  scripts/record-storage-maintenance.sh check [record-dir] [record-info-dir]
  scripts/record-storage-maintenance.sh start [record-dir] [record-info-dir]

Commands:
  prepare
      Stop KonomiTV and EDCB, then back up EDCB state and KonomiTV data.

  copy <new-record-dir> <new-record-info-dir>
      Copy current recording files and recording-info files to new locations.
      This never deletes source files. Delete the old files only after you have
      verified the new disk and updated compose.yaml / KonomiTV/config.yaml.

  check [record-dir] [record-info-dir]
      Refuse to continue if EDCB state files or recording directories look unsafe.

  start [record-dir] [record-info-dir]
      Run check, then start Mirakurun, EDCB, and KonomiTV in a safe order.

Environment overrides:
  STATE_DIR           default: EDCB/edcb
  KONOMITV_DATA_DIR   default: KonomiTV/server/data
  RECORD_DIR          default: /mnt/sdb1/raw_videos/raw_videos
  RECORD_INFO_DIR     default: /mnt/sdb1/raw_videos/raw_videos_info
  BACKUP_ROOT         default: ~/dtv-backup
USAGE
}

log() {
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"
}

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"
}

compose() {
  docker compose "$@"
}

timestamp() {
  date '+%Y%m%d-%H%M%S'
}

assert_path_is_not_mount_placeholder() {
  local path="$1"
  local label="$2"

  [ -d "${path}" ] || die "${label} does not exist or is not a directory: ${path}"

  # This catches the common accident where the real disk is not mounted and an
  # empty directory is visible at the mount point.
  if [ -z "$(find "${path}" -mindepth 1 -maxdepth 1 -print -quit)" ]; then
    die "${label} is empty: ${path}. Refusing to start while a disk may be unmounted."
  fi
}

check_state_files() {
  local setting_dir="${STATE_DIR}/Setting"

  [ -d "${STATE_DIR}" ] || die "EDCB state directory is missing: ${STATE_DIR}"
  [ -d "${setting_dir}" ] || die "EDCB Setting directory is missing: ${setting_dir}"
  [ -s "${setting_dir}/Reserve.txt" ] || die "Reserve.txt is missing or empty: ${setting_dir}/Reserve.txt"
  [ -s "${setting_dir}/EpgAutoAdd.txt" ] || die "EpgAutoAdd.txt is missing or empty: ${setting_dir}/EpgAutoAdd.txt"

  if [ ! -e "${setting_dir}/ManualAutoAdd.txt" ]; then
    log "ManualAutoAdd.txt is absent. This is OK if no program auto-add rules are used."
  elif [ ! -s "${setting_dir}/ManualAutoAdd.txt" ]; then
    log "ManualAutoAdd.txt exists but is empty."
  fi

  [ -e "${setting_dir}/RecInfo.txt" ] || die "RecInfo.txt is missing: ${setting_dir}/RecInfo.txt"
}

check_config_paths() {
  local record_dir="$1"
  local record_info_dir="$2"
  local compose_config

  compose_config="$(compose config)"

  printf '%s\n' "${compose_config}" | grep -F "source: ${record_dir}" >/dev/null || \
    die "compose.yaml does not mount recording directory: ${record_dir}"
  printf '%s\n' "${compose_config}" | grep -F "source: ${record_info_dir}" >/dev/null || \
    die "compose.yaml does not mount recording-info directory: ${record_info_dir}"

  grep -F "${record_dir}" KonomiTV/config.yaml >/dev/null || \
    die "KonomiTV/config.yaml does not include recorded_folders path: ${record_dir}"
}

backup_state() {
  local backup_dir="${BACKUP_ROOT}/$(timestamp)"

  mkdir -p "${backup_dir}"
  log "Backing up EDCB state to ${backup_dir}/edcb-state.tar.gz"
  tar -C "$(dirname "${STATE_DIR}")" -czf "${backup_dir}/edcb-state.tar.gz" "$(basename "${STATE_DIR}")"

  if [ -d "${KONOMITV_DATA_DIR}" ]; then
    log "Backing up KonomiTV data to ${backup_dir}/konomitv-data.tar.gz"
    tar -C "$(dirname "${KONOMITV_DATA_DIR}")" -czf "${backup_dir}/konomitv-data.tar.gz" "$(basename "${KONOMITV_DATA_DIR}")"
  else
    log "KonomiTV data directory is absent; skipping: ${KONOMITV_DATA_DIR}"
  fi

  log "Backup complete: ${backup_dir}"
}

prepare() {
  require_command docker
  require_command tar

  log "Checking current EDCB state before stopping services."
  check_state_files

  log "Stopping KonomiTV first so it cannot rescan a half-moved recording folder."
  compose stop -t 60 konomitv || true

  log "Stopping EDCB after KonomiTV."
  compose stop -t 60 edcb || true

  backup_state

  log "Prepared. Move or copy files while KonomiTV and EDCB are stopped."
  log "After updating compose.yaml and KonomiTV/config.yaml, run: $0 check <record-dir> <record-info-dir>"
}

copy_recordings() {
  local new_record_dir="${1:-}"
  local new_record_info_dir="${2:-}"

  [ -n "${new_record_dir}" ] || die "missing new-record-dir"
  [ -n "${new_record_info_dir}" ] || die "missing new-record-info-dir"
  require_command rsync

  mkdir -p "${new_record_dir}" "${new_record_info_dir}"

  log "Copying recordings: ${RECORD_DIR}/ -> ${new_record_dir}/"
  rsync -aH --info=progress2 "${RECORD_DIR}/" "${new_record_dir}/"

  log "Copying recording info: ${RECORD_INFO_DIR}/ -> ${new_record_info_dir}/"
  rsync -aH --info=progress2 "${RECORD_INFO_DIR}/" "${new_record_info_dir}/"

  log "Copy complete. Source files were not deleted."
}

check_before_start() {
  local record_dir="${1:-${RECORD_DIR}}"
  local record_info_dir="${2:-${RECORD_INFO_DIR}}"

  require_command docker
  check_state_files
  assert_path_is_not_mount_placeholder "${record_dir}" "Recording directory"
  assert_path_is_not_mount_placeholder "${record_info_dir}" "Recording-info directory"
  check_config_paths "${record_dir}" "${record_info_dir}"

  log "Safety check passed."
}

start_services() {
  local record_dir="${1:-${RECORD_DIR}}"
  local record_info_dir="${2:-${RECORD_INFO_DIR}}"

  check_before_start "${record_dir}" "${record_info_dir}"

  log "Starting Mirakurun."
  compose up -d mirakurun

  log "Starting EDCB."
  compose up -d edcb

  log "Starting KonomiTV."
  compose up -d konomitv

  compose ps
}

case "${1:-}" in
  prepare)
    shift
    [ "$#" -eq 0 ] || die "prepare does not take arguments"
    prepare
    ;;
  copy)
    shift
    [ "$#" -eq 2 ] || die "copy requires <new-record-dir> <new-record-info-dir>"
    copy_recordings "$@"
    ;;
  check)
    shift
    [ "$#" -le 2 ] || die "check takes at most 2 arguments"
    check_before_start "$@"
    ;;
  start)
    shift
    [ "$#" -le 2 ] || die "start takes at most 2 arguments"
    start_services "$@"
    ;;
  -h|--help|help|"")
    usage
    ;;
  *)
    usage >&2
    die "unknown command: $1"
    ;;
esac
