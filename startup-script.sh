#!/bin/bash
set -ex

mkdir -p /home/lazycat/lzc-home
sudo /home/lazycat/mount-mappied --map-mount b:0:1000:1 /lzcapp/run/mnt/home /home/lazycat/lzc-home

xfce4-panel --add=systray --display=:1.0
ln -svfn /lzcapp/var '/home/lazycat/Desktop/本应用数据(支持读写)'
ln -svfn /home/lazycat/lzc-home '/home/lazycat/Desktop/懒猫网盘数据(支持读写，请谨慎操作)'

# 默认启动ime。KasmVNC 升级后 bundle 里的字符串可能变化，
# 所以这里显式检查是否命中，没命中就打日志（不阻断桌面启动）。
BUNDLE=/usr/share/kasmvnc/www/dist/main.bundle.js
if grep -q "UI.initSetting('enable_ime', false)" "$BUNDLE"; then
    sudo sed -i "s/UI.initSetting('enable_ime', false)/UI.initSetting('enable_ime', true)/g" "$BUNDLE"
    echo "enable_ime: patched"
elif grep -q "UI.initSetting('enable_ime', true)" "$BUNDLE"; then
    echo "enable_ime: already enabled"
else
    echo "WARNING: enable_ime pattern not found in $BUNDLE -- 输入法默认未开启，需要手动在设置里打开" >&2
fi
