# The head unit's source: this repository, at one commit.
#
# agl/scripts/agl-build.sh sets both variables in the build's site.conf:
#   F250_REPO    the repository on the build host (in the VM, the Mac's
#                checkout, mounted read-only at the same path)
#   F250_SRCREV  the commit to build (git rev-parse HEAD when the build starts)
#   F250_BUILD   that commit's number on its branch (git rev-list --count)
# So an image is always built from a commit, never from uncommitted files, and
# the image says which one (/etc/f250-release, from f250-system).

F250_REPO ??= ""
F250_SRCREV ??= ""
F250_BUILD ??= "0"

LICENSE = "CLOSED"
# The commit's number before "+git" (ADR-0056), so rpm sees a later commit's
# packages as newer: 0.1.<n>+git0+<hash>. The hash alone doesn't order, and
# updating needed --oldpackage. The build number counts commits on HEAD's
# history, so it only grows along one branch.
PV = "0.1.${F250_BUILD}+git"

SRC_URI = "git://${F250_REPO};protocol=file;nobranch=1;destsuffix=f250"
SRCREV = "${F250_SRCREV}"
S = "${UNPACKDIR}/f250"

# The top-level Makefile is the developer's, not a build of any recipe here:
# without this, base_do_configure runs `make clean` in it (no such target).
CLEANBROKEN = "1"

python () {
    if not d.getVar("F250_REPO") or not d.getVar("F250_SRCREV"):
        raise bb.parse.SkipRecipe("F250_REPO and F250_SRCREV are not set: build with agl/scripts/agl-build.sh")
}
