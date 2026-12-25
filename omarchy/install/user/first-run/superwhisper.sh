#!/bin/bash

# Only configure Superwhisper for users who already selected it.
# New users get local Voxtype when they link their first agent.

set -e

if omarchy-pkg-present superwhisper-bin && [[ $(omarchy-default-dictation 2>/dev/null) == "superwhisper" ]]; then
  omarchy-install-dictation-superwhisper --background
fi
