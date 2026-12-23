#!/usr/bin/env bash
# Install wls: the packages it calls, the thesaurus, and the stow links.
set -euo pipefail

packages=(aspell aspell-en curl dict dict-wn dictd python3 stow)
base_url=https://raw.githubusercontent.com/LibreOffice/dictionaries/libreoffice-25.2.5.2/en
# The WordNet licence has to accompany every copy of the thesaurus.
checksums="\
8a3e4637450b7277428da248f0a604b5c92942bc30507220c051181462340f39  th_en_US_v2.dat
23dbc4f3ea771304e5ab3e5709843813d2619f3c0cfc81229b53fcdb9985f29a  WordNet_license.txt"

usage() {
  echo "usage: ${0##*/} [-h] [-t TARGET]"
  echo "Install wls and its dictionaries. TARGET is the directory to stow into (default: $HOME)."
}

target=$HOME
while getopts ht: option; do
  case $option in
    h) usage; exit ;;
    t) target=$OPTARG ;;
    *) usage >&2; exit 2 ;;
  esac
done
shift $((OPTIND - 1))
if (($#)); then
  usage >&2
  exit 2
fi

package_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

missing=()
for package in "${packages[@]}"; do
  status=$(dpkg-query -W -f '${db:Status-Status}' "$package" 2>/dev/null || true)
  [[ $status == installed ]] || missing+=("$package")
done
if ((${#missing[@]})); then
  echo "Installing ${missing[*]}"
  sudo apt-get update
  sudo apt-get install "${missing[@]}"
fi

data_dir=$package_dir/.local/share/dict
mkdir -p "$data_dir"
download_dir=$(mktemp -d)
trap 'rm -rf "$download_dir"' EXIT
while read -r checksum name; do
  if sha256sum --check --status <<<"$checksum  $data_dir/$name" &>/dev/null; then
    continue
  fi
  echo "Downloading $name"
  curl -fsSL --retry 3 -o "$download_dir/$name" "$base_url/$name"
  sha256sum --check --quiet <<<"$checksum  $download_dir/$name"
  install -m 644 "$download_dir/$name" "$data_dir/$name"
done <<<"$checksums"

# Without these directories, stow links the whole of .local into this package.
mkdir -p "$target/.local/bin" "$target/.local/share"
stow -d "$(dirname "$package_dir")" -t "$target" "$(basename "$package_dir")"

echo "Installed $target/.local/bin/wls"
if [[ :$PATH: != *":$target/.local/bin:"* ]]; then
  echo "Add $target/.local/bin to PATH to run it as wls"
fi
