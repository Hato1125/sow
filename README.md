# sow

A zero-dependency, self-contained dotfile bootstrapper written in POSIX sh. Deploy packages and symlink dotfiles with a single command.

sow is a single shell script with no external dependencies beyond a POSIX shell and its standard utilities. Add it to your dotfiles repository as a Git submodule and you can bootstrap any machine with just `git clone` and `git submodule update` -- no package manager, no installer, no runtime needed.

## Usage

```
sow [COMMAND] [OPTION]... [TARGET]...
```

### Commands

|Command |Description|
|-|-|
|`deploy`|Deploy targets|
|`help`|Display usage information|

### Options

|Option|Description|
|-|-|
|`-n`|Dry run; print actions without executing them|
|`-f`|Force; replace conflicting files and links instead of failing|

### Targets

|Target|Description|
|-|-|
|`pkg`|Packages|
|`dot`|Dotfiles|

With no target, both packages and dotfiles are deployed. Options must come before targets.

## Configuration

Both files are sourced by sow as POSIX sh. Write them in POSIX sh only; shell-specific features such as Bash arrays or `[[ ]]` may not work.

### pkg.conf

Defines the package manager command and the packages to install.

```sh
installer paru -S --needed --noconfirm

pkg git \
    neovim \
    zed
```

- `installer` -- sets the install command and its flags.
- `pkg` -- adds packages to install. It may be called more than once.

### dot.conf

Defines source and destination paths.

```sh
link ./test "$HOME/.config/test"

copy ./rules.md "$HOME/.config/example/rules.md"
```

`link` and `copy` take one or more source-destination pairs and may be called more than once. Sources may appear more than once, but duplicate destinations are rejected before deployment. Entries are deployed in the order they appear.

- `link` creates symbolic links, creating directories as needed. Matching links are skipped; conflicting files or links stop deployment with an error. Unrelated files and links are left untouched. With `-f`, conflicting files and links are removed and replaced, which is useful after moving the dotfiles repository; a directory in the way of a file is never removed and still fails.
- `copy` copies regular files, for software that does not follow symbolic links. Identical files are skipped; files with different contents stop deployment with an error, and are replaced with `-f`. Symbolic links at the destination are always replaced.

Dry runs check for conflicts without making changes. If deployment fails, earlier changes are not rolled back.

## License

[BSD 2-Clause](LICENSE)
