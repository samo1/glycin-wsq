# glycin-wsq

[![COPR build status](https://copr.fedorainfracloud.org/coprs/samo64/glycin-wsq/package/glycin-wsq/status_image/last_build.png)](https://copr.fedorainfracloud.org/coprs/samo64/glycin-wsq/package/glycin-wsq/)

Open **WSQ fingerprint images** (`.wsq`) in **GNOME Image Viewer** (Loupe).

WSQ (Wavelet Scalar Quantization) is the FBI/NIST compression format for 500 ppi fingerprint images, used in ANSI/NIST-ITL transactions and biometric enrollment systems. GNOME's image viewer can't open these files out of the box; it shows *"Unknown image format"*. This add-on teaches it the format.

## Features

- Opens `.wsq` files in Loupe and in other apps that use GNOME's image loading library [glycin](https://gitlab.gnome.org/GNOME/glycin).
- Recognizes WSQ files by their content, so files without the `.wsq` extension open too.
- Shows the image in 8-bit grayscale, at full resolution. The physical size comes from the scan resolution (for example 500 ppi).
- Decodes the same pixels as NIST's reference decoder (verified against JNBIS, a Java port of NIST NBIS).
- Runs sandboxed, like GNOME's own image loaders, so problems with a damaged or malicious file stay contained. Damaged files show a clear error message.
- Never overrides a WSQ file type definition that your system may ship in the future.

## Requirements

- **GNOME Image Viewer (Loupe) installed from your distribution**, not from Flathub. The Flatpak version uses its own bundled loaders and won't see this add-on.
- **glycin 2.1.x**. Fedora 44 ships `glycin-loaders` 2.1.5. Check with `rpm -q glycin-loaders`.
- To build from source: **Rust and libseccomp headers**. The Fedora package below doesn't need them.

  ```sh
  sudo dnf install cargo libseccomp-devel
  ```

Tested on Fedora 44 with Loupe 50.0, glycin 2.1.5 and Rust 1.100.

## Installation

### Fedora 44: install the package (recommended)

```sh
sudo dnf copr enable samo64/glycin-wsq
sudo dnf install glycin-wsq
```

**Then close all Loupe windows** and open a `.wsq` file. Updates come with `sudo dnf upgrade`, and `sudo dnf remove glycin-wsq` uninstalls it.

The package is built in [Fedora COPR](https://copr.fedorainfracloud.org/coprs/samo64/glycin-wsq/) for x86_64 and aarch64. It installs into `/usr` (the same places as Fedora's own glycin loaders) and requires glycin 2.1.x, so `dnf` won't install it on a system with an incompatible glycin.

### From source, for your user (no root needed)

```sh
git clone https://github.com/samo1/glycin-wsq.git glycin-wsq
cd glycin-wsq
scripts/install.sh --set-default
```

Double-clicking a `.wsq` file opens it in Loupe, unless you have already picked another app for WSQ files. `--set-default` makes Loupe the default even then. Leave it out to keep your current choice.

**Then close all Loupe windows** and open a `.wsq` file. Loupe only notices new image formats when it starts.

### From source, for all users of the computer

```sh
sudo scripts/install.sh --system
```

This installs into `/usr/local`. The script builds the program as your normal user, so no files in the project folder end up owned by root. Double-click opens `.wsq` files in Loupe for every user who hasn't picked another app for them.

### What gets installed

| What | Per user | System-wide |
|------|----------|-------------|
| Image loader program | `~/.local/libexec/glycin-loaders/2+/glycin-wsq` | `/usr/local/libexec/glycin-loaders/2+/glycin-wsq` |
| Loader registration | `~/.local/share/glycin-loaders/2+/conf.d/glycin-wsq.conf` | `/usr/local/share/glycin-loaders/2+/conf.d/glycin-wsq.conf` |
| File type `image/x-wsq` | `~/.local/share/mime/packages/glycin-wsq.xml` | `/usr/local/share/mime/packages/glycin-wsq.xml` |
| Open WSQ files with Loupe (hidden entry, not shown in menus) | `~/.local/share/applications/glycin-wsq-loupe.desktop` | `/usr/local/share/applications/glycin-wsq-loupe.desktop` |
| Default app (optional, `--set-default`) | line in `~/.config/mimeapps.list` | — |

If your system already defines the `image/x-wsq` file type, the installer leaves it alone and only adds the loader.

### Updating

```sh
git pull
scripts/install.sh            # or: sudo scripts/install.sh --system
```

Then restart Loupe.

## Usage

- Double-click a `.wsq` file in Files (Nautilus).
- From a terminal: `loupe finger.wsq`
- The properties panel in Loupe shows the image size and the format "WSQ".

## Uninstalling

```sh
scripts/uninstall.sh                 # per-user install
sudo scripts/uninstall.sh --system   # system-wide install
```

This removes everything listed under [What gets installed](#what-gets-installed), including the default-app setting if the installer made it. Other default-app settings are kept.

## Troubleshooting

**Loupe still says "Unknown image format".**
Close *all* Loupe windows and open the file again. Then check that the file type is recognized:

```sh
gio info -a standard::content-type finger.wsq     # should print image/x-wsq
```

If it prints something else, run `scripts/install.sh` again and watch its output. The last line before "Done" should be *"Verified: WSQ files are detected as image/x-wsq"*.

**Double-clicking opens a different app.**
Run `scripts/register-mime.sh --set-default`.

**Loupe shows an error starting with "WSQ:".**
The add-on works, but the file is damaged or isn't a WSQ image. Typical messages:

| Message | Meaning |
|---------|---------|
| `WSQ: unexpected end of WSQ data` | The file is cut off (incomplete download or copy). |
| `WSQ: corrupt WSQ data: …` | The file is damaged. |
| `WSQ: not a WSQ stream (no start-of-image marker)` | The file has a `.wsq` name but contains something else. |
| `WSQ: a 65535x65535 image exceeds the limit of 100000000 pixels` | The image is larger than the safety limit of 100 megapixels. Real fingerprint images are far smaller. |

The messages are prefixed with a source location such as `src/main.rs:80:16:`. That's how glycin formats loader errors.

**It stopped working after a system upgrade.**
This add-on is built for glycin 2.1. A future Fedora release with glycin 2.2 or newer needs an updated version of this add-on (see [Planned](#planned)). Until then, `scripts/uninstall.sh` removes it cleanly.

## Limitations

- **No thumbnails** in Files (Nautilus) yet. WSQ files show a generic image icon.
- **Viewing only.** The add-on doesn't write WSQ files, so Loupe can't save edits (such as a rotation) back to them.
- **Tested encoders.** The decoder matches NIST's reference implementation on its test fixtures and on 39 real enrollment files from one encoder pipeline. Files from other vendors' encoders are expected to work but haven't been tested specifically.

## Planned

- **Thumbnails in Files (Nautilus).** This needs a `.thumbnailer` file for `image/x-wsq`, because each glycin thumbnailer lists its file types explicitly. It probably works only with the system-wide install, since the thumbnailer runs in its own sandbox.
- **WSQ header details in Loupe's properties panel**, for example the encoder and the NISTCOM comment fields.
- **Packaging** as an RPM or a COPR repository, so that `dnf` installs and tracks the files.
- **Support for glycin 2.2 and newer** (`glycin-utils` 5.x) once Fedora ships it.

---

## For developers

### How it works

Loupe doesn't decode images itself. It asks **glycin**, which picks a loader for the file's MIME type and runs it as a separate process in a sandbox (bubblewrap + seccomp), talking to it over a private D-Bus connection. Two things were missing for WSQ:

1. **A MIME type.** shared-mime-info has no WSQ type, so files were detected as `application/octet-stream`. This project adds `image/x-wsq`.
2. **A loader.** This project adds `glycin-wsq`, a small Rust program built on `glycin-utils` and the pure-Rust decoder [`wsq-codec`](https://crates.io/crates/wsq-codec).

Details that shaped the design (from the glycin 2.1.5 sources):

- **MIME detection by content first.** `guess_mime_type` sniffs the first bytes *without* the file name. It uses the name only if GIO is unsure or the content looks like TIFF, XML, gzip or text. So the magic in the MIME definition matters more than the `*.wsq` glob.
- **Config lookup.** glycin reads `<dir>/glycin-loaders/2+/conf.d/*.conf` for `dir` in `XDG_DATA_HOME` (`~/.local/share`), then each entry of `XDG_DATA_DIRS` (`/usr/local/share`, `/usr/share`). The first definition of a MIME type wins, so a per-user install shadows a system one. `GLYCIN_DATA_DIR` replaces the whole list (useful for tests). The config is cached for the life of the process, which is why Loupe needs a restart.
- **Sandbox.** bwrap ro-binds `/usr`. A loader binary outside `/usr` is ro-bound on its own, which is why a per-user install in `$HOME` works. The binary may only depend on libraries in `/usr` (it needs `libseccomp.so.2`, `libgcc_s` and `libc`).
- **Memory limit.** glycin passes no size limits to loaders. It caps the loader's address space (`RLIMIT_AS`) at 80% of `MemAvailable + SwapFree` (at most 20 GB considered). The loader therefore enforces its own pixel cap.

### Project layout

```
glycin-wsq/
├── Cargo.toml
├── glycin-wsq.spec              # Fedora RPM spec (built in COPR)
├── src/
│   └── main.rs                  # the loader (LoaderImplementation) + unit tests
├── data/
│   ├── image-x-wsq.xml          # shared-mime-info definition of image/x-wsq
│   ├── glycin-wsq.conf.in       # glycin loader registration (template, Exec=@EXEC@)
│   └── glycin-wsq-loupe.desktop # hidden entry so file managers open WSQ with Loupe
├── scripts/
│   ├── install.sh               # build + install loader, config and MIME type
│   ├── uninstall.sh             # wrapper for install.sh --uninstall
│   ├── register-mime.sh         # registers image/x-wsq unless already defined
│   ├── make-vendor-tarball.sh   # vendored crates tarball for offline RPM builds
│   ├── release.sh               # version bump, tag and GitHub release (used by the workflow)
│   ├── check-glycin.py          # integration test through the system glycin
│   ├── jnbis-reference.sh       # reference decodes with JNBIS, for tests
│   └── jnbis/Ref.java
├── examples/
│   └── make_test_files.rs       # generates synthetic valid/invalid WSQ files
└── tests/
    └── decoder.rs               # wsq-codec tests: synthetic + optional real corpus
```

### Building

```sh
sudo dnf install cargo libseccomp-devel clippy
cargo build --release
cargo clippy --release --all-targets
```

### RPM package

`glycin-wsq.spec` builds offline: Source0 is GitHub's tag archive, Source1 is `glycin-wsq-<version>-vendor.tar.xz` with all crates from `Cargo.lock`, attached to the GitHub release. The `License:` field must cover the vendored crates; compare it with the `LICENSE.dependencies` file the build generates whenever dependencies change.

Local test build in a clean Fedora 44 chroot (needs `mock` and membership in the `mock` group):

```sh
scripts/make-vendor-tarball.sh --srpm-sources      # sources from the working tree
rpmbuild -bs glycin-wsq.spec --define "_sourcedir $PWD/target/rpm-sources" --define "_srcrpmdir $PWD/target/rpm-sources"
mock -r fedora-44-x86_64 --resultdir target/mock-result target/rpm-sources/glycin-wsq-*.src.rpm
```

Releasing a new version: on GitHub, open **Actions → Release → Run workflow** and enter the new version (e.g. `0.2.0`, without the `v`). The workflow (`.github/workflows/release.yml`) runs `scripts/release.sh VERSION --push` in a Fedora 44 container, which:

1. Checks that the version is valid and higher than the current one, and that the tag doesn't exist yet.
2. Sets the version in `Cargo.toml`, `Cargo.lock` and the spec, resets `Release:` to 1, and adds a `%changelog` entry listing the commit subjects since the last tag. Write commit subjects with that in mind.
3. Runs the tests, commits "Release X.Y.Z" to `main`, and tags `vX.Y.Z`.
4. Pushes, and publishes the GitHub release with the vendored crates tarball.

[Packit](https://packit.dev) then builds the release in COPR (`.packit.yaml`). Watch it in the release commit's checks or at the COPR project page. Afterwards, `git pull` your local `main` to get the release commit.

To release from your own machine instead, run `scripts/release.sh X.Y.Z` (creates the commit, tag and tarball locally and prints the publish commands) or `scripts/release.sh X.Y.Z --push` (needs `gh`).

Pull requests get a test build in a temporary COPR project. Packit vendors the crates from the checked-out commit (`post-upstream-clone`), so the release tarball isn't needed for that. Test locally with `packit srpm`.

Manual fallback if Packit is unavailable: `spectool -g -C DIR glycin-wsq.spec`, then `rpmbuild -bs` with `_sourcedir`/`_srcrpmdir` set to `DIR`, then `copr-cli build samo64/glycin-wsq DIR/glycin-wsq-*.src.rpm`.

### Dependencies and versions

| Crate | Version | Why |
|-------|---------|-----|
| `glycin-utils` | `=4.1.0`, feature `loader-utils` | The version used by glycin 2.1.0–2.1.5. (There is no `external` feature in 4.x; that came in 5.x.) |
| `wsq-codec` | `=0.2.0` | MIT, pure Rust, no dependencies, no `unsafe`. One thread by default, so no extra syscalls in the sandbox. |

`glycin-utils` 5.x belongs to glycin 2.2 and has a reworked Rust API. The D-Bus interface (`docs/2+/org.gnome.glycin.Loader.xml`) is unchanged between 2.1.5 and 2.2.6, but porting to 5.x is still needed when the system moves to glycin 2.2.

Loader API in `glycin-utils` 4.1.0, for reference:

- `LoaderImplementation::init(stream, mime_type, details) -> Result<(Self, ImageDetails), ProcessError>` and `frame(&mut self, FrameRequest) -> Result<Frame, ProcessError>`.
- Entry point `init_main_loader!(WsqLoader)`, with `use glycin_utils::*` in scope.
- `Frame::new(w, h, MemoryFormat::G8, BinaryData::from_data(&pixels)?)`.

### Loader behavior (`src/main.rs`)

- **`init`:** reads the stream (at most 256 MiB) and parses only the header (`wsq_codec::read_info`). It rejects images above **100 million pixels** (decoding peaks at about 8 bytes per pixel, so about 800 MB) and returns `ImageDetails` with width, height, `info_format_name = "WSQ"` and `dimensions_inch` from the PPI in the NISTCOM comment.
- **`frame`:** decodes with `decode_with` (same pixel cap, one thread) into a single `G8` frame. Like glycin's JXL loader, it decodes in `frame` from the bytes stored in `init`.
- **Errors:** decoder errors become `ProcessError::ExpectedError` (`WSQ: …`). `DecodeError::OutOfMemory` becomes `ProcessError::OutOfMemory`.
- Load only. No editor or creator support.

### MIME type (`data/image-x-wsq.xml`)

`image/x-wsq`, "WSQ fingerprint image", glob `*.wsq`, sub-class of `application/octet-stream`, icon `image-x-generic`.

The magic is `big32` at offset 0, value `0xffa0ffa0`, mask `0xfffffff0`, priority 50. That's the start-of-image marker `FF A0` followed by another WSQ marker. The WSQ specification requires a table, comment or frame-header marker (`FF A2`–`FF A8`) right after SOI, so this holds for every encoder while matching 28 fixed bits instead of 16.

| File | Detected as |
|------|-------------|
| WSQ named `.wsq`, `.WSQ`, `.bin` or without extension | `image/x-wsq` (by content) |
| JPEG data named `.wsq` | `image/jpeg` (by content) |
| Text or random data named `.wsq` | `image/x-wsq` (by name); the loader reports "not a WSQ stream" |
| Only `FF A0` plus other bytes, no extension | `application/octet-stream` |

### Scripts

**`scripts/install.sh [--system | --prefix DIR] [--set-default] [--no-build] [--uninstall]`**

- Builds with `cargo build --release --locked`. Under `sudo` it builds as `$SUDO_USER`; as plain root it needs an existing build and `--no-build`.
- Installs the binary, renders the config with the absolute binary path, installs `data/glycin-wsq-loupe.desktop`, and runs `register-mime.sh` with the same scope.
- The desktop file exists because Loupe's own `org.gnome.Loupe.desktop` doesn't list `image/x-wsq`, so without it no app can open WSQ files. It is hidden (`NoDisplay=true`), runs `loupe`, and is ignored if Loupe isn't installed (`TryExec`). It only becomes the default because no other app handles the type; it never changes anyone's chosen default.
- Warns if another `conf.d/*.conf` on the lookup path also registers `image/x-wsq`.
- `--uninstall` removes the files and the empty `glycin-loaders/2+` and `conf.d` directories it created, but never `libexec/` or `share/`.
- `--prefix DIR` installs under `DIR/libexec` and `DIR/share`. Use it for packaging and tests.

**`scripts/register-mime.sh [--system | --prefix DIR] [--set-default] [--uninstall]`**

- Installs the definition as `packages/glycin-wsq.xml` (the file name marks ownership) and runs `update-mime-database`.
- Does nothing if another package file on the lookup path defines `image/x-wsq` as a type or an alias. It scans `packages/*.xml`, not the generated `types` files, because those include our own definition. If an upstream definition appears later, it suggests `--uninstall`.
- Idempotent: it skips the install if an identical copy is installed, or if our package is already installed elsewhere on the lookup path.
- For per-user installs, it verifies with `gio info` on a temporary file containing `FF A0 FF A8`.
- `--set-default` runs `xdg-mime default org.gnome.Loupe.desktop image/x-wsq` and checks the result. `--uninstall` removes exactly that `mimeapps.list` line.

All scripts follow `HOME`, `XDG_DATA_HOME`, `XDG_DATA_DIRS` and `XDG_CONFIG_HOME`, so they can be tested in isolated directories.

### Testing

| Level | What | Command |
|-------|------|---------|
| Loader unit tests | details mapping (with and without PPI), decoding, error mapping | `cargo test` |
| Decoder tests | roundtrip, truncated and non-WSQ input, pixel limit | `cargo test` |
| Real corpus | your own WSQ files compared with JNBIS | see below |
| Integration | the *installed* loader through the system glycin, as Loupe uses it | `scripts/check-glycin.py` |

**Integration test**, after `scripts/install.sh`:

```sh
cargo run --release --example make_test_files -- /tmp/wsq-test
scripts/check-glycin.py /tmp/wsq-test
```

- `make_test_files` writes **synthetic** images only.
  - `valid/`: several sizes and resolutions, a file without an extension, and 10000×10000 (exactly the pixel limit). Each has a `.raw` reference.
  - `invalid/`: truncated, corrupt, oversized, zero width, empty, SOI only, text, random.
- `check-glycin.py` loads each file with PyGObject `Gly`, the library Loupe uses.
  - Valid files must load as `image/x-wsq` `g8` frames with pixels identical to the reference.
  - Invalid files must fail with a regular loader error. Messages containing `exited early`, `Blocked syscall`, `SIGSYS`, `panicked` or `signal` count as a crash or sandbox violation.

**Real fingerprint files** are biometric data (GDPR art. 9) and are **never committed**. Keep them outside the repository and pass them in:

```sh
# reference decodes with JNBIS (needs Java and jnbis-2.1.2.jar in ~/.m2, or JNBIS_JAR)
scripts/jnbis-reference.sh /tmp/wsq-ref /path/to/samples/*.wsq

# decoder only
WSQ_SAMPLES_DIR=/path/to/samples WSQ_REFERENCE_DIR=/tmp/wsq-ref \
    cargo test --release --test decoder sample_corpus -- --nocapture

# through the installed loader
scripts/check-glycin.py /tmp/wsq-test --real /path/to/samples --refs /tmp/wsq-ref
```

**Results** (Fedora 44, glycin 2.1.5, per-user install):

- 17/17 synthetic cases pass. Invalid files fail with clear errors, with no crashes and no seccomp violations.
- 39/39 real enrollment files (216×336 to 2500×2500, 500 ppi: flat fingers, slaps and rolls) load and are **pixel-identical to JNBIS**.
- Load times: 2–9 ms for single fingers, about 130 ms for 2500×2500, 1.3 s for 10000×10000.
- 1673 randomly truncated or corrupted variants of real files: no decoder panics.
- Checked by hand in Loupe: a valid file, a file without an extension, a corrupt file (error page) and the properties panel.

**Debugging tips:**

- Run with `RUST_LOG=glycin=debug` to see the exact bwrap command and which loader binary glycin starts.
- Point glycin at a test config with `GLYCIN_DATA_DIR=/some/dir`, which needs `glycin-loaders/2+/conf.d/*.conf` inside it.
- `python3 -c 'import gi; gi.require_version("Gly","2"); from gi.repository import Gly, Gio; print(Gly.Loader.new(Gio.File.new_for_path("f.wsq")).load().get_mime_type())'`

## License

MIT, see [`LICENSE`](LICENSE). Dependencies: `glycin-utils` is MPL-2.0 OR LGPL-2.1-or-later, `wsq-codec` is MIT.
