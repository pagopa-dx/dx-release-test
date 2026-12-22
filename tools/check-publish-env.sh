#!/bin/sh
# Release e2e probe: fails when an nx release publish invocation receives
# credentials meant for the other publisher group. It never prints values.
set -eu
probe=$1
fail() { echo "::error::$probe publish environment: $1"; exit 1; }
case "$probe" in
  scoped)
    test -n "${NX_RELEASE_PUBLISH_GITHUB_TOKEN:-}" || fail "scoped token missing"
    test -z "${GH_TOKEN:-}" || fail "GH_TOKEN present"
    test -z "${GITHUB_TOKEN:-}" || fail "GITHUB_TOKEN present"
    ;;
  standard)
    test -n "${GH_TOKEN:-}" || fail "GH_TOKEN missing"
    test -z "${NX_RELEASE_PUBLISH_GITHUB_TOKEN:-}" || fail "scoped token present"
    ;;
  *) fail "unknown probe" ;;
esac
test -z "${GH_APP_KEY:-}" || fail "GH_APP_KEY present"
test -z "${GH_APP_CLIENT_ID:-}" || fail "GH_APP_CLIENT_ID present"
echo "$probe publish environment ok"
