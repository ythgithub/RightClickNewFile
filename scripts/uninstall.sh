#!/usr/bin/env bash
set -euo pipefail

INSTALL_APP="/Applications/RightClickNewFile.app"
APPEX_PATH="$INSTALL_APP/Contents/PlugIns/RightClickNewFileFinderSync.appex"
EXT_ID="io.github.ythgithub.RightClickNewFile.FinderSync"
APP_SUPPORT_DIR="$HOME/Library/Application Support/RightClickNewFile"

PURGE=false
if [[ "${1:-}" == "--purge" ]]; then
  PURGE=true
fi

echo "==> Stopping running processes..."
pkill -x RightClickNewFile || true
pkill -x RightClickNewFileFinderSync || true

echo "==> Unregistering Finder Sync Extension..."
pluginkit -e ignore -i "$EXT_ID" >/dev/null 2>&1 || true
if [[ -d "$APPEX_PATH" ]]; then
  pluginkit -r "$APPEX_PATH" >/dev/null 2>&1 || true
fi

if [[ -d "$INSTALL_APP" ]]; then
  echo "==> Removing $INSTALL_APP..."
  rm -rf "$INSTALL_APP"
else
  echo "==> $INSTALL_APP not found, skipping."
fi

if [[ -d "$APP_SUPPORT_DIR" ]]; then
  if [[ "$PURGE" == "true" ]]; then
    echo "==> Removing $APP_SUPPORT_DIR..."
    rm -rf "$APP_SUPPORT_DIR"
  else
    read -r -p "是否同时删除配置与自定义模板目录 ($APP_SUPPORT_DIR)? [y/N] " reply
    if [[ "$reply" =~ ^[Yy]$ ]]; then
      echo "==> Removing $APP_SUPPORT_DIR..."
      rm -rf "$APP_SUPPORT_DIR"
    else
      echo "==> Kept $APP_SUPPORT_DIR."
    fi
  fi
fi

echo "==> Uninstall complete. If the menu entry still lingers in Finder, run: killall Finder"
