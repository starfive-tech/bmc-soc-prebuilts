# bmc-soc-prebuilts

Prebuilt binaries for StarFive BMC SoCs. Each SoC is released independently.

> **Download release packages from the
> [Releases page](https://github.com/starfive-tech/bmc-soc-prebuilts/releases).**
> Do not use the "Source code" archives that GitHub attaches to every release:
> they contain the binaries of all SoCs and no checksums.

## Supported SoCs

| SoC    | Directory | Release tags          |
| ------ | --------- | --------------------- |
| JHB100 | `jhb100/` | `jhb100-vX.Y.Z[-rcN]` |
| JHB300 | `jhb300/` | `jhb300-vX.Y.Z[-rcN]` |

`jhb300/` is reserved. Its layout will be defined when JHB300 binaries become
available, following the `jhb100/` layout where applicable.

## Repository Layout

```text
bmc-soc-prebuilts/
├── jhb100/
│   ├── fw_bin/
│   │   ├── dualflash/
│   │   ├── dualflash-minimal/
│   │   └── common/
│   ├── linux-firmware/
│   ├── app_bin/
│   └── secure_bin/
├── jhb300/
├── script/
├── Readme.md
├── License
└── Version
```

| Path                               | Contents                                                             |
| ---------------------------------- | -------------------------------------------------------------------- |
| `jhb100/fw_bin/dualflash/`         | Images for boards with two SPI flash chips: fw0, fw1 and provision.  |
| `jhb100/fw_bin/dualflash-minimal/` | Reserved.                                                            |
| `jhb100/fw_bin/common/`            | Reserved.                                                            |
| `jhb100/linux-firmware/`           | Reserved.                                                            |
| `jhb100/app_bin/`                  | Reserved.                                                            |
| `jhb100/secure_bin/`               | Reserved.                                                            |
| `jhb300/`                          | Reserved for JHB300.                                                 |
| `script/`                          | Release packaging scripts, see [script/Readme.md](script/Readme.md). |
| `Version`                          | Release history of all SoCs.                                         |
| `License`                          | License terms.                                                       |

Empty directories hold a `.gitkeep` placeholder, which can be removed once the
directory contains files.

### Adding a SoC

1. Create a top-level directory named after the SoC in lower case, following
   the `jhb100/` layout where applicable.
2. Add a section for the SoC to [`Version`](Version).
3. `.gitattributes` treats every file under `jhb*/` as binary, except `*.md`,
   `LICENSE*` and `NOTICE*`. If the directory name does not start with `jhb`,
   add the same rules for it.

## Firmware Image Naming

The images in `jhb100/fw_bin/dualflash/` are named:

```text
<soc>-<image>-<memory>-<ecc>-<console>.bin
```

| Field       | Values                    | Meaning                                       |
| ----------- | ------------------------- | --------------------------------------------- |
| `<soc>`     | `jhb100`                  | SoC name.                                     |
| `<image>`   | `fw0`, `fw1`, `provision` | Image type, see below.                        |
| `<memory>`  | `ddr4-1gb`, `ddr5-2gb`    | Memory on the board: DDR4 1 GB or DDR5 2 GB.  |
| `<ecc>`     | `ecc`, `noecc`            | DDR ECC enabled or disabled.                  |
| `<console>` | `console`, `noconsole`    | With or without the debug console, see below. |

Image types:

- `fw0`: L0 firmware, the first boot stage. It performs the OTP-based secure
  boot verification, initializes and trains the DDR, and detects the SPI flash
  chips.
- `fw1`: L1 firmware. It handles OTP and key revocation, secure debug and
  firmware update.
- `provision`: provisioning firmware for production. Its interactive command
  line programs and locks the OTP, erases and writes the flash, and shows MMC
  information.

The `console` builds include a debug console, which adds memory read and write
commands to `fw1`. The `noconsole` builds leave them out.

Not every combination is provided:

| Memory     | ECC            | Console                |
| ---------- | -------------- | ---------------------- |
| `ddr4-1gb` | `ecc`, `noecc` | `console`              |
| `ddr5-2gb` | `ecc`, `noecc` | `console`, `noconsole` |


For JHB100 supported development boards, including EVB1, EVB2, and EVB3, the
recommended firmware versions are listed below.

| Board Type | FW Bin Prefix                                      |
| ---------- | -------------------------------------------------- |
| `EVB1` | `-ddr4-1gb-ecc-console`, `-ddr4-1gb-noecc-console`     |
| `EVB2` | `-ddr5-2gb-ecc-console`, `-ddr5-2gb-noecc-console`     |
| `EVB3` | `-ddr5-2gb-ecc-noconsole`, `-ddr5-2gb-noecc-noconsole` |

Example: `jhb100-fw0-ddr5-2gb-noecc-console.bin` is the L0 firmware for EVB2 board
with DDR5 2 GB, with DDR ECC disabled and the debug console enabled.

## Download and Verify

1. Open the
   [Releases page](https://github.com/starfive-tech/bmc-soc-prebuilts/releases)
   and pick the release of your SoC, for example `jhb100-v1.14.0`.
2. Download the package you need and its checksum file, for example:
   - `jhb100-v1.14.0-fw_bin-dualflash.tar.gz`
   - `jhb100-v1.14.0-fw_bin-dualflash.tar.gz.sha256`
3. Verify the download, extract it, and verify its contents:

   ```sh
   sha256sum -c jhb100-v1.14.0-fw_bin-dualflash.tar.gz.sha256
   tar -xzf jhb100-v1.14.0-fw_bin-dualflash.tar.gz
   cd jhb100-v1.14.0-fw_bin-dualflash
   sha256sum -c SHA256SUMS
   ```

A release has a package for each of these directories of the SoC that
contains files:

| Directory                   | Package                                 |
| --------------------------- | --------------------------------------- |
| `fw_bin/dualflash/`         | `<tag>-fw_bin-dualflash.tar.gz`         |
| `fw_bin/dualflash-minimal/` | `<tag>-fw_bin-dualflash-minimal.tar.gz` |
| `fw_bin/common/`            | `<tag>-fw_bin-common.tar.gz`            |
| `app_bin/`                  | `<tag>-app_bin.tar.gz`                  |

The other directories, such as `linux-firmware/` and `secure_bin/`, are not
released as packages. A package extracts to a single directory named like the
package, for example `jhb100-v1.14.0-fw_bin-dualflash/`. It holds the files of
the released directory, without sub-directories, together with `Readme.md`,
`License`, `Version` and `SHA256SUMS`.

## Versioning

The version of a release is the version of the StarFive BMC software release
that its binaries belong to. A release is identified by the git tag
`<soc>-v<X.Y.Z>[-rc<N>]`:

- `<X.Y.Z>` is the BMC software version, for example `jhb100-v1.14.0` for BMC
  software v1.14.0.
- Release candidates add `-rc<N>`, for example `jhb100-v1.14.0-rc1`. They are
  marked as pre-releases on the Releases page.
- The SoC name and `rc` may also be written in upper case, for example
  `JHB100-v1.14.0-RC1`. Such a tag uses the record of `jhb100-v1.14.0-rc1` in
  [`Version`](Version), because tags and records are compared ignoring case.
  The `v` is always lower case.

[`Version`](Version) is the authoritative release history. Every release tag
has a record there with its changes, their CR numbers if any, and the source
commit of each set of binaries. Please quote the tag and any CR numbers when
reporting an issue.

## Release Process

For maintainers:

1. Add or update binaries under `<soc>/`. Keep every file below 50 MB: GitHub
   warns about files above 50 MB and rejects files above 100 MB.
2. Add a record at the top of the SoC's section in [`Version`](Version). For
   the first release of a SoC, it replaces `(no release yet)`.
3. Commit, create an annotated tag named like the record (case may differ, see
   [Versioning](#versioning)), and push the branch and the tag:

   ```sh
   git tag -a jhb100-v1.14.0 -m "jhb100-v1.14.0"
   git push origin main jhb100-v1.14.0
   ```

4. Build the release packages, which are written to `out/`:

   ```sh
   script/make-release-package.sh jhb100-v1.14.0
   ```

   Then publish them, each with its `.sha256` file, on the GitHub Release of
   the tag, as described in [script/Readme.md](script/Readme.md). Publish
   release candidates as pre-releases.

Before tagging, check that:

- all placeholders in this file are filled in;
- every file is below 50 MB;
- the title line of the new `Version` record matches the tag, apart from case.

## License

The files in this repository are licensed under the StarFive Binary
Redistribution License in [`License`](License). If a sub-directory contains a
`LICENSE*` or `NOTICE*` file, the terms in that file take precedence for the
files it covers.

Copyright (c) 2026 StarFive Technology Co., Ltd. All rights reserved.

## Support

Report issues on the
[Issues page](https://github.com/starfive-tech/bmc-soc-prebuilts/issues) of
this repository. Please quote the release tag and any CR numbers from its
record in [`Version`](Version).
