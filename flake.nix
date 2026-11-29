{
  description = "Locked Linux native dependencies for mediax CI and development";

  inputs = {
    # Pin stable NixOS (glibc 2.42) rather than rolling nixos-unstable (glibc 2.43+):
    # glibc 2.43+ versions standard libm symbols (acosf/asinf/atan2f/cosh/sinh) that
    # rustup's host-glibc rustc cannot dlopen when loading proc-macro .so crates on Ubuntu 24.04.
    nixpkgs.url = "https://channels.nixos.org/nixos-26.05/nixexprs.tar.xz";
  };

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system);
    in
    {
      devShells = forAllSystems (system:
        let
          pkgs = import nixpkgs { inherit system; };
          inherit (pkgs) lib;

          rpathLibs = [
            pkgs.libglvnd
            pkgs.mesa
            pkgs.vulkan-loader
          ];

          rpathFlags = pkgsList:
            lib.concatMapStringsSep " " (p: "-rpath ${lib.getLib p}/lib") pkgsList;

          icdArch = if pkgs.stdenv.hostPlatform.isx86_64 then "x86_64" else "aarch64";
          lavapipeIcd = "${lib.getLib pkgs.mesa}/share/vulkan/icd.d/lvp_icd.${icdArch}.json";
        in
        {
          default = pkgs.mkShell {
            nativeBuildInputs = [
              pkgs.pkg-config
              pkgs.nasm
            ];
            buildInputs = [
              pkgs.libglvnd
              pkgs.mesa
              pkgs.vulkan-loader
              pkgs.vulkan-headers
            ];
            MEDIAX_NIX_MESA_LIB = "${lib.getLib pkgs.mesa}";
            VK_DRIVER_FILES = lavapipeIcd;
            VK_ICD_FILENAMES = lavapipeIcd;
            WGPU_BACKEND = "vulkan";
            GALLIUM_OVERRIDE_CPU_CAPS = "avx";
            NIX_LDFLAGS = rpathFlags rpathLibs;
          };
        }
      );
    };
}
