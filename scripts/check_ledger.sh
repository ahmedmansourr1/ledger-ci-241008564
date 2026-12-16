#!/usr/bin/env bash
failures=0

fail() {
  echo "[FAIL] $1" >&2
  failures=$((failures + 1))
}

check_structure() {
  local d
  for d in batches scripts tests/sample_batches; do
    [[ -d "$d" ]] || fail "missing directory: $d"
  done
  [[ -f tests/expected_output.txt ]] || fail "missing tests/expected_output.txt"
}

check_scripts() {
  local script first
  for script in scripts/*.sh; do
    first=$(head -n 1 "$script")
    if [[ "$first" != "#!/usr/bin/env bash" && "$first" != "#!/bin/bash" ]]; then
      fail "$script: bad shebang"
    fi
    [[ -x "$script" ]] || fail "$script: not executable"
    bash -n "$script" || fail "$script: syntax error"
  done
}

check_secrets() {
  if grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
    fail "secret pattern found"
  fi
}

check_batches() {
  local f tx_id category status amount extra
  for f in batches/*.csv; do
    [[ -s "$f" ]] || { fail "$f is empty"; continue; }
    while IFS=, read -r tx_id category status amount extra; do
      if [[ -z "$tx_id" || -z "$category" || -z "$amount" || -n "$extra" ]]; then
        fail "$f: bad column count in row: $tx_id,$category,$status,$amount"
      fi
      [[ "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]] || fail "$f: bad status '$status' (row $tx_id)"
      [[ "$amount" =~ ^[0-9]+$ ]] || fail "$f: bad amount '$amount' (row $tx_id)"
    done < "$f"
  done
}

check_functional_test() {
  diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt \
    || fail "functional test: output differs from expected"
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
  echo "RESULT: ALL CHECKS PASSED!"
  exit 0
else
  echo "RESULT: $failures CHECK(S) FAILED!" >&2
  exit 1
fi
