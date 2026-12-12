#!/usr/bin/env python3
"""Canonical ordinary-user Linux installation and transactional update worker."""

import contextlib, fcntl, grp, hashlib, json, os, pathlib, pwd, re
import select, shutil, signal, stat, subprocess, sys, tarfile, tempfile, time

uid = os.geteuid()


class InstallError(RuntimeError):
    def __init__(self, code, message):
        super().__init__(message)
        self.code = code


def fail(message, code="install"):
    raise InstallError(code, message)


def private_group(gid):
    try:
        members = set(grp.getgrgid(gid).gr_mem)
        members.update(user.pw_name for user in pwd.getpwall() if user.pw_gid == gid)
        return members <= {pwd.getpwuid(uid).pw_name}
    except KeyError:
        return False


def private_ancestor(folder):
    for parent in folder.parents:
        info = parent.stat()
        if info.st_uid == uid and not stat.S_IMODE(info.st_mode) & 0o077:
            return True
    return False


def quoted_exec(value):
    result = '"'
    for char in str(value):
        result += (
            "\\" * 4 if char == "\\" else "\\" * 2 + char if char in '"$`' else char
        )
    return result + '"'


def icon_value(value):
    return str(value).replace("\\", "\\\\").replace(" ", "\\s")


def temporary_file(folder, data):
    fd, name = tempfile.mkstemp(prefix=".certifications-", dir=folder)
    with os.fdopen(fd, "w") as f:
        f.write(data)
    os.chmod(name, 0o644)
    return pathlib.Path(name)


def check_dependencies(source):
    library_env = {**os.environ, "LD_LIBRARY_PATH": str(source / "lib"), "LC_ALL": "C"}
    missing = set()
    missing_versions = set()
    for binary in [source / "certifications", *(source / "lib").glob("*.so")]:
        if binary.is_file():
            with binary.open("rb") as elf:
                magic = elf.read(4)
            if magic == b"\x7fELF":
                if shutil.which("ldd") is None:
                    fail("ldd is required to check Linux application libraries.")
                libraries = subprocess.run(
                    ["ldd", str(binary)],
                    capture_output=True,
                    text=True,
                    env=library_env,
                )
                output = libraries.stdout + libraries.stderr
                names = set(
                    re.findall(r"^\s*(\S+)\s+=>\s+not found\s*$", output, re.MULTILINE)
                )
                versions = set(
                    re.findall(r"""version [`'"]([^`'"]+)[`'"] not found""", output)
                )
                missing.update(names)
                missing_versions.update(versions)
                if (libraries.returncode or "not found" in output) and not (
                    names or versions
                ):
                    fail(
                        "Could not inspect Linux dependencies for "
                        + binary.name
                        + ". "
                        + output.strip()
                    )
    if missing or missing_versions:
        details = []
        if missing:
            details.append("missing libraries: " + ", ".join(sorted(missing)))
        if missing_versions:
            details.append(
                "missing symbol versions: " + ", ".join(sorted(missing_versions))
            )
        advice = " Install the matching system packages and retry, or use Certifications in your browser."
        if "libjvm.so" in missing:
            advice += " libjvm.so is provided by a compatible Java runtime."
        fail(
            "Required Linux dependencies are unavailable ("
            + "; ".join(details)
            + ")."
            + advice
        )


def build_identity(value):
    if not isinstance(value, dict):
        fail("Invalid build identity.", "version")
    version = value.get("version")
    number = value.get("build_number")
    if not isinstance(version, str) or not re.fullmatch(
        r"[0-9]{1,9}\.[0-9]{1,9}\.[0-9]{1,9}", version
    ):
        fail("Invalid build version.", "version")
    if isinstance(number, str) and re.fullmatch(r"[0-9]+", number):
        number = int(number)
    if type(number) is not int or not 0 < number <= 2147483647:
        fail("Invalid build number.", "version")
    return {"version": version, "build_number": number}


def read_build(bundle, required=True):
    path = pathlib.Path(bundle) / "data/flutter_assets/version.json"
    if not path.is_file():
        if not required:
            return None
        fail("The application build identity is missing.", "version")
    if path.stat().st_size > 65536:
        fail("The application build identity is too large.", "version")
    try:
        return build_identity(json.loads(path.read_text()))
    except (ValueError, OSError):
        fail("The application build identity could not be read.", "version")


def version_tuple(build):
    return tuple(int(x) for x in build["version"].split("."))


def reject_downgrade(incoming, current):
    if current and (
        version_tuple(incoming) < version_tuple(current)
        or incoming["build_number"] < current["build_number"]
    ):
        fail(
            "A newer version or build is already installed. Restart the application or check again.",
            "downgrade",
        )


def metadata(value):
    if not isinstance(value, dict):
        fail("Invalid release metadata.", "metadata")
    value = value.get("data", value)
    identity = build_identity(value)
    size = value.get("size_bytes")
    digest = value.get("sha256")
    if type(size) is not int or not 0 < size <= 512 * 1024 * 1024:
        fail("Invalid release size.", "metadata")
    if not isinstance(digest, str) or not re.fullmatch(r"[a-fA-F0-9]{64}", digest):
        fail("Invalid release checksum.", "metadata")
    if (
        value.get("filename") != "certifications-linux-x64.tar.gz"
        or value.get("download_url")
        != "/apps/certifications/v1/downloads/linux-x64/tar.gz"
    ):
        fail("Unexpected release platform or download path.", "metadata")
    return {
        **identity,
        "size_bytes": size,
        "sha256": digest.lower(),
        "filename": value["filename"],
        "download_url": value["download_url"],
    }


class InstallPaths:
    def __init__(self):
        if uid == 0:
            fail("Run as your ordinary desktop user, without sudo.", "permission")
        self.base = (
            pathlib.Path(
                os.environ.get(
                    "XDG_DATA_HOME", str(pathlib.Path.home() / ".local/share")
                )
            )
            / "certifications"
        )
        self.bin = pathlib.Path(
            os.environ.get("XDG_BIN_HOME", str(pathlib.Path.home() / ".local/bin"))
        )
        self.desktop_dir = (
            pathlib.Path(
                os.environ.get(
                    "XDG_DATA_HOME", str(pathlib.Path.home() / ".local/share")
                )
            )
            / "applications"
        )
        for folder in (self.base, self.bin, self.desktop_dir):
            if not folder.is_absolute() or any(c in str(folder) for c in "\n\r%"):
                fail(
                    "Installation paths must be absolute and contain no line breaks or percent characters.",
                    "path",
                )
            if folder.is_symlink():
                fail(
                    "An installation directory is a symbolic link; it was not changed.",
                    "path",
                )
            folder.mkdir(parents=True, exist_ok=True)
            info = folder.stat()
            mode = stat.S_IMODE(info.st_mode)
            if info.st_uid != uid or mode & 0o002:
                fail(
                    "Installation directories must be owned by this user and not writable by everyone.",
                    "permission",
                )
            if mode & 0o020 and not (
                private_group(info.st_gid) or private_ancestor(folder)
            ):
                fail(
                    "A group-writable installation directory must use your private user group or be inside a private user directory.",
                    "permission",
                )
        self.app = self.base / "app"
        self.launcher = self.bin / "certifications"
        self.desktop = self.desktop_dir / "com.asodya.certifications.desktop"

    def validate_targets(self):
        if self.app.is_symlink():
            fail(
                "The application destination is a symbolic link; it was not changed.",
                "path",
            )
        if self.launcher.exists() or self.launcher.is_symlink():
            if not self.launcher.is_symlink() or self.launcher.resolve(
                strict=False
            ) != (self.app / "certifications").resolve(strict=False):
                fail(
                    "The launcher path is already used by another file; it was not changed.",
                    "path",
                )
        if self.desktop.is_symlink():
            fail("The desktop entry is a symbolic link; it was not changed.", "path")


@contextlib.contextmanager
def installation_lock(paths):
    path = paths.base / ".install.lock"
    fd = os.open(path, os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW, 0o600)
    try:
        info = os.fstat(fd)
        if (
            not stat.S_ISREG(info.st_mode)
            or info.st_uid != uid
            or stat.S_IMODE(info.st_mode) & 0o077
        ):
            fail("The installation lock is not private to this user.", "permission")
        try:
            fcntl.lockf(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            fail(
                "Another installation or application update is running. Try again after it finishes.",
                "busy",
            )
        recover_transaction(paths)
        yield
    finally:
        os.close(fd)


def extract_verified(archive, release, destination, emit):
    if archive.stat().st_size != release["size_bytes"]:
        fail("The release size does not match. Check for updates again.", "size")
    emit("verifying")
    digest = hashlib.sha256()
    with archive.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    if digest.hexdigest() != release["sha256"]:
        fail(
            "The release checksum does not match. Check for updates again.", "checksum"
        )
    emit("extracting")
    destination.mkdir()
    seen = set()
    members = []
    expanded = 0
    with tarfile.open(archive, "r:gz") as tar:
        for member in tar:
            expanded += member.size
            if len(members) >= 50000 or expanded > 2 * 1024 * 1024 * 1024:
                fail("Release archive exceeds extraction limits.", "archive")
            path = pathlib.PurePosixPath(member.name)
            if (
                path.is_absolute()
                or "\\" in member.name
                or ".." in path.parts
                or not path.parts
                or path.parts[0] != "certifications"
                or str(path) in seen
            ):
                fail("Unsafe release archive path.", "archive")
            if not member.isdir() and not member.isfile():
                fail("Release archive links/devices are not allowed.", "archive")
            seen.add(str(path))
            members.append(member)
        for member in members:
            target = destination.joinpath(*pathlib.PurePosixPath(member.name).parts)
            if member.isdir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            with tar.extractfile(member) as src, target.open("xb") as dst:
                shutil.copyfileobj(src, dst)
            target.chmod(member.mode & 0o755)
    source = destination / "certifications"
    if read_build(source) != build_identity(release):
        fail("The archive version does not match the published release.", "version")
    return source


def launch_ready(binary, timeout=20):
    read_fd, write_fd = os.pipe()
    child = None
    try:
        child = subprocess.Popen(
            [str(binary)],
            env={**os.environ, "CERTIFICATIONS_UPDATE_READY_FD": str(write_fd)},
            pass_fds=(write_fd,),
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
        os.close(write_fd)
        write_fd = -1
        ready, _, _ = select.select([read_fd], [], [], timeout)
        if not ready or os.read(read_fd, 1) != b"R" or child.poll() is not None:
            fail(
                "The replacement application did not start. The previous installation is kept.",
                "restart",
            )
        return child.pid
    except BaseException:
        if child is not None and child.poll() is None:
            child.terminate()
            try:
                child.wait(timeout=3)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait()
        raise
    finally:
        os.close(read_fd)
        if write_fd >= 0:
            os.close(write_fd)


def sync_directory(folder):
    descriptor = os.open(folder, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(descriptor)
    finally:
        os.close(descriptor)


def write_transaction(paths, state):
    journal = paths.base / ".transaction.json"
    temporary = temporary_file(paths.base, json.dumps(state))
    temporary.chmod(0o600)
    with temporary.open("rb") as stream:
        os.fsync(stream.fileno())
    os.replace(temporary, journal)
    sync_directory(paths.base)


def recover_transaction(paths):
    """Undo an uncommitted replacement, including after an interrupted worker.

    The journal is durable before either rename. It is removed only after the
    new process acknowledges a first frame. Recovery runs under the shared lock.
    """
    journal = paths.base / ".transaction.json"
    if not journal.exists():
        return
    if journal.is_symlink() or journal.stat().st_size > 65536:
        fail("The installation recovery journal is invalid.", "recovery")
    state = json.loads(journal.read_text())
    if (
        not isinstance(state, dict)
        or not isinstance(state.get("work"), str)
        or type(state.get("had_app")) is not bool
        or type(state.get("had_launcher")) is not bool
        or not (state.get("desktop") is None or isinstance(state.get("desktop"), str))
    ):
        fail("The installation recovery journal is invalid.", "recovery")
    work = pathlib.Path(state["work"])
    if (
        work.parent != paths.base
        or work.is_symlink()
        or not work.name.startswith((".update-", ".install-"))
    ):
        fail("The installation recovery path is invalid.", "recovery")
    backup = work / "previous-app"
    # If the first rename did not occur, the original app still occupies app.
    # If it did occur, restore it whether activation occurred or not.
    if backup.is_dir() and not backup.is_symlink():
        if paths.app.is_dir() and not paths.app.is_symlink():
            shutil.rmtree(paths.app)
        os.replace(backup, paths.app)
    elif not state["had_app"] and paths.app.is_dir():
        shutil.rmtree(paths.app)
    if not state["had_launcher"] and paths.launcher.is_symlink():
        if paths.launcher.resolve(strict=False) == (
            paths.app / "certifications"
        ).resolve(strict=False):
            paths.launcher.unlink()
    old_desktop = state["desktop"]
    if old_desktop is None:
        if paths.desktop.is_file() and not paths.desktop.is_symlink():
            paths.desktop.unlink()
    else:
        os.replace(temporary_file(paths.desktop_dir, old_desktop), paths.desktop)
    sync_directory(paths.base)
    journal.unlink()
    sync_directory(paths.base)
    if work.is_dir():
        shutil.rmtree(work)


def install_source(paths, source, work, emit, relaunch=False, expected=None):
    paths.validate_targets()
    if paths.desktop.exists() and paths.desktop.stat().st_size > 32768:
        fail(
            "The existing desktop entry is unexpectedly large; it was not changed.",
            "path",
        )
    incoming = read_build(source)
    if expected and incoming != build_identity(expected):
        fail("Release and bundle versions differ.", "version")
    current = read_build(paths.app) if paths.app.exists() else None
    reject_downgrade(incoming, current)
    if not (source / "certifications").is_file() or not os.access(
        source / "certifications", os.X_OK
    ):
        fail("The application executable is missing.", "archive")
    check_dependencies(source)
    stage = work / "app"
    backup = work / "previous-app"
    new_link = None
    new_desktop = None
    transaction_started = False
    try:
        emit("installing")
        shutil.copytree(source, stage)
        if not (stage / "icon.png").is_file():
            fail("The application icon is missing.", "archive")
        descriptor, name = tempfile.mkstemp(prefix=".certifications-", dir=paths.bin)
        os.close(descriptor)
        os.unlink(name)
        new_link = pathlib.Path(name)
        new_link.symlink_to(paths.app / "certifications")
        entry = (
            "[Desktop Entry]\nType=Application\nName=Certifications\n"
            "Comment=Create and take study quizzes\nExec="
            + quoted_exec(paths.launcher)
            + " %u\nIcon="
            + icon_value(paths.app / "icon.png")
            + "\nTerminal=false\nCategories=Education;\n"
            "MimeType=x-scheme-handler/asodya-certifications;\n"
        )
        new_desktop = temporary_file(paths.desktop_dir, entry)
        write_transaction(
            paths,
            {
                "work": str(work),
                "had_app": paths.app.exists(),
                "had_launcher": paths.launcher.is_symlink(),
                "desktop": (
                    paths.desktop.read_text() if paths.desktop.exists() else None
                ),
            },
        )
        transaction_started = True
        if paths.app.exists():
            os.replace(paths.app, backup)
            sync_directory(paths.base)
            sync_directory(work)
        os.replace(stage, paths.app)
        sync_directory(paths.base)
        os.replace(new_link, paths.launcher)
        new_link = None
        os.replace(new_desktop, paths.desktop)
        new_desktop = None
        child = None
        if relaunch:
            emit("restarting")
            child = launch_ready(paths.app / "certifications")
        # This is the commit point. The caller may now remove the old bundle.
        (paths.base / ".transaction.json").unlink()
        sync_directory(paths.base)
        transaction_started = False
        # Refresh only the ordinary user's desktop MIME cache. This advertises
        # our own URI scheme without changing their browser or other defaults.
        desktop_database = shutil.which("update-desktop-database")
        if desktop_database is not None:
            try:
                subprocess.run(
                    [desktop_database, str(paths.desktop_dir)],
                    stdin=subprocess.DEVNULL,
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    timeout=10,
                    check=False,
                )
            except (OSError, subprocess.TimeoutExpired):
                pass
        return child
    finally:
        if transaction_started:
            recover_transaction(paths)
        for item in (new_link, new_desktop):
            if item is not None and (item.exists() or item.is_symlink()):
                item.unlink()


def emit(phase, **extra):
    print(json.dumps({"phase": phase, **extra}), flush=True)


@contextlib.contextmanager
def transaction_workspace(paths, prefix):
    work = pathlib.Path(tempfile.mkdtemp(prefix=prefix, dir=paths.base))
    work.chmod(0o700)
    try:
        yield work
    finally:
        # Keep the sole backup when recovery itself failed/interruption left a journal.
        if not (paths.base / ".transaction.json").exists():
            shutil.rmtree(work, ignore_errors=True)


def worker(paths):
    with installation_lock(paths), transaction_workspace(paths, ".update-") as temp:
        work = pathlib.Path(temp)
        os.chmod(work, 0o700)
        emit(
            "locked",
            work_directory=str(work),
            installed=read_build(paths.app, required=False),
        )
        line = sys.stdin.readline(65537)
        if not line:
            return
        if len(line) > 65536:
            fail("Update command is too large.", "metadata")
        command = json.loads(line)
        if not isinstance(command, dict) or command.get("operation") not in (
            "install",
            "restart",
        ):
            fail("Invalid updater command.", "command")
        if command.get("operation") == "restart":
            emit("restarting")
            pid = launch_ready(paths.app / "certifications")
            emit("complete", process_id=pid)
            return
        release = metadata(command.get("release"))
        current = read_build(paths.app) if paths.app.exists() else None
        reject_downgrade(release, current)
        archive = work / "release.tar.gz"
        source = extract_verified(archive, release, work / "unpack", emit)
        pid = install_source(paths, source, work, emit, relaunch=True, expected=release)
        emit("complete", process_id=pid)


def interrupted(signum, frame):
    raise InstallError(
        "interrupted", "The update was interrupted; the previous installation is kept."
    )


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, interrupted)
    signal.signal(signal.SIGINT, interrupted)
    is_worker = len(sys.argv) == 2 and sys.argv[1] == "worker"
    try:
        paths = InstallPaths()
        if is_worker:
            worker(paths)
        elif len(sys.argv) == 3 and sys.argv[1] == "install":
            with installation_lock(paths), transaction_workspace(
                paths, ".install-"
            ) as temp:
                install_source(
                    paths, pathlib.Path(sys.argv[2]), pathlib.Path(temp), lambda _: None
                )
            print("Installed Certifications. Start it from your applications menu.")
        else:
            fail("Invalid installer command.", "command")
    except (
        OSError,
        ValueError,
        RuntimeError,
        tarfile.TarError,
        subprocess.SubprocessError,
    ) as error:
        if is_worker:
            print(
                json.dumps(
                    {
                        "phase": "error",
                        "code": getattr(error, "code", "install"),
                        "message": str(error),
                    }
                ),
                flush=True,
            )
        else:
            print("Certifications installer: " + str(error), file=sys.stderr)
        raise SystemExit(1)
