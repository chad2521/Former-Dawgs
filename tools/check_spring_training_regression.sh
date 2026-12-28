#!/usr/bin/env bash
# Run from any directory on a Mac with Swift installed:
# bash tools/check_spring_training_regression.sh
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
source_file="$repo/KonnorDaily/SpringTrainingService.swift"
screen_file="$repo/KonnorDaily/SpringTrainingScreen.swift"

# Check the production report wiring. Only the stats fetch may fall back.
python3 - "$source_file" "$screen_file" <<'PY'
import pathlib, re, sys
service, screen = (pathlib.Path(path).read_text() for path in sys.argv[1:])
assert re.search(r"fetchTransactions\(\s*window: upcomingWindow,\s*season: upcoming,", service)
assert "for person in currentPeople" in service
assert "Dictionary(statsPeople.map" in service
assert "SpringTransaction.inSeason(transactionsByPlayer[player.id] ?? [], season: upcoming)" in service
assert 'spring-training-report-v2-' in service
assert 'spring-transactions-v2-' in service
assert 'Text(report.headline)' in screen
assert 'case .unconfirmed: return status == .notConfirmed' in screen
print("Report wiring checks passed.")
PY

# Compile the actual production camp-status and transaction declarations,
# without importing SwiftUI or needing an iOS simulator.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
awk '/^struct SpringDawgEntry:/{exit} { print }' "$source_file" > "$tmp/Models.swift"
cat > "$tmp/main.swift" <<'SWIFT'
import Foundation

func txn(_ id: Int, _ date: String, _ description: String) -> SpringTransaction {
    SpringTransaction(id: id, date: date, typeDesc: "", description: description)
}
func expect(_ label: String, _ actual: SpringCampStatus, _ expected: SpringCampStatus) {
    precondition(actual == expected, "\(label): expected \(expected), got \(actual)")
}
let lastSpring = txn(1, "2026-02-04", "Invited to spring training.")
let currentInvite = txn(2, "2027-01-12", "Invited to spring training.")
let cut = txn(3, "2027-02-28", "Reassigned to minor league camp.")
let newerInvite = txn(4, "2027-03-02", "Non-roster invite to spring training.")

expect("Old invite only", SpringCampStatus.resolve(isOnFortyMan: false, transactions: [lastSpring], season: 2027), .notConfirmed)
expect("Current invite before first game", SpringCampStatus.resolve(isOnFortyMan: false, transactions: [lastSpring, currentInvite], season: 2027), .nonRosterInvite)
expect("No evidence", SpringCampStatus.resolve(isOnFortyMan: false, transactions: [], season: 2027), .notConfirmed)
expect("Current 40-man", SpringCampStatus.resolve(isOnFortyMan: true, transactions: [lastSpring], season: 2027), .majorLeague40Man)
expect("Later reassignment", SpringCampStatus.resolve(isOnFortyMan: false, transactions: [currentInvite, cut], season: 2027), .minorLeague)
expect("Newer invite", SpringCampStatus.resolve(isOnFortyMan: false, transactions: [cut, newerInvite], season: 2027), .nonRosterInvite)
precondition(SpringTransaction.inSeason([lastSpring, currentInvite], season: 2027).map(\.id) == [2])
print("Camp status regression checks passed.")
SWIFT
swiftc "$tmp/Models.swift" "$tmp/main.swift" -o "$tmp/regression"
"$tmp/regression"
