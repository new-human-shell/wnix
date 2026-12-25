#!/bin/bash

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/base-test.sh"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME=$work/home PATH="$work/bin:$ROOT/bin:$PATH"
export OMARCHY_VOXTYPE_MODEL=$work/ggml-base.en.bin
mkdir -p "$work/bin" "$HOME"
printf 'test model\n' >"$OMARCHY_VOXTYPE_MODEL"
config=$HOME/.config/omarchy/defaults/dictation

# Run the real account-add and dictation commands. Stub the agent, desktop
# and audio endpoints. No account, microphone or user service is touched.
for tool in omarchy-install-ai-cli omarchy-agent-account-dispatch omarchy-agent-launcher \
  omarchy-agent-usage-update omarchy-agent-logo omarchy-shell omarchy-i18n \
  omarchy-notification-send omarchy-hw-vulkan; do
  printf '#!/bin/bash\nexit 0\n' >"$work/bin/$tool"
  chmod +x "$work/bin/$tool"
done
cat >"$work/bin/omarchy-agent-account-state" <<'SH'
#!/bin/bash
signed=false
[[ -e $HOME/linked ]] && signed=true
jq -n --arg home "$HOME/.codex" --argjson signed "$signed" '[{accounts:[{home:$home,signedIn:$signed}]}]'
SH
cat >"$work/bin/codex" <<'SH'
#!/bin/bash
[[ $1 == "login" && -z ${FAIL_LOGIN:-} ]] && touch "$HOME/linked"
SH
cat >"$work/bin/systemctl" <<'SH'
#!/bin/bash
echo "$*" >> "$HOME/services"
exit "${SERVICE_EXIT:-0}"
SH
cat >"$work/bin/voxtype" <<'SH'
#!/bin/bash
echo "$*" >> "$HOME/voice"
[[ $1 != "status" ]] || echo recording
SH
cat >"$work/bin/omarchy-restart-hyprctl" <<'SH'
#!/bin/bash
echo reload >> "$HOME/session"
SH
chmod +x "$work/bin/"{codex,systemctl,voxtype,omarchy-restart-hyprctl,omarchy-agent-account-state}

omarchy-agent-dictation
omarchy-agent-account-add --check >/dev/null
if FAIL_LOGIN=1 omarchy-agent-account-add codex; then fail "failed login must fail"; fi
[[ ! -e $config && ! -e $HOME/services ]] || fail "no activation before a successful link"
pass "neither checking nor cancelling sign-in enables dictation"

omarchy-agent-account-add --events codex >"$work/events"
grep -q '^@@omarchy done' "$work/events" || fail "agent sign-in completed"
[[ $(< "$config") == "voxtype" && $(< "$HOME/session") == "reload" ]] || fail "new link selects Voxtype and reloads bindings"
[[ $(< "$HOME/services") == "--user start voxtype.service" ]] || fail "link starts the user service"
[[ -f $HOME/.config/voxtype/config.toml && $HOME/.local/share/voxtype/models/ggml-base.en.bin -ef $OMARCHY_VOXTYPE_MODEL ]] || fail "offline model and settings ready"
[[ ! -e $HOME/voice ]] || fail "link does not record or download anything"
omarchy-dictation start
omarchy-dictation stop
[[ $(< "$HOME/voice") == $'record start\nstatus\nrecord stop' ]] || fail "push-to-talk reaches the local adapter"
pass "link enables local press and release without recording on sign-in"

omarchy-agent-dictation --linked
[[ $(wc -l <"$HOME/services") == 1 ]] || fail "a second link leaves the session alone"
omarchy-agent-dictation
[[ $(wc -l <"$HOME/services") == 2 ]] || fail "next login resumes the service"
printf 'hex\n' >"$config"
omarchy-agent-dictation --linked
[[ $(< "$config") == "hex" ]] || fail "a manual selection survives"
rm "$config"
omarchy-agent-dictation --linked
[[ ! -e $config ]] || fail "a removed selection stays removed"
pass "subsequent sign-ins respect user changes"

export HOME=$work/another
mkdir -p "$HOME"
SERVICE_EXIT=1 omarchy-agent-account-add codex >"$work/output" 2>&1 || fail "voice failure must not fail sign-in"
[[ -e $HOME/linked && ! -e $HOME/.config/omarchy/defaults/dictation ]] || fail "failed service activation leaves setup pending"
omarchy-agent-dictation
[[ $(omarchy-default-dictation) == "voxtype" ]] || fail "existing signed-in account should retry at login"
pass "an existing link activates dictation after an earlier service failure"
