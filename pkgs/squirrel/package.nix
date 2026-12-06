{
  lib,
  stdenvNoCC,
  fetchurl,
  xar,
  cpio,
  gzip,
  writeShellApplication,
  nix-update,
  git,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "squirrel";
  version = "1.1.2";

  src = fetchurl {
    url = "https://github.com/rime/squirrel/releases/download/${finalAttrs.version}/Squirrel-${finalAttrs.version}.pkg";
    hash = "sha256-YUdGATISk3Yj1burmQHpxD0eyTeqMjB9a2CSoF4wgoc=";
  };

  nativeBuildInputs = [
    xar
    cpio
    gzip
  ];

  unpackPhase = ''
    runHook preUnpack

    xar -xf "$src"
    gzip -dc Payload | cpio -idm

    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/Library/Input Methods"
    cp -R Squirrel.app "$out/Library/Input Methods/"

    # The signature shipped in the 1.1.2 pkg is invalid after extraction, so
    # macOS refuses to register Squirrel as an input source. Re-sign the whole
    # bundle locally and fail the build if the resulting bundle is not valid.
    /usr/bin/codesign \
      --force \
      --deep \
      --sign - \
      "$out/Library/Input Methods/Squirrel.app"
    /usr/bin/codesign \
      --verify \
      --deep \
      --strict \
      "$out/Library/Input Methods/Squirrel.app"

    runHook postInstall
  '';

  # Preserve the valid ad-hoc signature produced above.
  dontFixup = true;

  passthru.updateScript =
    import ../../lib/mkUpdateScript.nix
    {
      inherit writeShellApplication nix-update git lib;
    }
    {
      name = "update-squirrel";
      attr = "squirrel";
    };

  meta = {
    description = "Rime input method for macOS";
    homepage = "https://github.com/rime/squirrel";
    license = lib.licenses.gpl3Only;
    sourceProvenance = with lib.sourceTypes; [binaryNativeCode];
    # installPhase 依赖 /usr/bin/codesign，只有 darwin 能构建；
    # flake 的 packages 输出只在这个系统里包含它，update-pkgs.yml 的 darwin
    # 腿因此负责更新它（nix-update 用 builtins.currentSystem 查属性）。
    platforms = lib.platforms.darwin;
  };
})
