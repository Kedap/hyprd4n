#!/usr/bin/env bash
# Fedora: compila el módulo de las figuras del bloqueo para este usuario.
set -euo pipefail
revision=8a6fe8961749887d677700b6508e0c9249968b7e
dependencias=(git gcc-c++ cmake make qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtshadertools-devel)
if ! rpm -q --quiet "${dependencias[@]}"; then
  sudo dnf install "${dependencias[@]}"
fi

base="${XDG_DATA_HOME:-$HOME/.local/share}/hypr-shell"
mkdir -p "$base"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git init -q "$tmp/src"
git -C "$tmp/src" fetch -q --depth 1 https://github.com/soramanew/m3shapes.git "$revision"
git -C "$tmp/src" checkout -q --detach "$revision"

destino="$base/m3shapes"
cmake -S "$tmp/src" -B "$tmp/build" -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$destino" -DCMAKE_INSTALL_LIBDIR=lib -DINSTALL_QMLDIR=qml
cmake --build "$tmp/build" --parallel 2
cmake --install "$tmp/build"
test -s "$destino/qml/M3Shapes/qmldir"
echo "M3Shapes instalado en $destino. Se usará en el próximo bloqueo."
