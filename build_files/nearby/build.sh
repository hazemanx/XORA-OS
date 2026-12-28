#!/bin/bash
# Compiles the Quick Share half of XORA Nearby (GPL-3.0; this folder plus the
# pinned rquickshare release are its full source). Output in /out.
set -euxo pipefail
SRC="${1:-/ctx/nearby}"; OUT="${2:-/out}"
if command -v dnf5 > /dev/null; then
    dnf5 -y install --setopt=install_weak_deps=False git cargo gcc protobuf-compiler dbus-devel pkgconf-pkg-config perl-interpreter python3
fi
W="$(mktemp -d)"; cp -r "${SRC}/Cargo.toml" "${SRC}/src" "${W}/"; cd "${W}"
git init -q rquickshare; cd rquickshare
git fetch -q --depth 1 https://github.com/Martichou/rquickshare.git 378d8ae969941bee4bf60ad34ac9cf8bb7005eb7
git checkout -q FETCH_HEAD
python3 - <<'PY'
import re
# A sender's file name was joined to the Downloads folder as it came, so
# "/home/you/.bashrc" or "../x" could land anywhere. Keep only the last part.
p = "core_lib/src/hdl/inbound.rs"; s = open(p).read()
a = s.index("for file in &introduction.file_metadata {"); b = s.index("let metadata = TransferMetadata {", a)
block = s[a:b]; assert block.count("file.name()") >= 4
block = block.replace("file.name()", "name").replace("for file in &introduction.file_metadata {", """for file in &introduction.file_metadata {
                let name: String = file.name().rsplit(['/', '\\\\\\\\']).next().unwrap_or("").chars().filter(|c| !c.is_control()).collect();
                let name = if name.is_empty() || name == "." || name == ".." { "File".to_owned() } else { name };
                let name = name.as_str();""".replace("\\\\\\\\", "\\\\"), 1)
s = s[:a] + block + s[b:]; open(p, "w").write(s)
# The name people see is the one set in Nearby, not the network name.
n = 0
for p in ("core_lib/src/hdl/outbound.rs", "core_lib/src/hdl/mdns.rs"):
    s = open(p).read(); n += s.count("sys_metrics::host::get_hostname()?")
    open(p, "w").write(s.replace("sys_metrics::host::get_hostname()?", 'std::env::var("XORA_QUICKSHARE_NAME")?'))
assert n == 3, n
# A network name can't have spaces or apostrophes; people's names do.
p = "core_lib/src/hdl/mdns.rs"; s = open(p).read(); old = """            &name,
            &hostname,
"""
assert old in s
open(p, "w").write(s.replace(old, """            &name,
            &format!("xora-{}.local.", String::from_utf8_lossy(&endpoint_id).to_lowercase()),
"""))
# Never switch Bluetooth on behind the user's back.
p = "core_lib/src/hdl/blea.rs"; s = open(p).read()
assert "adapter.set_powered(true).await?;" in s
open(p, "w").write(s.replace("adapter.set_powered(true).await?;", 'if !adapter.is_powered().await? { return Err(anyhow::anyhow!("Bluetooth is off")); }'))
PY
git diff --stat; git diff core_lib/src/hdl/inbound.rs
cd ..; cp rquickshare/core_lib/Cargo.lock . 2>/dev/null || true
# The locked bluer doesn't compile with current Rust; its next fix release does.
cargo update -p bluer 2>&1 | tail -3
cargo build --release 2>&1 | tail -30; test "${PIPESTATUS[0]}" = 0
test -x target/release/xora-quickshare
install -D -m 0755 target/release/xora-quickshare "${OUT}/usr/libexec/xora/xora-quickshare"
install -D -m 0644 rquickshare/LICENSE "${OUT}/usr/share/licenses/xora-quickshare/LICENSE"
ls -l "${OUT}/usr/libexec/xora/"

# The Speed Test's engine: clang -O2, the same as on every other machine.
command -v dnf5 > /dev/null && dnf5 -y install --setopt=install_weak_deps=False clang
mkdir -p "${OUT}/usr/lib/xora"
clang -O2 -s -o "${OUT}/usr/lib/xora/speed" "$(dirname "${SRC}")/speed/speed.c" -lm -lpthread
"${OUT}/usr/lib/xora/speed" 0.1 | tail -1 | grep -q '"ok": true'
