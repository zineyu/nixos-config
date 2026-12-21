{
  lib,
  pkgs,
  stdenvNoCC,
  fetchFromGitHub,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "rime-flypy";
  version = "20251211";

  src = fetchFromGitHub {
    owner = "cubercsl";
    repo = "rime-flypy";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Lw54pNXUzsVv9OFp7c5Bf+pCCA0DWTslSTrN/raX9CM=";
  };

  dontBuild = true;
  installPhase = ''
    runHook preInstall

    install -Dm644 flypy*.yaml -t $out/share/rime-data
    install -Dm644 flypy/*.yaml -t $out/share/rime-data/flypy
    install -Dm644 lua/*.lua -t $out/share/rime-data/lua

    runHook postInstall
  '';

  passthru.updateScript = import ../../lib/mkUpdateScript.nix pkgs {
    attr = "rime-flypy";
  };

  meta = {
    description = "小鹤音形 Rime 挂接 (flypy schema for Rime)";
    homepage = "https://github.com/cubercsl/rime-flypy";
    platforms = lib.platforms.all;
  };
})
