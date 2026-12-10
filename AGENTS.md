# Overview

linux-mlibc is an xbstrap-based Linux distribution that uses mlibc as its C library.
This repository contains no OS code of its own; it consists of build recipes, patches and support files:

- `bootstrap.yml`: the toplevel xbstrap file. It declares the core sources (Linux kernel, mlibc),
  the `kernel`, `kernel-headers`, `mlibc` and `mlibc-headers` packages, options, container and repository settings.
  It imports everything in `bootstrap.d/`.
- `bootstrap.d/*.xbsl`: recipes for sources, tools and packages, grouped by Gentoo-style category
  (e.g. `sys-apps`, `dev-libs`, `kde-frameworks`). `meta-pkgs.xbsl` holds metapackages such as `base`,
  `tasks.xbsl` holds xbstrap tasks (image creation, QEMU, chroot).
  The files are written in xbsl, a Starlark dialect that xbstrap evaluates into its recipe format
  (see `REFERENCE.md` in the xbsl repository). Shared helpers (`ARCH`, `ARCH_TRIPLE`, `sh()`,
  `cmake_cross()`, `make_build()`, ...) are in `xbsl.d/`.
- `patches/<source>/`: patches that xbstrap applies (as git commits) on top of upstream sources.
- `meta-sources/base-files/`: contents of the `base-files` package (`/etc` files, shell profile, etc.).
- `extrafiles/`: other files that recipes copy into packages (PAM config, `shadow`, `sddm.conf`, ...).
- `scripts/`: cross files, toolchain files, the kernel `.config` (`scripts/kernel.config`),
  image scripts (`update-image.py`, `mount-image.sh`, ...) and `vm-util.py`.
- `xbbs/x86_64/`: configuration for the xbbs build server (`pipeline.yml`, `bootstrap-site.yml`).

## Related repositories

* mlibc is checked out by xbstrap at `mlibc/` (git-ignored), with the patches from `patches/mlibc/` applied as commits.
  The commit that is built is pinned in `bootstrap.yml`.
* Other sources are checked out by xbstrap at `ports/<source>/` (git-ignored).
* The xbstrap build directory is usually `../build/`.

`ports/` and `../build/` are very large.
Do not search through them unless changes to a specific port are evidently needed.

## Recipes

- When changing how a tool or package is built (flags, dependencies, patches),
  bump its `revision` so that xbbs and existing build directories rebuild it.
- Prefer upstream release tarballs (with a `blake2b` checksum) or git tags over branches.
  Every source needs a `version`.
- New `.xbsl` files in `bootstrap.d/` must be added to the `imports:` list in `bootstrap.yml`.
- xbstrap's `@...@` substitutions are written as terms (`THIS_SOURCE_DIR`, `ARCH_TRIPLE`, `option_subst()`, ...),
  never as `@` inside strings. Follow the style of the existing recipes:
  one `source()`/`tool()`/`package()` call per entry, references as name strings, steps as `step([...])`.
- Check a recipe without xbstrap (pass every option declared in `bootstrap.yml`):

  ```
  xbsl --check -p xbsl.d --opt arch x86_64 --opt arch-triple x86_64-linux-mlibc \
      --opt mount-using guestfs --opt image-size 4G --opt rust-arch x86_64 bootstrap.d/<file>.xbsl
  ```
- To change a patch, commit inside `ports/<source>/` (or `mlibc/`) on top of the already-applied patches
  and regenerate `patches/<source>/` with `git format-patch` against the upstream tag/commit of the recipe.
  Keep the existing numbering and naming scheme.
- Never run xbstrap with `--reset` or `--hard-reset` without asking:
  it discards local commits and changes in `ports/` and `mlibc/`.

## Building

Packages are built with xbstrap in the build directory (e.g., `../build`):

```
xbstrap install --rebu <package>       # rebuild a package
xbstrap install-tool --rebu <tool>     # rebuild a host/cross tool
xbstrap install base                   # build the base metapackage
```

Do not invoke make, ninja or meson in build directories directly,
and do not compile with host compilers (not even for syntax only checks):
neither matches the containerized build environment, so a passing check proves nothing about the real build.
To verify a commit, check it out and run the appropriate `xbstrap install --rebu`.

## Testing

To boot-test a change, refresh the disk image and boot it in QEMU (from the build directory):

```
xbstrap run make-image
../src/scripts/vm-util.py qemu --timeout <seconds>
```

Freshly built packages only reach the image through `make-image`,
so run it before testing if a package was rebuilt.
Depending on the `mount-using` option in `bootstrap-site.yml`, `make-image` may require `sudo`;
if it does, ask the user to run it.
If no image exists yet, create one with `xbstrap run initialize-empty-image` first.
Always set a timeout in case the boot gets stuck.

`xbstrap run chroot` (and `xbstrap run unmount` afterwards) chroots into the sysroot; it requires `sudo`.

## Commit messages

```
<module>: <A sentence describing what was changed>
```

Modules describe where the change is made. For recipe changes, use the name of the
source, tool or package, e.g. `sddm`, `host-kcmutils`, `mlibc`, `base-files`.
Use `bootstrap` for changes to the general xbstrap setup, `scripts` for `scripts/`, and `meta` for CI/xbbs.
If a commit spans multiple modules, list them separated by commas, e.g. `kwin, kscreenlocker: Update to version 6.6.4`.
Common phrasings are `<pkg>: Add port`, `<pkg>: Update to version X.Y`, `<pkg>: Add missing patch` and `mlibc: Bump commit`.

Commit messages must be a single subject line -- no blank line, no body paragraphs, no bullet lists.
Keep the commit line short and let the diff speak for itself.
The only thing allowed below the subject is the `Assisted-by:` trailer (separated by one blank line):

```
libxkbcommon: Enable xkbregistry

Assisted-by: Claude Code (Opus 5.5)
```

Use the model that authored the commit (e.g. `Claude Code (Opus 5.5)`).
Only deviate from the one-line rule if the user explicitly asks for a longer message.

## Commit structure

- Each commit addresses one specific concern.
  Adding several ports should be one commit per port.
- Commits must be self-contained: each commit must build on its own
  (e.g. a port must be added before or together with the ports that depend on it).
- Keep the history linear: no merge commits and no `fixup!` commits (CI rejects them).
