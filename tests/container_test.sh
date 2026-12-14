#!/bin/bash
# Run inside a container as root: container_test.sh <zsh version>
# Verifies the installer as a regular user on an image that has curl but no compiler.
set -euo pipefail

version="$1"
installer="$(dirname "$0")/../zsh_local_installer.sh"

if command -v apt-get > /dev/null; then
    apt-get update -qq && apt-get install -y -qq curl ca-certificates > /dev/null
fi
if command -v gcc > /dev/null; then echo "compiler must be absent"; exit 1; fi

# The installer refuses root, and says why.
if out=$(bash "$installer" 2>&1); then echo "root install must fail"; exit 1; fi
grep -q 'do not run as root' <<< "$out"

useradd -m tester
su tester -c "bash -euo pipefail -s -- '$installer' '$version'" << 'EOF_USER'
installer="$1"
version="$2"

# Default paths: the right version runs, and modules load.
# XDG_CACHE_HOME is set to check that no cache is left there.
export XDG_CACHE_HOME=~/xdg-cache
bash "$installer" --version "$version"
test "$(~/.local/bin/zsh -fc 'echo $ZSH_VERSION')" = "$version"
~/.local/bin/zsh -fc 'zmodload zsh/zle zsh/pcre'

# An existing prefix is refused and left intact.
if out=$(bash "$installer" --version "$version" 2>&1); then exit 1; fi
grep -q 'already exists' <<< "$out"
~/.local/bin/zsh -fc true

# A version that does not exist fails and leaves neither prefix nor work directory.
if bash "$installer" --version 0.0.1; then exit 1; fi
test ! -e ~/.local/share/zsh/0.0.1
test -z "$(ls -A ~/.local/share/zsh | grep -v "^$version$")"

# A real file at <bin-dir>/zsh is refused before anything is installed.
mkdir ~/realfile
touch ~/realfile/zsh
if bash "$installer" --bin-dir ~/realfile --prefix ~/refused; then exit 1; fi
test ! -e ~/refused

# A prefix that collides with the link is refused.
if bash "$installer" --bin-dir ~/collide --prefix ~/collide/zsh; then exit 1; fi

# Custom paths, given relative to the current directory.
cd ~
bash "$installer" --version "$version" --prefix custom/prefix --bin-dir custom/bin
test "$(readlink custom/bin/zsh)" = "$HOME/custom/prefix/bin/zsh"
test "$(custom/bin/zsh -fc 'echo $ZSH_VERSION')" = "$version"

# No cache or registry was left behind.
test ! -e ~/xdg-cache
test ! -e ~/.cache
test ! -e ~/.mamba
test ! -e ~/.conda

# The heredoc is read from stdin, so a command that consumed it would end the
# script early with success; the outer script checks for this marker.
touch ~/.user-tests-done
EOF_USER
test -e /home/tester/.user-tests-done
echo "OK"
