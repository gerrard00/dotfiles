be-repl() {
  local build=false
  local preload=""

  while (( $# > 0 )); do
    case "$1" in
      -b|--build) build=true ;;
      -h|--help)
        echo "Usage: be-repl [-b|--build] [commands-file]"
        echo "  Starts the curbwaste-backend Nest REPL from the compiled dist."
        echo "  -b, --build     run 'npx nest build' first"
        echo "  commands-file   lines to run first; the REPL stays open afterwards"
        return 0
        ;;
      *) preload="$1" ;;
    esac
    shift
  done

  local root
  root=$(git rev-parse --show-toplevel 2>/dev/null)
  if [[ -z "$root" || ! -f "$root/src/repl.ts" ]]; then
    echo "Error: run be-repl inside a curbwaste-backend worktree" >&2
    return 1
  fi

  if [[ -n "$preload" && ! -f "$preload" ]]; then
    echo "Error: commands file not found: $preload" >&2
    return 1
  fi
  [[ -n "$preload" ]] && preload=${preload:A}

  (
    cd "$root" || exit 1

    if $build; then
      npx nest build || exit 1
    fi

    if [[ ! -f dist/repl.js ]]; then
      echo "Error: dist/repl.js missing; rerun with --build" >&2
      exit 1
    fi

    echo "⚠️  The REPL boots the full AppModule: @Cron jobs run in it too." >&2

    if [[ -n "$preload" ]]; then
      cat "$preload" - | scripts/with-env.sh node dist/repl.js
    else
      scripts/with-env.sh node dist/repl.js
    fi
  )
}
