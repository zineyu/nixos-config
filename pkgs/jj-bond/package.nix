{
  lib,
  pkgs,
  rustPlatform,
  fetchFromGitHub,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "jj-bond";
  version = "0.1.11";

  src = fetchFromGitHub {
    owner = "TD-Sky";
    repo = "jj-bond";
    rev = "v${finalAttrs.version}";
    hash = "sha256-wzrI8WDWqF3Ij26mZMK0X+ef5I0uJfqyf8WQz+qh4rc=";
  };

  cargoHash = "sha256-FjyorHZi5V9dVGgE99V0w+lZWEQfH3mfTiVm6nOn0Ho=";

  passthru.updateScript = import ../../lib/mkUpdateScript.nix pkgs {
    attr = "jj-bond";
    verifyCargoVendor = true;
  };

  meta = {
    description = "Jujutsu TUI";
    homepage = "https://github.com/TD-Sky/jj-bond";
    license = lib.licenses.mit;
    mainProgram = "jb";
  };
})
