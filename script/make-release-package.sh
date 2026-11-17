#!/usr/bin/env bash
#
# Build the release packages of a tag in out/, as described in
# script/Readme.md.
#
# Usage: script/make-release-package.sh <tag>

set -euo pipefail
export LC_ALL=C
unset GZIP TAR_OPTIONS
umask 022

prog=${0##*/}

# The released directories, relative to the SoC directory. Each one that
# contains files is packaged on its own.
dirs=(fw_bin/dualflash fw_bin/dualflash-minimal fw_bin/common app_bin)

# The files of the repository root that every package contains, besides
# SHA256SUMS.
extras=(License Readme.md Version)

usage() {
    echo "usage: $prog <tag>    # for example: jhb100-v1.14.0"
}

die() {
    echo "$prog: error: $*" >&2
    exit 1
}

info() {
    echo "$prog: $*" >&2
}

# files <n>: "1 file" or "<n> files".
files() {
    if [ "$1" -eq 1 ]; then echo "1 file"; else echo "$1 files"; fi
}

case ${1-} in
-h | --help)
    usage
    exit 0
    ;;
esac
if [ $# -ne 1 ]; then
    usage >&2
    exit 2
fi
tag=$1

# 1. Validate the tag name. The part before -v is the SoC, whose directory is
# its lower-case form. The SoC and rc may be written in either case.
re='^([A-Za-z0-9]+)-v[0-9]+\.[0-9]+\.[0-9]+(-[Rr][Cc][0-9]+)?$'
[[ $tag =~ $re ]] ||
    die "invalid tag name '$tag', expected <soc>-v<X.Y.Z>[-rc<N>]"
soc=${BASH_REMATCH[1],,}

top=$(git -C "$(dirname "$0")" rev-parse --show-toplevel) ||
    die "cannot find the repository of $0"
cd "$top"

# 2. Check the tag and its record. From here on, everything is read from the
# tagged commit, never from the working tree.
git rev-parse -q --verify "refs/tags/$tag" >/dev/null ||
    die "tag '$tag' does not exist"
[ "$(git cat-file -t "refs/tags/$tag")" = tag ] ||
    die "tag '$tag' is lightweight, release tags must be annotated (git tag -a)"
commit=$(git rev-parse -q --verify "refs/tags/$tag^{commit}") ||
    die "tag '$tag' does not point to a commit"
[ "$(git cat-file -t "$commit:$soc" 2>/dev/null)" = tree ] ||
    die "'$soc/' is not a top-level directory in $tag"
for f in "${extras[@]}"; do
    git cat-file -e "$commit:$f" 2>/dev/null || die "'$f' is missing in $tag"
done
git show "$commit:Version" |
    awk -v tag="$tag" -F' [|] ' 'tolower($1) == tolower(tag) { found = 1 } END { exit !found }' ||
    die "Version in $tag has no title line for $tag"

out=$top/out
tmp=$(mktemp -d)
part=
trap 'rm -rf "$tmp" ${part:+"$part"}' EXIT
mkdir "$tmp/tree" "$tmp/stage" "$tmp/dist" "$tmp/check"
tree=$tmp/tree

info "packaging $soc/ of $tag (commit $(git rev-parse --short "$commit"))"

# 3. Export from the tag. .gitkeep placeholders are left out by their
# export-ignore attribute. Each released directory is then checked and moved
# out of the tree, next to copies of the extra files.
git archive --format=tar "$commit" -- "$soc" "${extras[@]}" | tar -xf - -C "$tree"
for f in "${extras[@]}"; do
    [ -f "$tree/$f" ] && [ ! -L "$tree/$f" ] || die "'$f' in $tag is not a regular file"
done

mtime=$(git log -1 --format=%ct "$commit")
names=()
for d in "${dirs[@]}"; do
    src=$tree/$soc/$d
    name=$tag-${d//\//-}
    stage=$tmp/stage/$name
    check=$tmp/check/$name

    # Ask git, which does not follow symlinks, whether the directory exists.
    case $(git cat-file -t "$commit:$soc/$d" 2>/dev/null || :) in
    tree) ;;
    '')
        info "$d/: not in $tag, skipped"
        continue
        ;;
    *) die "'$soc/$d' in $tag is not a directory" ;;
    esac
    if [ ! -d "$src" ]; then
        info "$d/: no files, skipped"
        continue
    fi
    odd=$(find "$src" -mindepth 1 ! -type f ! -type d -printf '%P\n' -quit)
    [ -z "$odd" ] || die "'$soc/$d/$odd' in $tag is not a regular file or directory"
    sub=$(find "$src" -mindepth 2 -type f -printf '%P\n' -quit)
    [ -z "$sub" ] ||
        die "'$soc/$d/${sub%%/*}/' in $tag contains files, but a package cannot contain directories"
    n=$(find "$src" -maxdepth 1 -type f -printf . | wc -c)
    if [ "$n" -eq 0 ]; then
        info "$d/: no files, skipped"
        continue
    fi
    # The files end up side by side, so their names must differ in more than
    # case: they would overwrite each other on case-insensitive file systems.
    clash=$({
        printf '%s\n' "${extras[@]}" SHA256SUMS
        find "$src" -maxdepth 1 -type f -printf '%f\n'
    } | tr '[:upper:]' '[:lower:]' | sort | uniq -d | paste -sd ' ')
    [ -z "$clash" ] ||
        die "file names in the package of $soc/$d/ clash when case is ignored: $clash"
    mv "$src" "$stage"
    find "$stage" -mindepth 1 -type d -empty -delete
    for f in "${extras[@]}"; do
        cp "$tree/$f" "$stage/"
    done

    # 4. Generate checksums. SHA256SUMS is written outside the package first,
    # so that it does not list itself.
    (cd "$stage" && find . -type f -printf '%P\0' | sort -z | xargs -0r sha256sum --) \
        >"$tmp/SHA256SUMS"
    mv "$tmp/SHA256SUMS" "$stage/"

    # 5. Build the package. The archive holds the single directory <name>/ and
    # the files in it. It is reproducible: its entries are in byte order and
    # carry the commit time of the tag, owner 0/0, and mode 0644, or 0755 for
    # the directory and executable files, and gzip stores no file name or time.
    (cd "$tmp/stage" && printf '%s\0' "$name" &&
        find "$name" -mindepth 1 -type f -printf '%p\0' | sort -z) |
        tar -cf - -C "$tmp/stage" --format=gnu --mtime="@$mtime" --owner=0 --group=0 \
            --numeric-owner --mode=u=rwX,go=rX --null --verbatim-files-from \
            --no-recursion -T - |
        gzip -9n >"$tmp/dist/$name.tar.gz"
    (cd "$tmp/dist" && sha256sum "$name.tar.gz" >"$name.tar.gz.sha256")

    # Check the package as a user would, before anything is written to out/.
    (cd "$tmp/dist" && sha256sum --quiet --strict -c "$name.tar.gz.sha256" >&2) ||
        die "self-check failed: $name.tar.gz.sha256 does not match the archive"
    mkdir "$check"
    tar -xzf "$tmp/dist/$name.tar.gz" -C "$check" ||
        die "self-check failed: $name.tar.gz cannot be extracted"
    [ "$(tar -tzf "$tmp/dist/$name.tar.gz" | sort)" = \
        "$(cd "$check" && { echo "$name/"; find "$name" -mindepth 1 -type f -printf '%p\n'; } | sort)" ] &&
        [ "$(find "$check" -mindepth 1 ! -type f -printf '%y %P\n')" = "d $name" ] ||
        die "self-check failed: $name.tar.gz must hold only the directory $name/ and files in it, each once"
    (cd "$check/$name" && sha256sum --quiet --strict -c SHA256SUMS >&2) ||
        die "self-check failed: SHA256SUMS in $name.tar.gz does not match the files"
    [ "$(cd "$check/$name" && find . -type f ! -path ./SHA256SUMS -printf '%P\n' | sort)" = \
        "$(sed 's/^[0-9a-f]\{64\}  //' "$check/$name/SHA256SUMS")" ] ||
        die "self-check failed: SHA256SUMS in $name.tar.gz does not list exactly the other files"

    names+=("$name")
    info "$d/: $(files "$n") -> $name.tar.gz"
done

# Whatever is left in the tree lies outside the released directories and is
# not packaged.
if [ -d "$tree/$soc" ]; then
    find "$tree/$soc" ! -type d -printf '%h/\n' | sort | uniq -c |
        while read -r count dir; do
            info "not packaged: $(files "$count") in $soc/${dir#"$tree/$soc/"}"
        done
fi
[ ${#names[@]} -gt 0 ] || die "no files to package in $soc/ of $tag"

# Move the files into out/. They are copied to a temporary directory in out/
# first, so that each one replaces any old file in a single rename.
mkdir -p "$out"
part=$(mktemp -d "$out/.$tag.XXXXXX")
cp "$tmp/dist/"* "$part/"
mv -f "$part/"* "$out/"
rmdir "$part"
part=

for name in "${names[@]}"; do
    echo "$out/$name.tar.gz"
    echo "$out/$name.tar.gz.sha256"
done
