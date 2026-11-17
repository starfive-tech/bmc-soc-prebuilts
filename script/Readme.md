# Release Packaging

This directory holds the scripts that turn a release tag into the packages
published on the
[GitHub Releases page](https://github.com/starfive-tech/bmc-soc-prebuilts/releases).

[`make-release-package.sh`](make-release-package.sh) carries out steps 1 to 5
below; step 6 is done by hand. This document is the contract the script
follows, so that release tags, the [`Version`](../Version) file and the
published packages stay consistent.

## Interface

```sh
script/make-release-package.sh <tag>    # for example: jhb100-v1.14.0
```

The script packages the SoC named by the tag, so each SoC is released on its
own. It can be run from any directory and works on the repository that
contains it. It only reads the tag and never creates or moves tags. For each
released directory that contains files, it writes a package and its `.sha256`
file to `out/` at the top of the repository, replacing files of the same name,
and prints their paths. Other files in `out/` are left alone.

Exit status: 0 on success, 2 for a usage error, 1 when a check fails. On
failure, `out/` is left unchanged.

Requirements: Linux with Bash 4.0 or later, git, GNU tar 1.29 or later, gzip,
GNU coreutils, GNU findutils and awk.

## Steps

1. **Validate the tag name.** It must match
   `^([A-Za-z0-9]+)-v[0-9]+\.[0-9]+\.[0-9]+(-[Rr][Cc][0-9]+)?$`. The part
   before `-v` is the SoC. Its lower-case form names the SoC directory, which
   must be a top-level directory of the tagged tree, such as `jhb100`. The
   optional `-rc<N>` suffix marks a release candidate. The SoC and `rc` may be
   written in either case, for example `JHB100-v1.14.0-RC1`; the `v` is always
   lower case.
2. **Check the tag and its record.** The tag must exist and be an annotated
   tag (`git tag -a`) that points to a commit, and the `Version` file of the
   tagged tree must contain a title line whose first field is the tag, ignoring
   case:

   ```sh
   git rev-parse -q --verify "refs/tags/$TAG" >/dev/null
   test "$(git cat-file -t "refs/tags/$TAG")" = tag
   git show "$TAG:Version" |
       awk -v tag="$TAG" -F' [|] ' 'tolower($1) == tolower(tag) { found = 1 } END { exit !found }'
   ```

3. **Export from the tag, not from the working tree,** so that uncommitted
   files never reach a release:

   ```sh
   git archive "$TAG" "$SOC" License Readme.md Version
   ```

   `.gitkeep` placeholders are left out by their `export-ignore` attribute.
   These directories of the SoC are released, each in a package of its own:

   | Directory                   | Package                                 |
   | --------------------------- | --------------------------------------- |
   | `fw_bin/dualflash/`         | `<tag>-fw_bin-dualflash.tar.gz`         |
   | `fw_bin/dualflash-minimal/` | `<tag>-fw_bin-dualflash-minimal.tar.gz` |
   | `fw_bin/common/`            | `<tag>-fw_bin-common.tar.gz`            |
   | `app_bin/`                  | `<tag>-app_bin.tar.gz`                  |

   The list is the same for every SoC and is kept in the script. A directory
   that is missing or holds no files is skipped. A directory that holds
   sub-directories with files, or anything other than regular files and
   directories, is refused. Files outside these directories, such as those in
   `linux-firmware/` and `secure_bin/`, are not packaged, and the script
   reports them. At least one package must be built.
4. **Generate checksums.** Each package gets a `SHA256SUMS` file in
   `sha256sum` format. It covers every other file in the package, sorted by
   name in byte order.
5. **Build the packages** in `out/`, which git ignores. Each directory gives:
   - `<tag>-<directory>.tar.gz`, where `<tag>` is written as given and
     `<directory>` is the path of the directory with `/` replaced by `-`, for
     example `jhb100-v1.14.0-fw_bin-dualflash.tar.gz`;
   - `<tag>-<directory>.tar.gz.sha256`, the `sha256sum` line for the archive
     with the file name only (no directory), so that `sha256sum -c` works next
     to the downloaded file.

   The archive holds a single top-level directory named like the package
   without `.tar.gz`, for example `jhb100-v1.14.0-fw_bin-dualflash/`. The
   files of the released directory, `License`, `Readme.md`, `Version` and
   `SHA256SUMS` are all directly in it, without sub-directories. Their names
   must differ in more than case, because such files would overwrite each
   other when extracted on a case-insensitive file system. For example, a
   `LICENSE` file in a released directory is refused.

   The archive is reproducible: its entries are sorted by name and carry the
   commit time of the tag, owner 0/0, and mode 0644, or 0755 for the
   directory and executable files, and gzip stores no file name or time.
   Packaging the same tag again with the same versions of tar and gzip gives
   the same bytes.

   Before writing to `out/`, the script checks each package as a user would:
   both `sha256sum -c` checks pass, the archive holds only its top-level
   directory and regular files in it, and `SHA256SUMS` lists exactly the other
   files.
6. **Publish.** Upload every package and its `.sha256` file to the GitHub
   Release of the tag, through the web UI or `gh release create` /
   `gh release upload`. Take the paths printed by the script: a pattern such
   as `out/jhb100-v1.14.0-*` also matches the packages of
   `jhb100-v1.14.0-rc1`. Publish a tag with the `-rc<N>` suffix, in either
   case, as a pre-release: tick "Set as a pre-release" in the web UI, or pass
   `--prerelease` to `gh release create`. The tag's record in `Version` can
   serve as the release notes.

## Package Layout

```text
jhb100-v1.14.0-fw_bin-dualflash/
├── License
├── Readme.md
├── SHA256SUMS
├── Version
├── jhb100-fw0-ddr4-1gb-ecc-console.bin
├── ...
└── jhb100-provision-ddr5-2gb-noecc-noconsole.bin
```

This is what `jhb100-v1.14.0-fw_bin-dualflash.tar.gz` extracts to. A package
holds the files of one released directory, but not its path in the
repository. `script/`, the other SoCs, the `.gitkeep` placeholders and the
files outside the released directories are not included.
