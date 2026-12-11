#!/usr/bin/env bash
set -euo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
export PYTHONDONTWRITEBYTECODE=1
python3 "$project_dir/Tests/test_api.py"

if [[ "${1:-}" == "--swift" ]]; then
    check_dir="$(mktemp -d)"
    trap 'rm -rf -- "$check_dir"' EXIT
    swiftc_cmd="${LARDER_SWIFTC:-swiftc}"
    find "$project_dir/iOS" -name '*.swift' -exec "$swiftc_cmd" -frontend -parse -warnings-as-errors {} +
    "$swiftc_cmd" -typecheck -module-cache-path "$check_dir/modules" -swift-version 5 -warnings-as-errors \
        "$project_dir"/iOS/Core/*.swift \
        "$project_dir"/iOS/Features/Pantry/{ItemFormModel,InventoryViewModel,PantryFilter}.swift
    "$swiftc_cmd" -module-cache-path "$check_dir/modules" -swift-version 5 -warnings-as-errors \
        "$project_dir"/iOS/Core/*.swift \
        "$project_dir/iOS/Features/Auth/SignInModel.swift" \
        "$project_dir"/iOS/Features/Pantry/{ItemFormModel,PantryFilter}.swift \
        "$project_dir/iOS/Features/Dashboard/DashboardSummary.swift" \
        "$project_dir/Tests/LegacyAPIClient.swift" \
        "$project_dir/Tests/ClientCheck.swift" -o "$check_dir/client-check"
    python3 "$project_dir/Tests/run_client_check.py" "$check_dir/client-check"
fi
