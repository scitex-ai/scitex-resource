#!/usr/bin/env bash
# Run one of the release scripts of this directory inside the CI container.
#
#   bash .github/ci/exec-in-sif.sh run-in-sif.sh 3.12
#
# Runs on the runner, outside the container. The workflow sets, from the
# repository's Actions variables:
#   SCITEX_CI_APPTAINER   path to the Apptainer executable or shim
#   SCITEX_CI_SIF         path to the CI image
#
# A missing or unknown executable or image is an error: there is no fallback to
# an installation on the bare runner.
set -euo pipefail

INNER="${1:?inner script name required (relative to .github/ci/)}"
shift
case "$INNER" in
build-in-sif.sh | publish-in-sif.sh | run-in-sif.sh) ;;
*)
    echo "::error::unknown inner script: $INNER"
    exit 1
    ;;
esac

APPTAINER="${SCITEX_CI_APPTAINER:?SCITEX_CI_APPTAINER not set (repo Actions Variable)}"
SIF="${SCITEX_CI_SIF:?SCITEX_CI_SIF not set (repo Actions Variable)}"
# An Actions variable holds a leading "~" as it is: the shell does not expand it.
APPTAINER="${APPTAINER/#\~\//$HOME/}"
SIF="${SIF/#\~\//$HOME/}"

# Not every runner has the shim that the variable names. The digest decides
# below, not the path.
[ -x "$APPTAINER" ] || APPTAINER=/usr/bin/apptainer
[ -x "$APPTAINER" ] || {
    echo "::error::no Apptainer at $APPTAINER on $(hostname)"
    exit 1
}
[ -f "$SIF" ] || {
    echo "::error::no CI image at $SIF on $(hostname)"
    exit 1
}

digest="$(sha256sum "$APPTAINER" | cut -d' ' -f1)"
case "$digest" in
7bdb501fdddbb7264b4e4d6038e0ec27201f63e217519e5f7f0db950c9285ddd) ;; # Apptainer 1.5.3
5dc04ef6490f8349a3b5db2a07a3447ac492320078e14b11eace14caa3230aba) ;; # Apptainer 1.5.5
*)
    echo "::error::Apptainer on $(hostname) is not a build we have checked: $digest"
    exit 1
    ;;
esac
digest="$(sha256sum "$SIF" | cut -d' ' -f1)"
[ "$digest" = aa5836a6c317640d7e20f01eb79aa7385b3dca2f369b595065c50ba3dd34a7d5 ] || {
    echo "::error::the image on $(hostname) is not the one we have checked: $digest"
    exit 1
}

# The inner scripts write to /tmp. Give them a directory of this job, which the
# runner empties, and not the /tmp of the machine.
STATE="$(mktemp -d "${RUNNER_TEMP:?job-owned runner temporary directory required}/scitex-resource.XXXXXX")"
mkdir -p "$STATE/tmp" "$STATE/apptainer-tmp"
export APPTAINER_TMPDIR="$STATE/apptainer-tmp"

exec "$APPTAINER" exec --pwd "$PWD" --bind "$PWD" --bind "$STATE/tmp:/tmp" \
    "$SIF" bash ".github/ci/$INNER" "$@"
