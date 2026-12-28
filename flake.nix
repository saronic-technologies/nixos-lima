{
  inputs = {
    nixpkgs.url = "https://flakehub.com/f/DeterminateSystems/nixpkgs-26.11-chilled/0.1.*";
    determinate = {
      url = "https://flakehub.com/f/DeterminateSystems/determinate/=3.26.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      determinate,
      ...
    }:
    let
      system = "aarch64-linux";

      lib = nixpkgs.lib;
      pkgs = nixpkgs.legacyPackages.${system};

      mkNixosConfig =
        extraModules:
        lib.nixosSystem {
          inherit system;
          modules = extraModules ++ [
            self.nixosModules.lima
            { services.lima.enable = true; }
            ./image.nix
          ];
        };

      mkImage =
        nixosConfig:
        import "${nixpkgs}/nixos/lib/make-disk-image.nix" {
          inherit pkgs lib;
          config = nixosConfig.config;
          format = "qcow2-compressed";
          partitionTableType = "efi";
          copyChannel = false;
        };

      lint = pkgs.writeShellApplication {
        name = "lint";
        runtimeInputs = [
          pkgs.actionlint
          pkgs.gitMinimal
          pkgs.nixfmt-tree
          pkgs.shellcheck
          pkgs.yamllint
        ];
        text = ''
          cd "$(git rev-parse --show-toplevel)"

          echo "==> whitespace errors and conflict markers in staged changes"
          git diff --cached --check

          echo "==> nix formatting"
          treefmt --ci

          echo "==> yamllint"
          yamllint --strict .

          echo "==> actionlint"
          actionlint
        '';
      };
    in
    {
      nixosModules.lima = ./lima.nix;

      nixosConfigurations = {
        nixos = mkNixosConfig [ ];
        nixos-determinate = mkNixosConfig [ determinate.nixosModules.default ];
      };

      packages.${system} = {
        nixos-image = mkImage self.nixosConfigurations.nixos;
        nixos-determinate-image = mkImage self.nixosConfigurations.nixos-determinate;
        inherit lint;
      };

      devShells.${system}.default = pkgs.mkShellNoCC {
        packages = [
          lint
          (pkgs.writeShellApplication {
            name = "apply-nix-config";
            text = ''
              usage() {
                printf '%s\n' \
                  'Usage: apply-nix-config [--determinate]' \
                  "" \
                  '  --determinate  Use Determinate Nix configuration' \
                  '  -h, --help     Print this help message'
              }

              variant="nixos"
              while [[ $# -gt 0 ]]; do
                case "$1" in
                  --determinate) variant="nixos-determinate"; shift ;;
                  --help|-h)     usage; exit 0 ;;
                  *) printf 'unknown option: %s\n' "$1" >&2; usage >&2; exit 1 ;;
                esac
              done

              # `boot`, not `switch`: a switch unmounts the directories Lima shares
              # from the host, which fails when the flake is on one of them, and the
              # VM has to be restarted to get them back either way.
              sudo nixos-rebuild boot --flake ".#''${variant}"

              vm_name=$(sudo sed -n 's/^LIMA_CIDATA_NAME=//p' /mnt/lima-cidata/lima.env 2>/dev/null | tr -d '"\r')
              printf '\n%s\n\n  %s\n' \
                'The configuration takes effect when the VM restarts. On the host, run:' \
                "limactl restart ''${vm_name:-<vm-name>}"
            '';
          })
        ];
      };

      formatter.${system} = pkgs.nixfmt-tree;
    };
}
