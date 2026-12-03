#!/bin/sh
set -eu

MPV=${MPV:-mpv}
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT INT TERM

mkdir -p "$TMP_DIR/scripts" "$TMP_DIR/script-opts"

cp layout-bindings.lua "$TMP_DIR/scripts/layout-bindings.lua"
cp keymaps/ru-jcuken.conf "$TMP_DIR/script-opts/layout-bindings-keymap-ru.conf"
cp tests/smoke.lua "$TMP_DIR/scripts/smoke.lua"

printf 'keymap_file=~~/script-opts/layout-bindings-keymap-ru.conf\n' >"$TMP_DIR/script-opts/layout-bindings.conf"

printf '%s\n' \
	'q ignore' \
	'q show-text q-en' \
	'Ctrl+q show-text Ctrl-q-en' \
	'g-w show-text g-w' \
	'Ctrl+a-b show-text Ctrl+a-b' \
	'a-b-c show-text a-b-c' \
	'a-q-c show-text a-q-c' \
	'x ignore' \
	'x nonrepeatable add volume 1' \
	>"$TMP_DIR/input.conf"

timeout 4s "$MPV" \
	--config-dir="$TMP_DIR" \
	--idle=yes \
	--force-window=no \
	--vo=null \
	--ao=null \
	--msg-level=all=error
