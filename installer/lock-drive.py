"""Changes the installer so "use the whole disk" always locks it, with a random
key nobody has to see. The password made in the welcome screens replaces it.
Stops the build if the installer looks different from what this expects."""
import importlib.util, pathlib
p = pathlib.Path(importlib.util.find_spec("pyanaconda").origin).parent / "modules/storage/partitioning/automatic/automatic_partitioning.py"
s = p.read_text()
at = '        log.debug("Executing the automatic partitioning.")\n'
assert s.count(at) == 1, "the installer's disk step changed"
s = s.replace(at, at + '''
        # XORA: always locked. /usr/libexec/xora/drive-lock takes over from here.
        if not self._request.encrypted:
            import os, secrets
            key = secrets.token_urlsafe(32)
            fd = os.open("/run/xora-drive-key", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
            with os.fdopen(fd, "w") as f:
                f.write(key)
            self._request.encrypted = True
            self._request.passphrase = key
''')
compile(s, str(p), "exec")
p.write_text(s)
print("the installer locks the drive:", p)
