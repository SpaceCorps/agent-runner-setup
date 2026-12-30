#!/bin/sh
# Workflows put tokens in the global git settings; no job may find those of another.
: > /home/ghrunner/SLOT/home/gitconfig
sh /usr/local/lib/open-runner/github-runner-usage.sh completed || true
