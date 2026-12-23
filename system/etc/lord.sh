# Sourced by /etc/profile. ash users get Tab inside the lord menu.
case ":$PATH:" in
    *:"$HOME/.local/bin":*) ;;
    *) export PATH="$PATH:$HOME/.local/bin" ;;
esac

if [ -n "${BASH_VERSION:-}" ]; then
    # shellcheck disable=SC3044
    complete -W 'wifi connect packages pkg todo help' lord
fi
