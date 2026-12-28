# nixos-lima

Nix flake that builds NixOS VM images for [Lima](https://lima-vm.io) on Apple Silicon Macs, plus a NixOS module for Lima boot-time support. Everything targets `aarch64-linux` only.

## Layout

- `flake.nix` — outputs: `nixosModules.lima`, `nixosConfigurations.{nixos,nixos-determinate}`, image packages, `lint`, dev shell
- `image.nix` — base NixOS config: boot, filesystems, Nix settings, Rosetta, packages
- `lima.nix` — `services.lima` module: `lima-init` (user, SSH keys, mounts, and provisioning from Lima cidata) and `lima-guestagent` systemd services
- `lima.yaml` — Lima template; in the repo it points at `./nixos.qcow2`, a locally built image copied out of `result/`, and the release workflow generates a copy pointing at the release image
- `.github/workflows/` — CI (see below)
- `.githooks/pre-commit` — runs `nix run .#lint`; enable with `git config core.hooksPath .githooks`

## Commands

The flake has no Darwin outputs, so run these inside the VM (or on another aarch64-linux host).

```bash
nix run .#lint                                              # nixfmt (treefmt), yamllint, actionlint, whitespace check
nix fmt                                                     # format Nix files
nix flake check --no-update-lock-file                       # evaluate all outputs
nix build .#packages.aarch64-linux.nixos-image              # standard image -> result/nixos.qcow2
nix build .#packages.aarch64-linux.nixos-determinate-image  # Determinate Nix image (the one CI builds and releases)
nix develop --command apply-nix-config [--determinate]      # nixos-rebuild boot; active after `limactl restart`
```

## CI

- `check.yml` — on PRs: lint and flake check; builds, boots, and smoke-tests the image only when `.nix`, `flake.lock`, `lima.yaml`, or the workflow itself changed. `required` is the single required check.
- `release.yml` — pushing a `vX.Y.Z` tag on a `main` commit builds the Determinate image and publishes it with a generated `lima.yaml`.
- `sync-determinate.yml` — on PRs touching workflows: pins the `determinate` flake input to the `determinate-nix-action` version, and updates all flake inputs on Dependabot's monthly PR.
- `update-flake.yml` — manual fallback to update `flake.lock`.

## Conventions

- Conventional commits: `feat(ci): …`, `fix(nix): …`, `chore(deps): …`.
- GitHub Actions are pinned by commit SHA with a trailing `# vX.Y.Z` comment; `sync-determinate.yml` parses that comment, so keep the format.
- The `determinate-nix-action` version must be the same in every workflow and match the `determinate` input in `flake.nix`.
- The CI arm runners have no KVM or Rosetta share; `image.nix` marks the Rosetta mount `nofail` for that reason.
- `README.md` is user-facing only; keep maintainer notes out of it.
