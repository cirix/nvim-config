#!/usr/bin/env bash
set -Eeuo pipefail

DEFAULT_REPO="https://github.com/cirix/nvim-config.git"
DRY_RUN=0
ASSUME_YES=0
SKIP_SYSTEM_PACKAGES=0
LAUNCH_NVIM=0
SDK_SCOPE="${NVIM_SDK_SCOPE:-all}"
SKIP_FONT=0
CONFIG_REPO="${NVIM_CONFIG_REPO:-$DEFAULT_REPO}"
CONFIG_DIR="${NVIM_CONFIG_DIR:-}"
TEMP_DIR=""

usage() {
  cat <<'EOF'
Install this Neovim configuration, language SDKs, and terminal font.

Usage: install.sh [options]

Options:
  --repo URL             Git repository to install (default: current config repo)
  --config-dir DIR       Neovim config directory (default: XDG/OS default)
  --skip-system-packages Do not install OS packages; install them yourself first
  --sdk-scope SCOPE      Install all, common, or no mise-managed SDKs (default: all)
  --skip-sdks            Alias for --sdk-scope none
  --skip-font            Do not install JetBrainsMono Nerd Font
  --yes                  Skip confirmation when backing up an existing config
  --dry-run              Print planned actions without changing anything
  --launch               Open Neovim after installation
  -h, --help             Show this help

Environment:
  NVIM_CONFIG_REPO       Override the default Git repository
  NVIM_CONFIG_DIR        Override the Neovim config directory
  NVIM_SDK_SCOPE         Set the SDK scope: all, common, or none
EOF
}

log() {
  printf '%s\n' "$*"
}

die() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

run() {
  if ((DRY_RUN)); then
    printf '[dry-run]'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

run_as_root() {
  if ((DRY_RUN)); then
    run sudo "$@"
  elif ((EUID == 0)); then
    run "$@"
  elif command -v sudo >/dev/null 2>&1; then
    run sudo "$@"
  elif command -v doas >/dev/null 2>&1; then
    run doas "$@"
  else
    die "Installing system packages requires root, sudo, or doas."
  fi
}

make_temp_dir() {
  if [[ -z "$TEMP_DIR" ]]; then
    TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/nvim-config-install.XXXXXX")"
  fi
  printf '%s\n' "$TEMP_DIR"
}

cleanup() {
  if [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" ]]; then
    rm -r "$TEMP_DIR"
  fi
}
trap cleanup EXIT

install_system_packages() {
  if ((SKIP_SYSTEM_PACKAGES)); then
    log "Skipping OS package installation as requested."
    return
  fi

  local os
  os="$(uname -s)"

  case "$os" in
    Darwin)
      if ! command -v brew >/dev/null 2>&1 && ((!DRY_RUN)); then
        die "Install Homebrew first, or rerun with --skip-system-packages."
      fi
      run brew install neovim git curl ripgrep fd fzf make node python unzip cmake ninja pkg-config
      ;;
    Linux)
      if [[ "${PREFIX:-}" == *com.termux* ]]; then
        command -v pkg >/dev/null 2>&1 || die "Termux package manager 'pkg' was not found."
        run pkg update
        run pkg install neovim git curl ripgrep fd fzf nodejs-lts python clang make cmake ninja unzip zip tar gzip
      elif command -v apt-get >/dev/null 2>&1; then
        run_as_root apt-get update
        local apt_args=(install)
        ((ASSUME_YES)) && apt_args+=(-y)
        run_as_root apt-get "${apt_args[@]}" neovim git curl ripgrep fd-find fzf build-essential cmake ninja-build pkg-config unzip zip tar gzip nodejs npm python3 python3-pip libssl-dev zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev libffi-dev liblzma-dev libncurses-dev libyaml-dev xclip wl-clipboard
      elif command -v dnf >/dev/null 2>&1; then
        local dnf_args=(install)
        ((ASSUME_YES)) && dnf_args+=(-y)
        run_as_root dnf "${dnf_args[@]}" neovim git curl ripgrep fd-find fzf make gcc gcc-c++ cmake ninja-build pkgconf-pkg-config unzip zip tar gzip nodejs npm python3 python3-pip openssl-devel zlib-devel bzip2-devel readline-devel sqlite-devel libffi-devel xz-devel ncurses-devel libyaml-devel xclip wl-clipboard
      elif command -v pacman >/dev/null 2>&1; then
        local pacman_args=(-S --needed)
        ((ASSUME_YES)) && pacman_args+=(--noconfirm)
        run_as_root pacman "${pacman_args[@]}" neovim git curl ripgrep fd fzf base-devel cmake ninja pkgconf unzip zip tar gzip nodejs npm python python-pip openssl zlib bzip2 readline sqlite libffi xz ncurses libyaml xclip wl-clipboard
      elif command -v zypper >/dev/null 2>&1; then
        local zypper_args=(install)
        ((ASSUME_YES)) && zypper_args+=(--non-interactive)
        run_as_root zypper "${zypper_args[@]}" neovim git curl ripgrep fd fzf make gcc gcc-c++ cmake ninja pkg-config unzip zip tar gzip nodejs npm python3 python3-pip libopenssl-devel zlib-devel libbz2-devel readline-devel sqlite3-devel libffi-devel xz-devel ncurses-devel libyaml-devel xclip wl-clipboard
      elif command -v apk >/dev/null 2>&1; then
        run_as_root apk update
        local apk_args=(add)
        ((ASSUME_YES)) && apk_args+=(--no-interactive)
        run_as_root apk "${apk_args[@]}" neovim git curl ripgrep fd fzf build-base cmake ninja pkgconf unzip zip tar gzip nodejs npm python3 py3-pip openssl-dev zlib-dev bzip2-dev readline-dev sqlite-dev libffi-dev xz-dev ncurses-dev yaml-dev
      elif command -v pkg >/dev/null 2>&1; then
        local pkg_args=(install)
        ((ASSUME_YES)) && pkg_args+=(-y)
        run_as_root pkg "${pkg_args[@]}" neovim git curl ripgrep fd-find fzf gmake cmake ninja pkgconf unzip zip node npm python3
      else
        die "No supported Linux package manager found (apt, dnf, pacman, zypper, apk, or Termux). Install dependencies manually and use --skip-system-packages."
      fi
      ;;
    FreeBSD)
      command -v pkg >/dev/null 2>&1 || die "FreeBSD pkg was not found."
      local freebsd_args=(install)
      ((ASSUME_YES)) && freebsd_args+=(-y)
      run_as_root pkg "${freebsd_args[@]}" neovim git curl ripgrep fd-find fzf gmake cmake ninja pkgconf unzip zip node npm python3
      ;;
    MINGW*|MSYS*|CYGWIN*)
      if ! command -v scoop >/dev/null 2>&1 && ((!DRY_RUN)); then
        die "For native Windows Bash, install Scoop first; WSL is also supported."
      fi
      run scoop install neovim git curl ripgrep fd fzf make nodejs-lts python cmake ninja unzip
      ;;
    *)
      die "Automatic package installation is not configured for '$os'. Install the dependencies manually and use --skip-system-packages."
      ;;
  esac
}

install_optional_lazygit() {
  if ((SKIP_SYSTEM_PACKAGES)) || command -v lazygit >/dev/null 2>&1; then
    return
  fi
  if ((DRY_RUN)); then
    log "[dry-run] Try to install the optional lazygit CLI from the detected package manager."
    return
  fi

  local os
  os="$(uname -s)"
  case "$os" in
    Darwin)
      if ! brew install lazygit; then
        log "lazygit is unavailable from Homebrew; install it separately if you use the lazygit plugin."
      fi
      ;;
    Linux)
      if [[ "${PREFIX:-}" == *com.termux* ]]; then
        if ! pkg install lazygit; then
          log "lazygit is unavailable in this Termux repository; install it separately if needed."
        fi
      elif command -v apt-get >/dev/null 2>&1; then
        local args=(install)
        ((ASSUME_YES)) && args+=(-y)
        if ! run_as_root apt-get "${args[@]}" lazygit; then
          log "lazygit is unavailable from apt; install it separately if you use the lazygit plugin."
        fi
      elif command -v dnf >/dev/null 2>&1; then
        local args=(install)
        ((ASSUME_YES)) && args+=(-y)
        if ! run_as_root dnf "${args[@]}" lazygit; then
          log "lazygit is unavailable from dnf; install it separately if you use the lazygit plugin."
        fi
      elif command -v pacman >/dev/null 2>&1; then
        local args=(-S --needed)
        ((ASSUME_YES)) && args+=(--noconfirm)
        if ! run_as_root pacman "${args[@]}" lazygit; then
          log "lazygit is unavailable from pacman; install it separately if you use the lazygit plugin."
        fi
      elif command -v zypper >/dev/null 2>&1; then
        local args=(install)
        ((ASSUME_YES)) && args+=(--non-interactive)
        if ! run_as_root zypper "${args[@]}" lazygit; then
          log "lazygit is unavailable from zypper; install it separately if you use the lazygit plugin."
        fi
      elif command -v apk >/dev/null 2>&1; then
        local args=(add)
        ((ASSUME_YES)) && args+=(--no-interactive)
        if ! run_as_root apk "${args[@]}" lazygit; then
          log "lazygit is unavailable from apk; install it separately if you use the lazygit plugin."
        fi
      else
        log "lazygit is optional; install it separately if you use the lazygit plugin."
      fi
      ;;
    FreeBSD)
      local args=(install)
      ((ASSUME_YES)) && args+=(-y)
      if ! run_as_root pkg "${args[@]}" lazygit; then
        log "lazygit is unavailable from pkg; install it separately if you use the lazygit plugin."
      fi
      ;;
    MINGW*|MSYS*|CYGWIN*)
      if ! scoop install lazygit; then
        log "lazygit is unavailable from Scoop; install it separately if you use the lazygit plugin."
      fi
      ;;
  esac
}

detect_config_dir() {
  if [[ -n "$CONFIG_DIR" ]]; then
    printf '%s\n' "$CONFIG_DIR"
    return
  fi

  local os
  os="$(uname -s)"
  case "$os" in
    MINGW*|MSYS*|CYGWIN*)
      if [[ -n "${LOCALAPPDATA:-}" ]] && command -v cygpath >/dev/null 2>&1; then
        printf '%s/%s\n' "$(cygpath -u "$LOCALAPPDATA")" "${NVIM_APPNAME:-nvim}"
      else
        printf '%s/.config/%s\n' "$HOME" "${NVIM_APPNAME:-nvim}"
      fi
      ;;
    *)
      printf '%s/%s\n' "${XDG_CONFIG_HOME:-$HOME/.config}" "${NVIM_APPNAME:-nvim}"
      ;;
  esac
}

ensure_user_path() {
  local path_line marker shell_name rc_file
  local -a rc_files
  path_line='export PATH="${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims:$HOME/.local/opt/nvim-stable/bin:$HOME/.local/bin:$PATH"'
  marker="# >>> nvim-config managed PATH >>>"
  export PATH="${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims:$HOME/.local/opt/nvim-stable/bin:$HOME/.local/bin:$PATH"

  case "$(basename "${SHELL:-}")" in
    zsh) shell_name=zsh ;;
    bash) shell_name=bash ;;
    *) shell_name=unknown ;;
  esac

  case "$shell_name" in
    zsh) rc_files=("$HOME/.profile" "$HOME/.zprofile" "$HOME/.zshrc") ;;
    bash) rc_files=("$HOME/.profile" "$HOME/.bash_profile" "$HOME/.bashrc") ;;
    *) rc_files=("$HOME/.profile" "$HOME/.bashrc" "$HOME/.zshrc") ;;
  esac

  for rc_file in "${rc_files[@]}"; do
    if [[ -f "$rc_file" ]] && grep -Fq "$marker" "$rc_file"; then
      continue
    fi
    if ((DRY_RUN)); then
      log "[dry-run] Add the Neovim tool PATH to $rc_file"
    else
      {
        printf '\n%s\n' "$marker"
        printf '%s\n' "$path_line"
        printf '%s\n' "# <<< nvim-config managed PATH <<<"
      } >>"$rc_file"
      log "Added local Neovim tools to PATH in $rc_file"
    fi
  done
}

install_optional_os_package() {
  local package="$1"
  local os
  os="$(uname -s)"

  if ((DRY_RUN)); then
    log "[dry-run] Try to install optional OS package '$package'."
    return
  fi

  case "$os" in
    Darwin)
      if ! brew install "$package"; then
        log "Package '$package' was unavailable from Homebrew; install it separately if needed."
      fi
      ;;
    Linux)
      if [[ "${PREFIX:-}" == *com.termux* ]]; then
        if ! pkg install "$package"; then
          log "Package '$package' was unavailable in the Termux repositories."
        fi
      elif command -v apt-get >/dev/null 2>&1; then
        local args=(install)
        ((ASSUME_YES)) && args+=(-y)
        if ! run_as_root apt-get "${args[@]}" "$package"; then
          log "Package '$package' was unavailable from apt."
        fi
      elif command -v dnf >/dev/null 2>&1; then
        local args=(install)
        ((ASSUME_YES)) && args+=(-y)
        if ! run_as_root dnf "${args[@]}" "$package"; then
          log "Package '$package' was unavailable from dnf."
        fi
      elif command -v pacman >/dev/null 2>&1; then
        local args=(-S --needed)
        ((ASSUME_YES)) && args+=(--noconfirm)
        if ! run_as_root pacman "${args[@]}" "$package"; then
          log "Package '$package' was unavailable from pacman."
        fi
      elif command -v zypper >/dev/null 2>&1; then
        local args=(install)
        ((ASSUME_YES)) && args+=(--non-interactive)
        if ! run_as_root zypper "${args[@]}" "$package"; then
          log "Package '$package' was unavailable from zypper."
        fi
      elif command -v apk >/dev/null 2>&1; then
        local args=(add)
        ((ASSUME_YES)) && args+=(--no-interactive)
        if ! run_as_root apk "${args[@]}" "$package"; then
          log "Package '$package' was unavailable from apk."
        fi
      else
        log "No supported package manager found for '$package'; install it separately if needed."
      fi
      ;;
    FreeBSD)
      local args=(install)
      ((ASSUME_YES)) && args+=(-y)
      if ! run_as_root pkg "${args[@]}" "$package"; then
        log "Package '$package' was unavailable from FreeBSD pkg."
      fi
      ;;
    MINGW*|MSYS*|CYGWIN*)
      if ! scoop install "$package"; then
        log "Package '$package' was unavailable from Scoop."
      fi
      ;;
    *)
      log "No package mapping for '$package' on $os; install it separately if needed."
      ;;
  esac
}

install_extended_sdk_packages() {
  if ((SKIP_SYSTEM_PACKAGES)); then
    log "Skipping R, Composer, and TeX Live because --skip-system-packages was requested."
    return
  fi

  local os
  os="$(uname -s)"
  log "Installing R, Composer, and TeX Live using the system package manager."

  if ((DRY_RUN)); then
    log "[dry-run] Install R, Composer, and TeX Live packages appropriate for $os."
    return
  fi

  case "$os" in
    Darwin)
      install_optional_os_package r
      install_optional_os_package composer
      if ! brew install --cask mactex-no-gui; then
        log "MacTeX was unavailable from Homebrew; install TeX Live separately if needed."
      fi
      ;;
    Linux)
      if [[ "${PREFIX:-}" == *com.termux* ]]; then
        install_optional_os_package r
        install_optional_os_package composer
        install_optional_os_package texlive
      elif command -v apt-get >/dev/null 2>&1; then
        install_optional_os_package r-base
        install_optional_os_package composer
        install_optional_os_package texlive-full
      elif command -v dnf >/dev/null 2>&1; then
        install_optional_os_package R
        install_optional_os_package composer
        install_optional_os_package texlive-scheme-full
      elif command -v pacman >/dev/null 2>&1; then
        install_optional_os_package r
        install_optional_os_package composer
        local args=(-S --needed)
        ((ASSUME_YES)) && args+=(--noconfirm)
        if ! run_as_root pacman "${args[@]}" texlive-basic texlive-latex texlive-latexrecommended texlive-latexextra texlive-fontsrecommended texlive-fontsextra texlive-mathscience texlive-pictures texlive-xetex texlive-luatex; then
          log "Some TeX Live packages were unavailable from pacman; install TeX Live separately if needed."
        fi
      elif command -v zypper >/dev/null 2>&1; then
        install_optional_os_package R-base
        install_optional_os_package composer
        install_optional_os_package texlive-scheme-full
      elif command -v apk >/dev/null 2>&1; then
        install_optional_os_package R
        install_optional_os_package composer
        install_optional_os_package texlive-full
      fi
      ;;
    FreeBSD)
      install_optional_os_package R
      install_optional_os_package composer
      install_optional_os_package texlive-full
      ;;
    MINGW*|MSYS*|CYGWIN*)
      install_optional_os_package R
      install_optional_os_package composer
      install_optional_os_package texlive
      ;;
  esac
}

install_mise() {
  if command -v mise >/dev/null 2>&1; then
    log "mise $(mise --version | sed -n '1p') is already installed."
    return
  fi

  if ((DRY_RUN)); then
    log "[dry-run] Download the official mise installer and install mise to $HOME/.local/bin/mise"
    return
  fi

  command -v curl >/dev/null 2>&1 || die "curl is required to install mise."
  local installer_dir installer_script
  installer_dir="$(make_temp_dir)"
  installer_script="$installer_dir/mise-install.sh"
  run curl --fail --location --retry 3 https://mise.run --output "$installer_script"
  run env MISE_INSTALL_PATH="$HOME/.local/bin/mise" sh "$installer_script"
  export PATH="$HOME/.local/bin:$PATH"
  command -v mise >/dev/null 2>&1 || die "mise installation completed without a mise executable on PATH."
}

install_mise_sdks() {
  if [[ "$SDK_SCOPE" == none ]]; then
    log "Skipping mise-managed SDK installation."
    return
  fi

  local -a common_tools all_tools
  common_tools=(node@lts python@latest go@latest rust@stable java@25 dotnet@latest php@latest ruby@latest cmake@latest)
  all_tools=(
    "${common_tools[@]}"
    clojure@latest erlang@latest ghc@latest julia@latest scala@latest kotlin@latest
    zig@latest dart@latest flutter@latest terraform@latest typst@latest helm@latest
    maven@latest gradle@latest ansible@latest
  )

  install_mise
  if ((DRY_RUN)); then
    if [[ "$SDK_SCOPE" == common ]]; then
      log "[dry-run] mise use --global --yes --jobs 4 ${common_tools[*]}"
    else
      log "[dry-run] mise use --global --yes --jobs 4 ${all_tools[*]}"
    fi
    return
  fi

  if [[ "$SDK_SCOPE" == common ]]; then
    run mise use --global --yes --jobs 4 "${common_tools[@]}"
  else
    run mise use --global --yes --jobs 4 "${all_tools[@]}"
  fi
}

ensure_mise_activation() {
  if [[ "$SDK_SCOPE" == none ]]; then
    return
  fi

  local shell_name rc_file marker
  case "$(basename "${SHELL:-}")" in
    zsh) shell_name=zsh; rc_file="$HOME/.zshrc" ;;
    bash) shell_name=bash; rc_file="$HOME/.bashrc" ;;
    *) log "Add 'eval \"\$(mise activate <bash-or-zsh>)\"' to your shell startup file to activate mise."; return ;;
  esac

  marker="# >>> mise activation >>>"
  if [[ -f "$rc_file" ]] && grep -Fq "$marker" "$rc_file"; then
    return
  fi
  if ((DRY_RUN)); then
    log "[dry-run] Add mise activation to $rc_file"
    return
  fi

  {
    printf '\n%s\n' "$marker"
    printf 'eval "$(mise activate %s)"\n' "$shell_name"
    printf '%s\n' "# <<< mise activation <<<"
  } >>"$rc_file"
  log "Added mise activation to $rc_file"
}

install_nerd_font() {
  if ((SKIP_FONT)); then
    log "Skipping JetBrainsMono Nerd Font installation."
    return
  fi

  local os
  os="$(uname -s)"
  case "$os" in
    MINGW*|MSYS*|CYGWIN*)
      if ((DRY_RUN)); then
        log "[dry-run] Add the Scoop nerd-fonts bucket and install JetBrainsMono-NF"
        return
      fi
      command -v scoop >/dev/null 2>&1 || die "Scoop is required to install fonts in Windows Git Bash."
      if ! scoop bucket list | grep -Fx nerd-fonts >/dev/null; then
        run scoop bucket add nerd-fonts https://github.com/matthewjberger/scoop-nerd-fonts
      fi
      run scoop install JetBrainsMono-NF
      return
      ;;
  esac

  if ((DRY_RUN)); then
    if [[ "$os" == Linux && "${PREFIX:-}" == *com.termux* ]]; then
      log "[dry-run] Download JetBrainsMono Nerd Font and install its regular font as $HOME/.termux/font.ttf"
    elif [[ "$os" == Darwin ]]; then
      log "[dry-run] Download JetBrainsMono Nerd Font and install it under $HOME/Library/Fonts"
    else
      log "[dry-run] Download JetBrainsMono Nerd Font and install it under ${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
    fi
    return
  fi

  command -v curl >/dev/null 2>&1 || die "curl is required to download JetBrainsMono Nerd Font."
  command -v unzip >/dev/null 2>&1 || die "unzip is required to install JetBrainsMono Nerd Font."
  local temp_dir archive extracted font_dir font_file
  temp_dir="$(make_temp_dir)"
  archive="$temp_dir/JetBrainsMono.zip"
  extracted="$temp_dir/JetBrainsMono"
  run curl --fail --location --retry 3 \
    https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip \
    --output "$archive"
  run mkdir -p "$extracted"
  run unzip -q "$archive" -d "$extracted"

  if [[ "$os" == Linux && "${PREFIX:-}" == *com.termux* ]]; then
    font_dir="$HOME/.termux"
    font_file="$(find "$extracted" -type f -name 'JetBrainsMonoNerdFont-Regular.ttf' -print | sed -n '1p')"
    [[ -n "$font_file" ]] || die "The JetBrainsMono Nerd Font archive did not contain its regular TTF."
    run mkdir -p "$font_dir"
    run cp -f "$font_file" "$font_dir/font.ttf"
    log "Installed the Termux font; restart the Termux app to apply it."
    return
  fi

  if [[ "$os" == Darwin ]]; then
    font_dir="$HOME/Library/Fonts"
  else
    font_dir="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/NerdFonts/JetBrainsMono"
  fi
  run mkdir -p "$font_dir"
  find "$extracted" -type f \( -iname '*.ttf' -o -iname '*.otf' \) -exec cp -f {} "$font_dir/" \;
  font_file="$(find "$font_dir" -type f \( -iname '*.ttf' -o -iname '*.otf' \) -print | sed -n '1p')"
  if [[ -z "$font_file" ]]; then
    die "No JetBrainsMono font files were found in the downloaded archive."
  fi
  if command -v fc-cache >/dev/null 2>&1; then
    run fc-cache -f "$font_dir"
  fi
  log "Installed JetBrainsMono Nerd Font under $font_dir."
  log "Select 'JetBrainsMono Nerd Font' in your terminal's font settings to use it."
}

is_supported_nvim_version() {
  local version major minor
  version="$("$1" --version 2>/dev/null | sed -n '1s/^NVIM v\([0-9][0-9.]*\).*/\1/p')"
  [[ -n "$version" ]] || return 1
  major="${version%%.*}"
  minor="${version#*.}"
  minor="${minor%%.*}"
  ((major > 0 || minor >= 12))
}

install_official_nvim() {
  local os arch asset url archive install_dir temp_dir
  os="$(uname -s)"
  arch="$(uname -m)"

  case "$arch" in
    x86_64|amd64) arch=x86_64 ;;
    arm64|aarch64) arch=arm64 ;;
    *) die "No official Neovim stable binary is available for architecture '$arch'; install Neovim 0.12+ manually." ;;
  esac

  case "$os" in
    Linux) asset="nvim-linux-${arch}.tar.gz" ;;
    Darwin) asset="nvim-macos-${arch}.tar.gz" ;;
    *) die "The installed Neovim is older than 0.12 and no automatic binary fallback is available for '$os'." ;;
  esac

  url="https://github.com/neovim/neovim/releases/download/stable/${asset}"
  install_dir="$HOME/.local/opt/nvim-stable"

  if ((DRY_RUN)); then
    log "[dry-run] Download $url and extract it to $install_dir"
    return
  fi

  command -v curl >/dev/null 2>&1 || die "curl is required to download Neovim."
  command -v tar >/dev/null 2>&1 || die "tar is required to extract Neovim."
  temp_dir="$(make_temp_dir)"
  archive="$temp_dir/$asset"
  run curl --fail --location --retry 3 "$url" --output "$archive"
  run mkdir -p "$install_dir"
  run tar -xzf "$archive" --strip-components=1 -C "$install_dir"
  export PATH="$install_dir/bin:$PATH"
}

ensure_nvim_version() {
  if command -v nvim >/dev/null 2>&1 && is_supported_nvim_version nvim; then
    log "Neovim $(nvim --version | sed -n '1p') meets the 0.12+ requirement."
    return
  fi

  log "Neovim 0.12 or newer is required by the native Copilot integration."
  install_official_nvim

  if ((DRY_RUN)); then
    return
  fi
  command -v nvim >/dev/null 2>&1 && is_supported_nvim_version nvim ||
    die "Neovim 0.12+ could not be installed or found on PATH."
  log "Using $(nvim --version | sed -n '1p')."
}

find_local_config() {
  local script_dir candidate
  if [[ ! -f "${BASH_SOURCE[0]}" ]]; then
    return 0
  fi
  script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
  candidate="$(cd -- "$script_dir/.." && pwd -P)"
  if [[ -f "$candidate/init.lua" && -f "$candidate/lazyvim.json" ]]; then
    printf '%s\n' "$candidate"
  fi
}

install_config() {
  local destination="$1"
  local local_source="$2"
  local staged backup

  if [[ -n "$local_source" && -d "$destination" && "$local_source" -ef "$destination" ]]; then
    log "The configuration is already at $destination; keeping the working tree unchanged."
    return
  fi

  if ((DRY_RUN)); then
    if [[ -n "$local_source" ]]; then
      log "[dry-run] Copy the local configuration from $local_source"
    else
      log "[dry-run] Clone $CONFIG_REPO"
    fi
    if [[ -e "$destination" ]]; then
      log "[dry-run] Back up the existing configuration at $destination"
    fi
    return
  fi

  local temp_dir
  temp_dir="$(make_temp_dir)"
  staged="$temp_dir/config"
  if [[ -n "$local_source" ]]; then
    mkdir -p "$staged"
    cp -R "$local_source/." "$staged/"
  else
    command -v git >/dev/null 2>&1 || die "git is required to clone $CONFIG_REPO."
    git clone "$CONFIG_REPO" "$staged"
  fi

  if [[ -e "$destination" ]]; then
    if ((ASSUME_YES)); then
      :
    elif [[ ! -t 0 ]]; then
      die "$destination already exists. Run interactively to back it up, or pass --yes."
    else
      local answer
      read -r -p "$destination exists. Back it up and replace it? [y/N] " answer
      [[ "$answer" =~ ^[Yy]$ ]] || die "Installation cancelled; existing configuration was left untouched."
    fi

    backup="${destination}.backup.$(date +%Y%m%d-%H%M%S)"
    if [[ -e "$backup" ]]; then
      backup="${backup}.$$"
    fi
    mv "$destination" "$backup"
    log "Backed up the existing configuration to $backup"
  fi

  mkdir -p "$(dirname "$destination")"
  mv "$staged" "$destination"
  log "Installed the Neovim configuration at $destination"
}

install_npm_tools() {
  if ! command -v npm >/dev/null 2>&1; then
    if ((DRY_RUN)); then
      log '[dry-run] Install Copilot language server, Tree-sitter CLI, TypeScript, Angular CLI, and Prisma with npm under ~/.local'
      return
    fi
    die "npm is required. Install Node.js/npm or rerun without --skip-system-packages."
  fi

  local packages=()
  command -v copilot-language-server >/dev/null 2>&1 || packages+=("@github/copilot-language-server")
  command -v tree-sitter >/dev/null 2>&1 || packages+=("tree-sitter-cli")
  command -v tsc >/dev/null 2>&1 || packages+=("typescript")
  command -v ng >/dev/null 2>&1 || packages+=("@angular/cli")
  command -v prisma >/dev/null 2>&1 || packages+=("prisma")

  if ((${#packages[@]} == 0)); then
    log "Copilot language server and configured npm tools are already installed."
    return
  fi

  log "Installing user-local npm tools: ${packages[*]}"
  run npm install --global --prefix "$HOME/.local" "${packages[@]}"
}

install_lazy_plugins() {
  if ((DRY_RUN)); then
    log "[dry-run] nvim --headless '+Lazy! install' +qa"
    return
  fi
  run_configured_nvim --headless "+Lazy! install" +qa
}

run_configured_nvim() {
  local config_parent config_name
  config_parent="$(dirname "$CONFIG_DIR")"
  config_name="$(basename "$CONFIG_DIR")"
  run env XDG_CONFIG_HOME="$config_parent" NVIM_APPNAME="$config_name" nvim "$@"
}

while (($#)); do
  case "$1" in
    --repo)
      (($# >= 2)) || die "--repo requires a URL."
      CONFIG_REPO="$2"
      shift 2
      ;;
    --config-dir)
      (($# >= 2)) || die "--config-dir requires a directory."
      CONFIG_DIR="$2"
      shift 2
      ;;
    --skip-system-packages|--skip-packages)
      SKIP_SYSTEM_PACKAGES=1
      shift
      ;;
    --sdk-scope)
      (($# >= 2)) || die "--sdk-scope requires all, common, or none."
      SDK_SCOPE="$2"
      shift 2
      ;;
    --skip-sdks)
      SDK_SCOPE=none
      shift
      ;;
    --skip-font)
      SKIP_FONT=1
      shift
      ;;
    --yes|-y)
      ASSUME_YES=1
      shift
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --launch)
      LAUNCH_NVIM=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      die "Unknown option: $1"
      ;;
  esac
done

case "$SDK_SCOPE" in
  all|common|none) ;;
  *) die "Invalid SDK scope '$SDK_SCOPE'; choose all, common, or none." ;;
esac

CONFIG_DIR="$(detect_config_dir)"
if [[ "$CONFIG_DIR" != "/" ]]; then
  CONFIG_DIR="${CONFIG_DIR%/}"
fi
[[ "$CONFIG_DIR" == /* ]] || CONFIG_DIR="$PWD/$CONFIG_DIR"
[[ "$CONFIG_DIR" != "/" &&
  "$CONFIG_DIR" != "$HOME" &&
  "$CONFIG_DIR" != "${XDG_CONFIG_HOME:-$HOME/.config}" &&
  "$HOME" != "$CONFIG_DIR/"* ]] ||
  die "Refusing to use an unsafe config directory: $CONFIG_DIR"
local_config="$(find_local_config)"

log "Installing dependencies for Bash/Zsh-based systems."
install_system_packages
install_optional_lazygit
ensure_user_path
ensure_nvim_version

install_extended_sdk_packages
install_mise_sdks
ensure_mise_activation
install_nerd_font
install_npm_tools
install_config "$CONFIG_DIR" "$local_config"

if ((DRY_RUN)); then
  install_lazy_plugins
  log "Dry run complete; no files or packages were changed."
  exit 0
fi

if command -v fdfind >/dev/null 2>&1 && ! command -v fd >/dev/null 2>&1; then
  mkdir -p "$HOME/.local/bin"
  ln -s "$(command -v fdfind)" "$HOME/.local/bin/fd"
  log "Added the fd command alias required by Neovim pickers."
fi

install_lazy_plugins
log "Neovim configuration, SDKs, and core tools are installed."
log "Start Neovim with: nvim"
log "For Copilot, run :LspCopilotSignIn once and approve the browser sign-in."

if ((LAUNCH_NVIM)); then
  config_parent="$(dirname "$CONFIG_DIR")"
  config_name="$(basename "$CONFIG_DIR")"
  exec env XDG_CONFIG_HOME="$config_parent" NVIM_APPNAME="$config_name" nvim
fi
