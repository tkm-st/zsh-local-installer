# zsh-local-installer

Install a chosen version of zsh into your own environment, without root, apt, or a compiler.

The script downloads a temporary [micromamba](https://github.com/mamba-org/micromamba-releases) binary and installs the zsh package from [conda-forge](https://anaconda.org/conda-forge/zsh) into a directory you choose. The micromamba binary and its caches are deleted afterwards. The script leaves no files outside `--prefix` and `--bin-dir` (it may create their parent directories); it does not touch `.zshrc` or your login shell.

## Requirements

*   Linux on x86_64 or aarch64, with glibc 2.17 or later (musl, such as Alpine, is not supported)
*   `curl` or `wget`
*   HTTPS access to `github.com`, `release-assets.githubusercontent.com`, and `conda.anaconda.org`
*   About 80 MB of free disk space while installing, about 45 MB afterwards
*   A regular user. The script refuses to run as root.

## Usage

```bash
$ ./zsh_local_installer.sh                      # zsh 5.9.2
$ ./zsh_local_installer.sh --version 5.8        # a specific version
$ ./zsh_local_installer.sh --prefix ~/opt/zsh --bin-dir ~/bin
```

| Option | Default |
| --- | --- |
| `-v`, `--version` | `5.9.2` |
| `-p`, `--prefix` | `~/.local/share/zsh/<version>` |
| `-b`, `--bin-dir` | `~/.local/bin` |

zsh is installed under the prefix, and `<bin-dir>/zsh` is a symlink to it. Add the bin directory to `PATH`, then run `zsh -l`.

Installing another version with the default prefix keeps the earlier one. The symlink then points to the one installed last.

To uninstall, delete the prefix. Delete the symlink too if it points there; to point it at another installed version, run `ln -sfn <prefix>/bin/zsh <bin-dir>/zsh`.

## Limitations

*   Only versions on conda-forge for your platform can be installed (for x86_64, called `linux-64` there: 5.6.2, 5.8, 5.9, 5.9.2). See the [package files](https://anaconda.org/conda-forge/zsh/files).
*   An installed prefix cannot be moved. Remove it and install again.
*   The script refuses to overwrite an existing prefix, or an existing `<bin-dir>/zsh` that is not a symlink.
*   Behind a proxy, set `https_proxy` (lowercase; `curl` and `wget` both read it).
