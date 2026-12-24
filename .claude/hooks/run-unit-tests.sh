#!/usr/bin/env bash
# Stop hook: runs the unit tests when the code changed since the last passing run.
# Exit 0 lets Claude stop. Exit 2 sends the output on stderr back to Claude.

input=$(cat)
cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}" || exit 0

state=target/.unit-tests-passed
current=$(find src pom.xml -type f -print0 | sort -z | xargs -0 sha1sum | sha1sum)
[ -f "$state" ] && [ "$(cat "$state")" = "$current" ] && exit 0

# A unit test is a *Test.java file that starts no application context and no database.
classes=$(grep -rLE 'IntegrationTestBase|SpringBootTest|DataJpaTest|EmbeddedPostgres|AutoConfigureEmbeddedDatabase' \
    src/test/java --include='*Test.java' | sed 's|.*/||; s|\.java$||' | paste -sd, -)
[ -n "$classes" ] || exit 0

if output=$(./mvnw -B -ntp -q test -Dtest="$classes" 2>&1); then
    mkdir -p target
    printf '%s\n' "$current" > "$state"
    exit 0
fi

# Claude already got one chance to fix this. Warn the user instead of looping.
if printf '%s' "$input" | grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true'; then
    echo '{"systemMessage":"Unit tests are still failing. Run ./mvnw test to see why."}'
    exit 0
fi

{
    echo "Unit tests failed. Fix the cause; do not delete or weaken tests."
    printf '%s\n' "$output" | tail -n 40
} >&2
exit 2
