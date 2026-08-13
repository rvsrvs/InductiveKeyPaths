#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for .claude/scripts/ensure-bot-gh.sh — switch-to-bot (optional) then
# assert-bot-identity. Hermetic: stub `gh` on PATH; provision a real ephemeral
# signing key when the assert path must pass.
#
# shellcheck shell=bats

load 'lib/test-utils.bash'

ENSURE_BOT="${BATS_TEST_DIRNAME}/../ensure-bot-gh.sh"

setup() {
	setup_fixture
	# assert-bot-identity needs a real git toplevel (fixture is one).
}

teardown() {
	teardown_fixture
}

# stub_gh_identity <login> [admin] [switch_exit]
# Mirrors assert-bot-identity.bats argv matching for api user / api repos, plus
# `auth switch --user <bot>` that rewrites the login state on success.
stub_gh_identity() {
	local login="$1" admin="${2:-false}" switch_exit="${3:-0}"
	local state_file="$FIXTURE_ROOT/gh-login"
	printf '%s\n' "$login" >"$state_file"
	cat >"$STUB_BIN/gh" <<EOF
#!/opt/homebrew/bin/bash
STATE="$state_file"
BOT="rvsrvs-reduced"
SWITCH_EXIT=$switch_exit
ADMIN="$admin"
case "\$*" in
  "auth switch --user "*)
    if [[ "\$SWITCH_EXIT" -ne 0 ]]; then
      exit "\$SWITCH_EXIT"
    fi
    printf '%s\n' "\$BOT" >"\$STATE"
    exit 0
    ;;
  "api user "*)
    cat "\$STATE"
    exit 0
    ;;
  "api repos/"*)
    printf '%s\n' "\$ADMIN"
    exit 0
    ;;
  "repo view "*)
    printf '%s\n' "rvsrvs/InductiveKeyPaths"
    exit 0
    ;;
  *)
    exit 0
    ;;
esac
EOF
	chmod +x "$STUB_BIN/gh"
}

provision_signing_ok() {
	ssh-keygen -t ed25519 -N "" -C "bot@test" -f "$FIXTURE_ROOT/botkey" >/dev/null 2>&1
	export BOT_SIGNING_KEY="$FIXTURE_ROOT/botkey"
}

@test "already bot: passes through to assert → exit 0" {
	stub_gh_identity "rvsrvs-reduced" "false"
	provision_signing_ok
	export BOT_IDENTITY_REPO="rvsrvs/InductiveKeyPaths"

	run "$BREW_BASH" "$ENSURE_BOT"
	[ "$status" -eq 0 ]
	[[ "$output" == *"Land identity verified"* ]]
}

@test "maintainer login: switch succeeds → assert exit 0" {
	stub_gh_identity "rvsrvs" "false" 0
	provision_signing_ok
	export BOT_IDENTITY_REPO="rvsrvs/InductiveKeyPaths"
	export EXPECTED_BOT_LOGIN="rvsrvs-reduced"

	run "$BREW_BASH" "$ENSURE_BOT"
	[ "$status" -eq 0 ]
	[[ "$output" == *"switched"* || "$output" == *"Land identity verified"* ]]
	[[ "$output" == *"Land identity verified"* ]]
}

@test "wrong login: switch fails → HALT exit 1" {
	stub_gh_identity "rvsrvs" "false" 1
	export BOT_IDENTITY_REPO="rvsrvs/InductiveKeyPaths"

	run "$BREW_BASH" "$ENSURE_BOT"
	[ "$status" -eq 1 ]
	[[ "$output" == *"HALT"* ]]
	[[ "$output" == *"auth switch"* ]]
}

@test "--assert-only with wrong login: no switch, HALT" {
	stub_gh_identity "rvsrvs" "false" 0
	export BOT_IDENTITY_REPO="rvsrvs/InductiveKeyPaths"

	run "$BREW_BASH" "$ENSURE_BOT" --assert-only
	[ "$status" -eq 1 ]
	[[ "$output" == *"--assert-only"* ]]
}

@test "unknown flag → exit 1" {
	run "$BREW_BASH" "$ENSURE_BOT" --nope
	[ "$status" -eq 1 ]
}
