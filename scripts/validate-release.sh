#!/bin/bash

set -euo pipefail

usage() {
  cat <<'USAGE'
Usage:
  scripts/validate-release.sh [--dry-run] \
    --validation-mode <development|release> \
    --developer-dir <absolute Xcode Developer path> \
    --workspace <absolute .xcworkspace path> \
    --ci-scheme <scheme> \
    --ci-test-plan <test plan> \
    --shipping-scheme <scheme> \
    --shipping-test-plan <test plan> \
    --destination 'platform=iOS Simulator,id=<simulator UUID>' \
    --evidence-directory <absolute output directory>

Runs, in fail-fast order:
  1. Checked-in Product 08 traceability validation.
  2. Host Swift package tests with one build job and no parallel tests.
  3. Workspace tests for the CI scheme and test plan, serially.
  4. Fixture-free shipping UI tests, serially.

The command writes deterministic CI and shipping .xcresult bundles plus compact
JSON test summaries into the evidence directory. Existing evidence is never
overwritten. The command does not update package dependencies and disables code
signing. Use --dry-run to validate inputs and print the exact command plan without
running it.
USAGE
}

usage_error() {
  printf 'error: %s\n\n' "$1" >&2
  usage >&2
  exit 64
}

require_option_value() {
  if [[ $# -lt 2 || -z "$2" ]]; then
    usage_error "missing value for $1"
  fi
}

dry_run=0
validation_mode=''
developer_dir=''
workspace=''
ci_scheme=''
ci_test_plan=''
shipping_scheme=''
shipping_test_plan=''
destination=''
evidence_directory=''

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      dry_run=1
      shift
      ;;
    --validation-mode)
      require_option_value "$@"
      validation_mode=$2
      shift 2
      ;;
    --developer-dir)
      require_option_value "$@"
      developer_dir=$2
      shift 2
      ;;
    --workspace)
      require_option_value "$@"
      workspace=$2
      shift 2
      ;;
    --ci-scheme)
      require_option_value "$@"
      ci_scheme=$2
      shift 2
      ;;
    --ci-test-plan)
      require_option_value "$@"
      ci_test_plan=$2
      shift 2
      ;;
    --shipping-scheme)
      require_option_value "$@"
      shipping_scheme=$2
      shift 2
      ;;
    --shipping-test-plan)
      require_option_value "$@"
      shipping_test_plan=$2
      shift 2
      ;;
    --destination)
      require_option_value "$@"
      destination=$2
      shift 2
      ;;
    --evidence-directory)
      require_option_value "$@"
      evidence_directory=$2
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      usage_error "unknown option: $1"
      ;;
  esac
done

[[ "$validation_mode" == 'development' || "$validation_mode" == 'release' ]] \
  || usage_error 'missing or invalid --validation-mode; expected development or release'
[[ -n "$developer_dir" ]] || usage_error 'missing --developer-dir'
[[ -n "$workspace" ]] || usage_error 'missing --workspace'
[[ -n "$ci_scheme" ]] || usage_error 'missing --ci-scheme'
[[ -n "$ci_test_plan" ]] || usage_error 'missing --ci-test-plan'
[[ -n "$shipping_scheme" ]] || usage_error 'missing --shipping-scheme'
[[ -n "$shipping_test_plan" ]] || usage_error 'missing --shipping-test-plan'
[[ -n "$destination" ]] || usage_error 'missing --destination'
[[ -n "$evidence_directory" ]] || usage_error 'missing --evidence-directory'

[[ "$developer_dir" == /* ]] || usage_error '--developer-dir must be an absolute path'
[[ "$workspace" == /* ]] || usage_error '--workspace must be an absolute path'
[[ "$workspace" == *.xcworkspace ]] || usage_error '--workspace must name an .xcworkspace'
[[ "$destination" == 'platform=iOS Simulator,'* ]] \
  || usage_error '--destination must select an iOS Simulator; release validation assumes no signing identity'
[[ "$evidence_directory" == /* ]] \
  || usage_error '--evidence-directory must be an absolute path'
[[ "$evidence_directory" != '/' ]] \
  || usage_error '--evidence-directory must not be the filesystem root'

script_directory=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repository_root=$(cd "$script_directory/.." && pwd)
package_path="$repository_root/DownTimedPackage"
traceability_manifest="Documentation/Release/V1TestTraceability.json"
swift_binary="$developer_dir/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift"
xcodebuild_binary="$developer_dir/usr/bin/xcodebuild"
xcresulttool_binary="$developer_dir/usr/bin/xcresulttool"
ci_result_bundle="$evidence_directory/DownTimed-CI.xcresult"
ci_summary="$evidence_directory/DownTimed-CI-summary.json"
shipping_result_bundle="$evidence_directory/DownTimed-Shipping-UI.xcresult"
shipping_summary="$evidence_directory/DownTimed-Shipping-UI-summary.json"

if [[ $dry_run -eq 0 ]]; then
  [[ -x "$swift_binary" ]] || usage_error "Swift executable not found: $swift_binary"
  [[ -x "$xcodebuild_binary" ]] || usage_error "xcodebuild executable not found: $xcodebuild_binary"
  [[ -x "$xcresulttool_binary" ]] \
    || usage_error "xcresulttool executable not found: $xcresulttool_binary"
  [[ -d "$workspace" ]] || usage_error "workspace not found: $workspace"
  [[ -f "$workspace/contents.xcworkspacedata" ]] \
    || usage_error "workspace contents not found: $workspace/contents.xcworkspacedata"
  [[ -f "$package_path/Package.swift" ]] \
    || usage_error "package manifest not found: $package_path/Package.swift"
  [[ -f "$repository_root/$traceability_manifest" ]] \
    || usage_error "traceability manifest not found: $repository_root/$traceability_manifest"
  mkdir -p "$evidence_directory"
  [[ -d "$evidence_directory" && -w "$evidence_directory" ]] \
    || usage_error "evidence directory is not writable: $evidence_directory"
  for evidence_path in \
    "$ci_result_bundle" \
    "$ci_summary" \
    "$shipping_result_bundle" \
    "$shipping_summary"
  do
    [[ ! -e "$evidence_path" ]] \
      || usage_error "evidence path already exists: $evidence_path"
  done
fi

export DEVELOPER_DIR="$developer_dir"

traceability_command=(
  "$swift_binary"
  run
  --package-path "$package_path"
  --jobs 1
  --disable-prefetching
  --disable-automatic-resolution
  DownTimedTraceabilityValidator
  --repository-root "$repository_root"
  --manifest "$traceability_manifest"
  --mode "$validation_mode"
)
host_command=(
  "$swift_binary"
  test
  --package-path "$package_path"
  --jobs 1
  --no-parallel
  --disable-prefetching
  --disable-automatic-resolution
)

ci_command=(
  "$xcodebuild_binary"
  test
  -workspace "$workspace"
  -scheme "$ci_scheme"
  -testPlan "$ci_test_plan"
  -destination "$destination"
  -resultBundlePath "$ci_result_bundle"
  -resultBundleVersion 3
  -jobs 1
  -parallel-testing-enabled NO
  -parallel-testing-worker-count 1
  -maximum-parallel-testing-workers 1
  -maximum-concurrent-test-simulator-destinations 1
  -disableAutomaticPackageResolution
  -onlyUsePackageVersionsFromResolvedFile
  -skipPackageUpdates
  CODE_SIGNING_ALLOWED=NO
  CODE_SIGNING_REQUIRED=NO
)

shipping_command=(
  "$xcodebuild_binary"
  test
  -workspace "$workspace"
  -scheme "$shipping_scheme"
  -testPlan "$shipping_test_plan"
  -destination "$destination"
  -resultBundlePath "$shipping_result_bundle"
  -resultBundleVersion 3
  -jobs 1
  -parallel-testing-enabled NO
  -parallel-testing-worker-count 1
  -maximum-parallel-testing-workers 1
  -maximum-concurrent-test-simulator-destinations 1
  -disableAutomaticPackageResolution
  -onlyUsePackageVersionsFromResolvedFile
  -skipPackageUpdates
  CODE_SIGNING_ALLOWED=NO
  CODE_SIGNING_REQUIRED=NO
)

print_command() {
  printf '  '
  printf '%q ' "$@"
  printf '\n'
}

print_summary_command() {
  local result_bundle=$1
  local summary_file=$2

  print_command \
    "$xcresulttool_binary" \
    get \
    test-results \
    summary \
    --path "$result_bundle" \
    --compact \
    --schema-version 0.4.0
  printf '  > %q\n' "$summary_file"
}

run_stage() {
  local label=$1
  shift

  printf '%s\n' "$label"
  print_command "$@"
  if [[ $dry_run -eq 0 ]]; then
    "$@"
  fi
}

run_workspace_test_stage() {
  local label=$1
  local result_bundle=$2
  local summary_file=$3
  shift 3

  printf '%s\n' "$label"
  print_command "$@"
  printf '%s\n' '  Machine-readable summary:'
  print_summary_command "$result_bundle" "$summary_file"

  if [[ $dry_run -eq 1 ]]; then
    return 0
  fi

  local test_status=0
  if "$@"; then
    test_status=0
  else
    test_status=$?
  fi

  if [[ ! -d "$result_bundle" ]]; then
    printf 'error: xcodebuild did not produce result bundle: %s\n' "$result_bundle" >&2
    if [[ $test_status -ne 0 ]]; then
      return "$test_status"
    fi
    return 1
  fi

  local temporary_summary=''
  local summary_status=0
  if ! temporary_summary=$(mktemp "${summary_file}.tmp.XXXXXX"); then
    printf 'error: could not create temporary test summary: %s\n' "$summary_file" >&2
    if [[ $test_status -ne 0 ]]; then
      return "$test_status"
    fi
    return 1
  fi
  if "$xcresulttool_binary" \
    get \
    test-results \
    summary \
    --path "$result_bundle" \
    --compact \
    --schema-version 0.4.0 \
    > "$temporary_summary"
  then
    if ! mv "$temporary_summary" "$summary_file"; then
      rm -f "$temporary_summary"
      printf 'error: could not publish test summary: %s\n' "$summary_file" >&2
      if [[ $test_status -ne 0 ]]; then
        return "$test_status"
      fi
      return 1
    fi
  else
    summary_status=$?
    rm -f "$temporary_summary"
    printf 'error: could not summarize result bundle: %s\n' "$result_bundle" >&2
    if [[ $test_status -ne 0 ]]; then
      return "$test_status"
    fi
    return "$summary_status"
  fi

  printf '  Result bundle: %s\n' "$result_bundle"
  printf '  Test summary: %s\n' "$summary_file"

  if [[ $test_status -ne 0 ]]; then
    return "$test_status"
  fi
}

run_stage '[1/4] Product 08 traceability' "${traceability_command[@]}"
run_stage '[2/4] Host package tests' "${host_command[@]}"
run_workspace_test_stage \
  '[3/4] DownTimed-CI workspace tests' \
  "$ci_result_bundle" \
  "$ci_summary" \
  "${ci_command[@]}"
run_workspace_test_stage \
  '[4/4] Shipping UI workspace tests' \
  "$shipping_result_bundle" \
  "$shipping_summary" \
  "${shipping_command[@]}"
