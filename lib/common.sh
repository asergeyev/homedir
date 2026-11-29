# shellcheck shell=bash
# common.sh — Helpers any install script may source (01, 04 and, through funcs.sh, the app installers): as_root says
# why before sudo asks for a password, and anon_git makes git anonymous so public GitHub fetches never wake 1Password.
# Only what macOS ships, since 01 runs before the Command Line Tools. Not run on its own.

# as_root <why> <command> [args]: sudo after a line naming what needs it, so a password prompt never comes unexplained.
# The line goes to stderr, so it shows even when the caller sends the command's output to /dev/null.
as_root() {
  local why=$1
  shift
  if sudo -n true 2>/dev/null; then
    echo "==> sudo (already authorised): $why" >&2
  else
    echo "==> sudo: $why; the password prompt below is for your macOS login" >&2
  fi
  sudo "$@"
}

# anon_git: export what makes every git run after it (git itself, or go and mise fetching through it) anonymous: no
# global or system config, so no SSH insteadOf rewrites and no credential helpers (the CLT's osxkeychain); ssh with no
# agent, keys or prompts, so an ssh URL fails at once instead of asking 1Password; and no terminal prompt for a
# password. Public https fetches work as before. Undo it in a subshell with anon_git_off for what must authenticate.
anon_git() {
  ANON_GIT_SAVED_SOCK=${SSH_AUTH_SOCK:-}
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
  export GIT_ASKPASS=/usr/bin/false SSH_ASKPASS=/usr/bin/false
  export GIT_SSH_COMMAND='ssh -F /dev/null -o BatchMode=yes -o IdentityAgent=none -o IdentitiesOnly=yes'
  unset SSH_AUTH_SOCK
}

# anon_git_off: back to the user's git config and SSH agent (1Password), after anon_git
anon_git_off() {
  unset GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM GIT_TERMINAL_PROMPT GIT_ASKPASS SSH_ASKPASS GIT_SSH_COMMAND
  if [ -n "${ANON_GIT_SAVED_SOCK:-}" ]; then export SSH_AUTH_SOCK=$ANON_GIT_SAVED_SOCK; fi
}
