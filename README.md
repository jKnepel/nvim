# NVIM config

## Lazygit

The lazygit config is part of this repo (`lazygit/`) so it is the same on every device:

| File | Purpose |
| --- | --- |
| `lazygit/config.yml` | Shared settings: arrow keys switch tabs, `delta` diffs, `<c-g>` opens `serie`, branch graph in the Status panel |
| `lazygit/unix.yml` | Linux/macOS: Status panel views, using `git-graph-view.sh` |
| `lazygit/windows.yml` | Windows: Status panel views, calling `git-graph` directly |
| `lazygit/git-graph-view.sh` | Fits the `git-graph` output to the panel width |

### Setup

Inside nvim nothing has to be set up: `lua/default/lazy/git.lua` points `LG_CONFIG_FILE` at
`config.yml` plus the file for the current OS.

To use the same config when starting lazygit from a terminal, set `LG_CONFIG_FILE` once per
device. `config.yml` has to be the first entry.

Linux/macOS (fish):

```fish
set -Ux LG_CONFIG_FILE ~/.config/nvim/lazygit/config.yml,$HOME/.config/nvim/lazygit/unix.yml
```

Linux/macOS (bash/zsh, in the shell's rc file):

```sh
export LG_CONFIG_FILE="$HOME/.config/nvim/lazygit/config.yml,$HOME/.config/nvim/lazygit/unix.yml"
```

Windows (new terminals pick it up):

```bat
setx LG_CONFIG_FILE "%LOCALAPPDATA%\nvim\lazygit\config.yml,%LOCALAPPDATA%\nvim\lazygit\windows.yml"
```

### Dependencies

| Tool | Used for | Needed on |
| --- | --- | --- |
| [lazygit](https://github.com/jesseduffield/lazygit) | the git UI itself | all |
| [git-graph](https://github.com/mlange-42/git-graph) | branch graph in the Status panel | all |
| [delta](https://github.com/dandavison/delta) | side-by-side diffs | all |
| [serie](https://github.com/lusingander/serie) | commit graph on `<c-g>` | all |
| `sh`, `bash`, `perl` | `git-graph-view.sh` | Linux/macOS |

Without `git-graph` the first Status panel view shows an error; pressing `a` still cycles to
the two plain `git log` views.
