#!/bin/bash
# Installs a local Git pre-push hook that hard-blocks accidental Loop pushes to refs/heads/main
# (Lesson L-008 defense-in-depth) while keeping normal maintainer pushes from `main` smooth.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
GIT_COMMON_DIR="$(git -C "$REPO_ROOT" rev-parse --git-common-dir)"
case "$GIT_COMMON_DIR" in
  /*) HOOK_PATH="$GIT_COMMON_DIR/hooks/pre-push" ;;
  *)  HOOK_PATH="$REPO_ROOT/$GIT_COMMON_DIR/hooks/pre-push" ;;
esac

mkdir -p "$(dirname "$HOOK_PATH")"

cat > "$HOOK_PATH" <<'HOOK'
#!/bin/bash
# MacOverseas local pre-push guard (L-008):
# - Blocks pushing to refs/heads/main whenever MACOVERSEAS_LOOP=1 OR the local branch is loop/* or t3/*.
# - Blocks deleting refs/heads/main unconditionally.
set -euo pipefail

REMOTE_NAME="${1:-origin}"
CURRENT_BRANCH="$(git symbolic-ref --quiet --short HEAD 2>/dev/null || echo "")"

while read -r local_ref local_sha remote_ref remote_sha; do
  [ -z "${remote_ref:-}" ] && continue
  if [ "$remote_ref" = "refs/heads/main" ]; then
    if [ "$local_sha" = "0000000000000000000000000000000000000000" ]; then
      echo "ERROR [pre-push]: Deleting remote main branch ($REMOTE_NAME) is blocked." >&2
      exit 1
    fi
    if [ "${MACOVERSEAS_LOOP:-0}" = "1" ]; then
      echo "ERROR [pre-push]: MACOVERSEAS_LOOP=1 forbids pushing directly to $REMOTE_NAME main. Push to refs/heads/loop/<slug> instead." >&2
      exit 1
    fi
    case "$CURRENT_BRANCH" in
      loop/*|t3/*)
        echo "ERROR [pre-push]: Refusing to push automation branch '$CURRENT_BRANCH' directly to $REMOTE_NAME main (L-008). Use 'git push -u $REMOTE_NAME HEAD:refs/heads/$CURRENT_BRANCH'." >&2
        exit 1
        ;;
    esac
  fi
done

exit 0
HOOK

chmod +x "$HOOK_PATH"
echo "Installed pre-push guard at: $HOOK_PATH"
