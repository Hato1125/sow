#!/bin/sh

readonly PKG_CONF='./pkg.conf'
readonly DOT_CONF='./dot.conf'
readonly NL='
'

dryrun=false
force=false

help() {
  cat <<'EOF'
Usage: sow [COMMAND] [OPTION]... [TARGET]...
Self-contained dotfile bootstrapper.

Commands
  deploy
    deploy targets; with no TARGET, deploy all
  help
    display this help and exit

Options
  -n
    dry run; print actions without executing them
  -f
    force; replace conflicting files and links instead of failing

Targets
  pkg
    packages
  dot
    dotfiles
EOF
}

die() {
  printf 'sow: %s\n' "$*" >&2
  exit 1
}

usage_error() {
  printf 'sow: %s\n' "$*" >&2
  printf "Try 'sow help' for more information.\n" >&2
  exit 2
}

quote() {
  case $1 in
    '' | *[!A-Za-z0-9_./:@%+=,-]*)
      printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"
      ;;
    *) printf '%s' "$1" ;;
  esac
}

quote_words() (
  words=
  for word in "$@"; do
    words="$words${words:+ }$(quote "$word")"
  done
  printf '%s' "$words"
)

run() {
  if $dryrun; then
    printf '%s\n' "$(quote_words "$@")"
  else
    "$@" || exit 1
  fi
}

install_pkgs() (
  [ -f "$PKG_CONF" ] || die "$PKG_CONF: not found"

  installer=
  pkgs=

  installer() {
    installer=$(quote_words "$@")
  }

  pkg() {
    pkgs="$pkgs${pkgs:+ }$(quote_words "$@")"
  }

  . "$PKG_CONF"

  [ -n "$installer" ] || die "$PKG_CONF: no installer defined"
  [ -n "$pkgs" ] || die "$PKG_CONF: no packages defined"

  eval "run $installer $pkgs"
)

for_each_pair() {
  fn=$1
  shift

  [ $(($# % 2)) -eq 0 ] || die "$DOT_CONF: paths must be source-destination pairs"

  while [ $# -gt 0 ]; do
    "$fn" "$1" "$2"
    shift 2
  done
}

validate_pair() {
  [ -n "$1" ] && [ -n "$2" ] || die "$DOT_CONF: paths must not be empty"
  [ -e "$1" ] || die "$DOT_CONF: $1: source not found"

  case $dsts in
    *"$NL$2$NL"*)
      die "$DOT_CONF: $2: duplicate destination"
      ;;
  esac
  dsts=$dsts$2$NL
}

validate_copy() {
  validate_pair "$1" "$2"

  [ -f "$1" ] || die "$DOT_CONF: $1: copy source must be a regular file"
  [ ! -d "$2" ] || [ -L "$2" ] || die "$DOT_CONF: $2: copy destination is a directory"
}

remove_conflict() {
  $force || die "$1: destination conflict"
  [ ! -d "$1" ] || [ -L "$1" ] || die "$1: destination conflict"

  run rm -- "$1"
}

# Dry runs keep a link they report as removed, so once a link at dst or
# above is removed, skip conflict checks rather than follow it.
link_path() (
  src=$1
  dst=$2
  replaced=${3:-false}

  if ! $replaced && [ -L "$dst" ]; then
    if real=$(realpath -- "$dst" 2>/dev/null) &&
      [ "$real" = "$(realpath -- "$src")" ]; then
      exit 0
    fi
    remove_conflict "$dst"
    replaced=true
  fi

  if [ -d "$src" ] && [ ! -L "$src" ]; then
    if ! $replaced && [ -e "$dst" ] && [ ! -d "$dst" ]; then
      remove_conflict "$dst"
    fi

    run mkdir -p -- "$dst"

    for child in "$src"/* "$src"/.[!.]* "$src"/..?*; do
      [ -e "$child" ] || [ -L "$child" ] || continue
      link_path "$child" "$dst/${child##*/}" "$replaced" || exit 1
    done
  else
    if ! $replaced && [ -e "$dst" ]; then
      remove_conflict "$dst"
    fi

    run mkdir -p -- "$(dirname "$dst")"
    run ln -s -- "$src" "$dst"
  fi
)

deploy_link() {
  src=$(realpath -- "$1") || exit 1
  link_path "$src" "$2" || exit 1
}

deploy_copy() {
  src=$(realpath -- "$1") || exit 1
  dst=$2

  if [ -L "$dst" ]; then
    run rm -- "$dst"
  elif [ -e "$dst" ]; then
    cmp -s -- "$src" "$dst" && return 0
    remove_conflict "$dst"
  fi

  run mkdir -p -- "$(dirname "$dst")"
  run cp -- "$src" "$dst"
}

install_dots() (
  [ -f "$DOT_CONF" ] || die "$DOT_CONF: not found"

  dsts=$NL

  link() { for_each_pair validate_pair "$@"; }
  copy() { for_each_pair validate_copy "$@"; }
  . "$DOT_CONF"

  [ "$dsts" != "$NL" ] ||
    die "$DOT_CONF: no links or copies defined"

  link() { for_each_pair deploy_link "$@"; }
  copy() { for_each_pair deploy_copy "$@"; }
  . "$DOT_CONF"
)

cmd=${1-}
[ $# -gt 0 ] && shift

while getopts ":nf" opt; do
  case $opt in
    n) dryrun=true ;;
    f) force=true ;;
    *) usage_error "unknown option: -$OPTARG" ;;
  esac
done
shift $((OPTIND - 1))

[ $# -gt 0 ] || set -- pkg dot

case $cmd in
  deploy)
    for target in "$@"; do
      case $target in
        pkg | dot) ;;
        *) usage_error "unknown target: $target" ;;
      esac
    done

    for target in "$@"; do
      case $target in
        pkg) install_pkgs || exit 1 ;;
        dot) install_dots || exit 1 ;;
      esac
    done
    ;;
  help | '') help ;;
  *) usage_error "unknown command: $cmd" ;;
esac
