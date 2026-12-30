{
  lib,
  stdenv,
  # ── 更新脚本依赖（passthru.updateScript）──
  writeShellApplication,
  curl,
  git,
  nix,
  stdenvNoCC,
  fetchurl,
  fetchFromGitHub,
  # ── 以下仅 Linux 源码构建使用（darwin 上不求值）──
  rustPlatform,
  fetchPnpmDeps,
  pnpmConfigHook,
  cargo-tauri,
  nodejs_22,
  pnpm_10,
  mold,
  jq,
  perl,
  pkg-config,
  openssl,
  aws-lc,
  makeDesktopItem,
  copyDesktopItems,
  desktop-file-utils,
  imagemagick,
  wrapGAppsHook3,
  webkitgtk_4_1,
  gtk3,
  libappindicator-gtk3,
  libayatana-appindicator,
  librsvg,
  glib,
  glib-networking,
  dbus,
  at-spi2-atk,
  atkmm,
  cairo,
  gdk-pixbuf,
  harfbuzz,
  pango,
  xdotool,
  libx11,
  libxext,
  libxfixes,
}:
if stdenv.hostPlatform.isDarwin
then
  stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "dbx-desktop";
    version = "0.6.86-beta.20261229.1";
    releaseTag = "0.6.86";

    src = fetchurl {
      url = "https://github.com/t8y2/dbx/releases/download/v${finalAttrs.releaseTag}/DBX_${finalAttrs.version}_arm64.app.tar.gz";
      hash = "sha256-ClLTiX4DPFLr+T19tFd/2WA0ccZQMesRN7tDNv0vrjI=";
    };

    sourceRoot = ".";

    installPhase = ''
      runHook preInstall

      mkdir -p "$out/Applications"
      cp -R DBX.app "$out/Applications/"

      runHook postInstall
    '';

    dontFixup = true;

    meta = {
      description = "Open-source database management tool";
      homepage = "https://github.com/t8y2/dbx";
      license = lib.licenses.asl20;
      sourceProvenance = with lib.sourceTypes; [binaryNativeCode];
      platforms = ["aarch64-darwin"];
      mainProgram = "dbx";
    };
  })
else
  rustPlatform.buildRustPackage (finalAttrs: {
    pname = "dbx-desktop";
    version = "0.6.86-beta.20261229.1";

    src = fetchFromGitHub {
      owner = "t8y2";
      repo = "dbx";
      rev = "9969a1d3c8dc77cd998a944e8b902832c2fd2c60";
      hash = "sha256-Ece8gZOSx+RkP/PcP3m9my9XBZvH2Z7+GvpukZK7hjo=";
    };

    pnpmDeps = fetchPnpmDeps {
      inherit (finalAttrs) pname version src;
      pnpm = pnpm_10;
      fetcherVersion = 4;
      hash = "sha256-PdBU+0nsuKtQN2WLoMlAvhlzSsVg7sLUUnybdIpIjco=";
    };

    useFetchCargoVendor = true;
    cargoHash = "sha256-mVl04u3n05SiLFp1ilgZ0Hb3/sfXS2fY3WtplqdBzVw=";

    nativeBuildInputs = [
      nodejs_22
      pnpm_10
      pnpmConfigHook # 从 pnpmDeps 离线安装 node_modules
      cargo-tauri # tauri build 负责嵌入前端资源
      jq # preConfigure 删除 packageManager 字段
      perl
      pkg-config
      mold # 比默认 bfd 快数倍的链接器（见下方 RUSTFLAGS）
      copyDesktopItems
      desktop-file-utils
      imagemagick # 生成各尺寸 hicolor 图标
      wrapGAppsHook3
    ];

    buildInputs = [
      openssl
      aws-lc
      webkitgtk_4_1
      gtk3
      libappindicator-gtk3
      libayatana-appindicator # libayatana-appindicator3.so.1（运行时 dlopen）
      librsvg
      glib
      glib-networking
      dbus
      at-spi2-atk
      atkmm
      cairo
      gdk-pixbuf
      harfbuzz
      pango
      xdotool
      libx11
      libxext
      libxfixes
    ];

    env = {
      TAURI_SKIP_DEVSERVER_CHECK = "true";
      CARGO_PROFILE_RELEASE_LTO = "thin";
      CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
    };

    RUSTFLAGS = [
      "-C"
      "link-arg=-fuse-ld=mold"
    ];

    PKG_CONFIG_PATH = lib.makeSearchPath "lib/pkgconfig" [
      openssl.dev
      aws-lc.dev
      webkitgtk_4_1.dev
      gtk3.dev
      glib.dev
      cairo.dev
      gdk-pixbuf.dev
      harfbuzz.dev
      pango.dev
      at-spi2-atk.dev
    ];

    desktopItem = makeDesktopItem {
      name = "dbx";
      type = "Application";
      exec = "dbx %u";
      icon = "dbx";
      desktopName = "DBX";
      genericName = "Database Management Tool";
      comment = "Open-source database management tool for 100+ databases";
      categories = [
        "Development"
        "Database"
      ];
      keywords = [
        "database"
        "sql"
        "client"
        "mysql"
        "postgresql"
        "mongodb"
        "redis"
      ];
      startupWMClass = "DBX";
      terminal = false;
      mimeTypes = [
        "application/sql"
        "x-scheme-handler/dbx"
      ];
    };

    preConfigure = ''
      export HOME=$TMPDIR
      if [ -f package.json ]; then
        jq 'del(.packageManager)' package.json > package.json.tmp \
          && mv package.json.tmp package.json
      fi
    '';

    buildPhase = ''
      runHook preBuild

      cargo tauri build --no-bundle

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin
      cp target/release/dbx $out/bin/dbx

      if [ -d src-tauri/icons ]; then
        for size in 32 128; do
          if [ -f "src-tauri/icons/''${size}x''${size}.png" ]; then
            mkdir -p "$out/share/icons/hicolor/''${size}x''${size}/apps"
            cp "src-tauri/icons/''${size}x''${size}.png" \
              "$out/share/icons/hicolor/''${size}x''${size}/apps/dbx.png"
          fi
        done

        if [ -f "src-tauri/icons/128x128@2x.png" ]; then
          mkdir -p "$out/share/icons/hicolor/256x256/apps"
          cp "src-tauri/icons/128x128@2x.png" \
            "$out/share/icons/hicolor/256x256/apps/dbx.png"
        fi

        for size in 16 48 64; do
          mkdir -p "$out/share/icons/hicolor/''${size}x''${size}/apps"
          if [ "$size" -le 32 ] && [ -f "src-tauri/icons/32x32.png" ]; then
            src="src-tauri/icons/32x32.png"
          elif [ -f "src-tauri/icons/128x128.png" ]; then
            src="src-tauri/icons/128x128.png"
          else
            continue
          fi
          magick "$src" -resize "''${size}x''${size}" \
            "$out/share/icons/hicolor/''${size}x''${size}/apps/dbx.png"
        done

        if [ -f "src-tauri/icons/icon.png" ]; then
          mkdir -p "$out/share/icons/hicolor/512x512/apps"
          cp "src-tauri/icons/icon.png" \
            "$out/share/icons/hicolor/512x512/apps/dbx.png"
        fi
      fi

      mkdir -p $out/share/applications
      cp ${finalAttrs.desktopItem}/share/applications/dbx.desktop \
        $out/share/applications/dbx.desktop
      desktop-file-validate $out/share/applications/dbx.desktop

      runHook postInstall
    '';

    preFixup = ''
      gappsWrapperArgs+=(
        --prefix LD_LIBRARY_PATH : "${
        lib.makeLibraryPath [
          libappindicator-gtk3
          libayatana-appindicator
        ]
      }"
      )
    '';

    doCheck = false;

    passthru.updateScript = writeShellApplication {
      name = "update-dbx-desktop";
      runtimeInputs = [
        curl
        jq
        git
        nix
        perl
      ];
      text = builtins.readFile ./update.sh;
    };

    meta = {
      description = "Open-source database management tool (Tauri 2)";
      homepage = "https://github.com/t8y2/dbx";
      license = lib.licenses.asl20;
      platforms = lib.platforms.linux;
      mainProgram = "dbx";
    };
  })
