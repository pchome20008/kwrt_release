#!/usr/bin/env bash

get_feeds_path() {
    local feeds_path="$BUILD_DIR/$FEEDS_CONF"
    if [[ -f "$BUILD_DIR/feeds.conf" ]]; then
        feeds_path="$BUILD_DIR/feeds.conf"
    fi
    printf '%s\n' "$feeds_path"
}

append_feed_if_missing() {
    local feeds_path="$1"
    local match_pattern="$2"
    local feed_entry="$3"

    if ! grep -q "$match_pattern" "$feeds_path"; then
        [ -z "$(tail -c 1 "$feeds_path")" ] || echo "" >>"$feeds_path"
        echo "$feed_entry" >>"$feeds_path"
    fi
}

update_feeds() {
    local FEEDS_PATH
    FEEDS_PATH=$(get_feeds_path)

    sed -i '/^#/d' "$FEEDS_PATH"
    sed -i '/packages_ext/d' "$FEEDS_PATH"
    sed -i '/video/d' "$FEEDS_PATH"
    sed -i '/[[:space:]]small8[[:space:]]/d' "$FEEDS_PATH"
    sed -i '/[[:space:]]custom_feed[[:space:]]/d' "$FEEDS_PATH"

    append_feed_if_missing "$FEEDS_PATH" "openwrt_bandix" "src-git openwrt_bandix https://github.com/timsaya/openwrt-bandix.git;main"
    append_feed_if_missing "$FEEDS_PATH" "luci_app_bandix" "src-git luci_app_bandix https://github.com/timsaya/luci-app-bandix.git;main"
    append_feed_if_missing "$FEEDS_PATH" "src-git istore " "src-git istore https://github.com/linkease/istore;main"

    if [ ! -f "$BUILD_DIR/include/bpf.mk" ]; then
        touch "$BUILD_DIR/include/bpf.mk"
    fi

    network_retry ./scripts/feeds update -a || return 1

    # 移除旧版 Argon 配置插件，避免与 Argon v3 主题产生同名语言包冲突
    local old_argon_config="$BUILD_DIR/feeds/luci/applications/luci-app-argon-config"
    
    if [ -d "$old_argon_config" ]; then
        rm -rf "$old_argon_config"
        echo "已移除旧版 luci-app-argon-config"
    fi

    # 下载 Argon 官方主题源码
    local argon_path="$BUILD_DIR/package/luci-theme-argon"

    rm -rf "$argon_path"

    network_retry git clone --depth 1 --branch master \
        https://github.com/jerrykuku/luci-theme-argon.git \
        "$argon_path" || return 1

    if [ ! -f "$argon_path/Makefile" ]; then
        echo "错误：Argon 主题源码下载失败或 Makefile 不存在。" >&2
        return 1
    fi

    echo "Argon 主题源码准备完成。"
}

install_feeds() {
    network_retry ./scripts/feeds update -i
    ./scripts/feeds install -a -f
    ./scripts/feeds install -d y -p istore luci-app-store
    ./scripts/feeds install -f luci-theme-vantage luci-app-vantage
}
