# XORA: typing a developer tool in Terminal before Developer Tools are
# installed offers to install them, like the Mac does for git or clang.
# (Sorted after PackageKit's handler, so this one is the one used.)
[ -n "${BASH_VERSION:-}" ] || return 0

__xora_devtools_list=" gcc g++ cc c++ cpp make cmake ninja gdb clang clang++ clang-format clangd node npm npx corepack pip pip3 cargo rustc rustfmt go gofmt autoconf automake libtool pkg-config "

command_not_found_handle() {
    if [[ "${__xora_devtools_list}" == *" $1 "* ]] && [[ -t 0 ]]; then
        printf '“%s” is one of the Developer Tools, which aren’t installed yet.\n' "$1" >&2
        if xora-devtools install && hash -r && command -v "$1" > /dev/null 2>&1; then
            "$@"
            return $?
        fi
        return 127
    fi
    printf 'bash: %s: command not found\n' "$1" >&2
    return 127
}
