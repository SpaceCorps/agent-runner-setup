#!/bin/sh
# Workflows put tokens in the global git settings; no job may find those of another.
: > /home/ghrunner/SLOT/home/gitconfig
# Open Runner's page shows what runs here; the runner's own log lacks the repository.
logger -t open-runner-ci "$RUNNER_NAME | $GITHUB_REPOSITORY | $GITHUB_RUN_ID | ${GITHUB_HEAD_REF:-$GITHUB_REF_NAME} | $GITHUB_WORKFLOW" || true
sh /usr/local/lib/open-runner/github-runner-usage.sh started || true
