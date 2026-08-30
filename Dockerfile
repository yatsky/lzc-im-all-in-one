# Pull base image.
FROM kasmweb/core-debian-bookworm:1.18.0-rolling-daily
USER root

RUN usermod -l lazycat kasm-user
RUN echo 'lazycat ALL=(ALL) NOPASSWD: ALL' >> /etc/sudoers
ENV HOME /home/lazycat
WORKDIR $HOME

RUN apt-get update && \
    apt-get install -y \
        telegram-desktop firefox-esr wget xdg-utils \
        shared-mime-info desktop-file-utils \
        libgtk-3-0 libglib2.0-0 libnspr4 libnss3 \
        libx11-6 libx11-xcb1 libxcomposite1 libxdamage1 libxext6 libxfixes3 \
        libxi6 libxrandr2 libxrender1 libxkbcommon-x11-0 libxss1 libxtst6 \
        libatk1.0-0 libatk-bridge2.0-0 libcairo2 libpango-1.0-0 libpangocairo-1.0-0 \
        libcups2 libdbus-1-3 libfontconfig1 libgbm1 libstdc++6 libgcc-s1 libc6 \
        libxcb1 libxcb-icccm4 libxcb-image0 libxcb-keysyms1 libxcb-randr0 libxcb-render0 \
        libxcb-render-util0 libxcb-shape0 libxcb-shm0 libxcb-sync1 libxcb-util1 \
        libxcb-xfixes0 libxcb-xinerama0 libxcb-glx0 libatomic1 gdb && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# xpra (separate layer: its repo has been flaky in the past)
RUN set -eux; \
    wget -O /usr/share/keyrings/xpra.asc https://xpra.org/xpra.asc; \
    wget -O /etc/apt/sources.list.d/xpra.sources \
        https://raw.githubusercontent.com/Xpra-org/xpra/master/packaging/repos/bookworm/xpra.sources; \
    apt-get update; \
    apt-get install -y xpra; \
    apt-get clean; rm -rf /var/lib/apt/lists/*

# WeChat: rolling URL, always resolves to the current release.
RUN set -eux; \
    wget -O /tmp/wechat.deb https://dldir1v6.qq.com/weixin/Universal/Linux/WeChatLinux_x86_64.deb; \
    apt-get update; \
    apt-get install -y --no-install-recommends /tmp/wechat.deb; \
    rm -f /tmp/wechat.deb; \
    apt-get clean; rm -rf /var/lib/apt/lists/*

# QQ: Tencent's im.qq.com "rainbow/linuxQQDownload" endpoint is stale (it still
# advertises 3.2.18 URLs under dldir1*.qq.com that 404 everywhere), and they only
# ever host the current release. The live source of truth is pcConfig.json, which
# is what Flathub's com.qq.QQ tracks. One quirk: it advertises a /QQNTV2/ path
# that returns 403 -- the same file under /QQNT/ serves fine, so rewrite it.
# Override QQ_DEB_URL to pin a specific build. Fails the build if QQ cannot be
# installed: the previous `wget ... || apt-get -f install` chain swallowed the
# 404 and silently produced images with no QQ at all.
ARG QQ_DEB_URL=""
RUN set -eux; \
    url="${QQ_DEB_URL}"; \
    if [ -z "${url}" ]; then \
        url="$(wget -qO- https://cdn-go.cn/qq-web/im.qq.com_new/latest/rainbow/pcConfig.json \
               | grep -oE '"deb":"[^"]*_amd64_01\.deb"' | head -n1 | cut -d'"' -f4 \
               | sed 's#/QQNTV2/#/QQNT/#')"; \
    fi; \
    echo "resolved QQ deb url: ${url}"; \
    test -n "${url}"; \
    wget -O /tmp/qq.deb "${url}"; \
    apt-get update; \
    apt-get install -y --no-install-recommends /tmp/qq.deb; \
    rm -f /tmp/qq.deb; \
    apt-get clean; rm -rf /var/lib/apt/lists/*; \
    dpkg -s linuxqq >/dev/null

# 默认开启输入法（中文输入是这个 app 的主要卖点之一）。
# KasmVNC 1.18 把网页端 bundle 从 www/dist/main.bundle.js 换成了带 hash 的
# www/assets/ui-<hash>.js，并且压缩成了 initSetting("enable_ime",!1)，所以这里
# 按模式查找文件再改，改完断言，避免像旧的 sed 那样悄悄变成空操作。
# 只改 initSetting，不碰 forceSetting("enable_ime",!1,!1)（那是"关闭输入法"的动作）。
RUN set -eux; \
    f="$(grep -rl 'initSetting("enable_ime",!1)' /usr/share/kasmvnc/www/ | head -n1)"; \
    test -n "${f}"; \
    echo "patching IME default in ${f}"; \
    sed -i 's/initSetting("enable_ime",!1)/initSetting("enable_ime",!0)/g' "${f}"; \
    grep -q 'initSetting("enable_ime",!0)' "${f}"

RUN sed -i 's/kasm_user/lazycat/g' /dockerstartup/vnc_startup.sh
RUN sed -i '5i sudo chown -R lazycat:kasm-user /home/lazycat/' /dockerstartup/kasm_default_profile.sh
RUN cat /dockerstartup/kasm_default_profile.sh
COPY --chown=lazycat:kasm-user kasmvnc.yaml /home/lazycat/.vnc/kasmvnc.yaml
COPY --chown=lazycat:kasm-user desktop/firefox.desktop /home/lazycat/Desktop/
COPY --chown=lazycat:kasm-user desktop/qq.desktop /home/lazycat/Desktop/
COPY --chown=lazycat:kasm-user desktop/telegram.desktop /home/lazycat/Desktop/
COPY --chown=lazycat:kasm-user desktop/wechat.desktop /home/lazycat/Desktop/

COPY --chown=lazycat:kasm-user desktop/qq.desktop /home/lazycat/.config/autostart/
COPY --chown=lazycat:kasm-user desktop/telegram.desktop /home/lazycat/.config/autostart/
COPY --chown=lazycat:kasm-user desktop/wechat.desktop /home/lazycat/.config/autostart/
COPY --chown=lazycat:kasm-user desktop/startup-script.desktop /home/lazycat/.config/autostart/
COPY --chown=lazycat:kasm-user startup-script.sh /home/lazycat/.config/autostart/
COPY --chown=lazycat:kasm-user mount-mappied /home/lazycat/
COPY --chown=lazycat:kasm-user wechat_gdb.py /home/lazycat/Desktop/wechat_gdb.py

RUN chmod +x /home/lazycat/Desktop/*.desktop
RUN chmod +x /home/lazycat/.config/autostart/*.desktop
ENV VNCOPTIONS "-PreferBandwidth -disableBasicAuth -FrameRate=60 -DLP_ClipDelay=0 -sslOnly=0"
ENV VNC_PW lazycat

USER lazycat
