#!/usr/bin/env bats
# Tests for .claude/scripts/assert-bot-identity.sh — the land-preflight identity +
# admin-bypass gate. The script reads the active `gh` identity's login
# (`gh api user`) and its repo `permissions.admin` (`gh api repos/<slug>`) and HALTs
# unless login == the expected bot AND admin == false.
#
# Each test installs a `gh` stub on the fixture PATH that branches on its argv and
# echoes fixture-controlled values, so the pass/HALT logic the script owns is
# exercised without a network call or a real GitHub identity. `BOT_IDENTITY_REPO`
# pins the repo slug so the stub only has to answer `gh api user` and
# `gh api repos/<slug>`.
load 'lib/test-utils.bash'

ASSERT_BOT="${BATS_TEST_DIRNAME}/../assert-bot-identity.sh"

setup() { setup_fixture; }
teardown() { teardown_fixture; }

# stub_gh <login> <admin>
#
# Installs a `gh` stub answering:
#   gh api user --jq .login        → <login>
#   gh api repos/<slug> --jq …     → <admin>   (true|false)
# Pass login="" to simulate an unauthenticated `gh` (empty login output).
stub_gh() {
    local login="$1" admin="$2"
    {
        printf '#!/usr/bin/env bash\n'
        printf 'case "$*" in\n'
        printf '  "api user "*) printf "%%s\\n" "%s" ;;\n' "$login"
        printf '  "api repos/"*) printf "%%s\\n" "%s" ;;\n' "$admin"
        printf '  *) exit 0 ;;\n'
        printf 'esac\n'
    } >"$STUB_BIN/gh"
    chmod +x "$STUB_BIN/gh"
}

# ---------------------------------------------------------------------------
# Non-admin bot identity → PASS (the sanctioned land identity)
# ---------------------------------------------------------------------------

@test "non-admin bot: login==rvsrvs-reduced, admin==false → exit 0" {
    stub_gh "rvsrvs-reduced" "false"

    BOT_IDENTITY_REPO="rvsrvs/InductiveKeyPaths" run bash "$ASSERT_BOT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Land identity verified"* ]]
    [[ "$output" == *"rvsrvs-reduced"* ]]
}

# ---------------------------------------------------------------------------
# Admin identity → HALT (an admin can bypass the master ruleset)
# ---------------------------------------------------------------------------

@test "admin identity: admin==true → HALT (exit 1)" {
    stub_gh "rvsrvs-reduced" "true"

    BOT_IDENTITY_REPO="rvsrvs/InductiveKeyPaths" run bash "$ASSERT_BOT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"HALT"* ]]
    [[ "$output" == *"admin"* ]]
}

# ---------------------------------------------------------------------------
# The maintainer's admin identity (rvsrvs) → HALT on BOTH counts; the admin
# report wins only after the login check — a wrong login HALTs first.
# ---------------------------------------------------------------------------

@test "maintainer identity: login==rvsrvs → HALT on wrong login (exit 1)" {
    stub_gh "rvsrvs" "true"

    BOT_IDENTITY_REPO="rvsrvs/InductiveKeyPaths" run bash "$ASSERT_BOT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"HALT"* ]]
    [[ "$output" == *"rvsrvs"* ]]
    [[ "$output" == *"not the bot"* ]]
}

# ---------------------------------------------------------------------------
# Wrong non-admin login → HALT (must be the specific bot, not just any non-admin)
# ---------------------------------------------------------------------------

@test "wrong non-admin login: login==someone-else, admin==false → HALT (exit 1)" {
    stub_gh "someone-else" "false"

    BOT_IDENTITY_REPO="rvsrvs/InductiveKeyPaths" run bash "$ASSERT_BOT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"HALT"* ]]
    [[ "$output" == *"not the bot"* ]]
}

# ---------------------------------------------------------------------------
# EXPECTED_BOT_LOGIN override → the gate keys off the configured bot name
# ---------------------------------------------------------------------------

@test "EXPECTED_BOT_LOGIN override: matching login passes" {
    stub_gh "other-bot" "false"

    EXPECTED_BOT_LOGIN="other-bot" BOT_IDENTITY_REPO="rvsrvs/InductiveKeyPaths" \
        run bash "$ASSERT_BOT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"other-bot"* ]]
}

# ---------------------------------------------------------------------------
# Unauthenticated gh (empty login) → HALT before the admin check
# ---------------------------------------------------------------------------

@test "unauthenticated gh: empty login → HALT (exit 1)" {
    stub_gh "" "false"

    BOT_IDENTITY_REPO="rvsrvs/InductiveKeyPaths" run bash "$ASSERT_BOT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"HALT"* ]]
    [[ "$output" == *"active 'gh' identity"* ]]
}

# ---------------------------------------------------------------------------
# gh absent entirely → HALT (cannot verify the identity)
# ---------------------------------------------------------------------------

@test "gh not installed: HALT (exit 1)" {
    isolate_path # scrub PATH to a controlled core-utils set (no gh)

    BOT_IDENTITY_REPO="rvsrvs/InductiveKeyPaths" run bash "$ASSERT_BOT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"HALT"* ]]
    [[ "$output" == *"'gh' is not installed"* ]]
}
