# nixos-lima

A Nix flake that builds NixOS VM images for [Lima](https://lima-vm.io) and provides a NixOS module for Lima boot-time support. The module configures the VM at first boot using Lima userdata and runs `lima-guestagent` as a systemd service.

## Requirements

This VM is specifically configured for Apple Silicon Macs.

## Installation

1. Install Lima (via Homebrew, Nix, or the [Lima docs](https://lima-vm.io/docs/installation/))
2. Install Rosetta 2, which the VM uses to run x86_64 Linux binaries:

```bash
softwareupdate --install-rosetta --agree-to-license
```

3. Start the VM:

```bash
limactl create --name nixos https://raw.githubusercontent.com/saronic-technologies/nixos-lima/main/lima.yaml
limactl start nixos
```

`limactl create` opens an editor to review and customize the config before the VM is created. The defaults are 4 CPUs, 8GiB of memory and a 128GiB disk; you can override them inline:

```bash
limactl create --name nixos --cpus 8 --memory 16 --disk 256 https://raw.githubusercontent.com/saronic-technologies/nixos-lima/main/lima.yaml
```

4. Open a shell in the VM:

```bash
limactl shell nixos
```

## Modifying the Config

Three files control the VM:

- **`image.nix`** — Base NixOS configuration: packages, boot, filesystems, Nix daemon settings
- **`lima.nix`** — Lima module: user creation, SSH keys, mounts, and `lima-guestagent`
- **`lima.yaml`** — Lima VM settings: CPU, memory, disk size, host mounts, port forwarding

If you already have a running VM, use `nixos-rebuild` to apply changes — no need to rebuild the image. Build a new image when you need a fresh VM from scratch or want to distribute an updated image.

## Rebuilding

### Apply config changes to a running VM

Changes are applied with `nixos-rebuild`, run from inside the VM with the repo directory accessible. Pick the configuration that matches your VM:

```bash
sudo nixos-rebuild switch --flake .#nixos              # standard NixOS config
sudo nixos-rebuild switch --flake .#nixos-determinate  # Determinate Nix config
```

The default dev shell also provides `apply-nix-config`, a small helper that runs the same `nixos-rebuild` commands for you. Use whichever you prefer:

```bash
nix develop --command apply-nix-config                # standard NixOS config
nix develop --command apply-nix-config --determinate  # Determinate Nix config
```

Restart the VM after rebuilding to re-run `lima-init` and restore shared mounts:

```bash
limactl restart nixos
```

### Build a new image

Building requires a Linux host or builder. The running VM itself can build images if the repo is mounted from the host.

```bash
nix build .#packages.aarch64-linux.nixos-image               # standard image
nix build .#packages.aarch64-linux.nixos-determinate-image   # Determinate Nix image
```

The image is written to `./result/nixos.qcow2`. To print its sha512 hash, run `sha512sum result/nixos.qcow2`. To use a locally built image, update the `images:` section of `lima.yaml` to point to `./result/nixos.qcow2`, then recreate the VM:

```bash
limactl delete nixos
limactl start --name nixos lima.yaml
```

## Releasing

Releases are cut by pushing a `vMAJOR.MINOR.PATCH` tag on the tip of `main`:

```bash
git switch main && git pull
git tag v1.2.3
git push origin v1.2.3
```

The [release workflow](.github/workflows/release.yml) then:

1. Builds the aarch64 Determinate Nix image.
2. Uploads it to a draft GitHub release.
3. Opens a pull request that points `lima.yaml` at the new image URL and sha512 digest and runs the PR checks on it.
4. Waits up to an hour for someone to approve that pull request, then squash-merges it into `main`.
5. Moves the tag onto that merge commit, so the tag includes the matching `lima.yaml`.
6. Publishes the release.

**Each release needs one manual step:** approve the `release/<tag>` pull request when the workflow opens it (the run's summary links to it). If nobody approves within the hour the run fails; approve the pull request and re-run the failed job.

The tag must point at the current tip of `main`; the workflow fails otherwise, and also if `main` moves while it is running. In that case close the `release/<tag>` pull request if one was opened, delete the tag, re-tag the new tip, and push again. If a later step fails for another reason, re-run the workflow.

The workflow relies on these repository settings:

- **Settings → Actions → General → "Allow GitHub Actions to create and approve pull requests"** must be on.
- If `main` has required status checks, require only the `required` check from the [PR checks workflow](.github/workflows/check.yml).

## Pre-commit checks

A pre-commit hook runs the cheap checks before each commit: Nix formatting, `yamllint`, `actionlint` for the workflows, and whitespace errors or conflict markers in the staged changes. Enable it once per clone:

```bash
git config core.hooksPath .githooks
```

The checks need the flake's aarch64-linux tools, so the hook only does anything inside the VM; elsewhere it prints a notice and lets the commit through. To run the same checks by hand, use `nix run .#lint`. If the formatter rewrites a file, stage it again and re-commit.

## Pull request checks

Every pull request into `main` runs the [PR checks workflow](.github/workflows/check.yml):

- **Lint**: `nix run .#lint` (the same checks as the pre-commit hook) and `nix flake check`.
- **Build and boot**: builds the aarch64 Determinate Nix image, boots it under Lima with QEMU, and runs a short smoke test. This only runs when a `.nix` file, `flake.lock`, or the checks workflow itself changed.

## Dependency updates

Three automations keep dependencies current. Each one opens or updates a pull request that needs the usual review:

- **GitHub Actions versions**: [Dependabot](.github/dependabot.yml) opens one grouped pull request a month.
- **`flake.lock`**: the [flake update workflow](.github/workflows/update-flake.yml) runs `nix flake update` on the first of each month. It can also be started by hand from the Actions tab.
- **Determinate Nix version**: the version is pinned in `flake.nix` and in the `determinate-nix-action` step of each workflow. When a pull request changes the action version, the [sync workflow](.github/workflows/sync-determinate.yml) pushes a commit to that pull request that pins the flake input to the same version, so the image build is tested against it.
