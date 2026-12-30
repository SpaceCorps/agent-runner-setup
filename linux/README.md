# Ubuntu Server instead of Windows

For a box that only runs jobs: Linux uses well under 1 GB of RAM and needs no virtual machine.

**Installing erases Windows and everything on the drive.**

## Before you wipe

Check that Windows is activated and whether its key is in the firmware. With a firmware (`OEM:DM`) key, a later
reinstall of the same edition activates by itself.

```powershell
Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f'" | Select-Object Name, LicenseStatus, ProductKeyChannel
```

`LicenseStatus` 1 means activated. Copy off any files you want to keep.

## 1. Make the USB stick

Download the Ubuntu Server ISO from <https://ubuntu.com/download/server> and compare its SHA-256 with the published one.
Then, in an administrator PowerShell, find the stick's disk number and write the ISO. **This erases the stick.**

```powershell
Get-Disk | Where-Object BusType -eq USB
```

```powershell
powershell -ExecutionPolicy Bypass -File .\linux\write-usb.ps1 -Iso C:\path\to\ubuntu-live-server-amd64.iso -DiskNumber 1
```

Rufus or balenaEtcher do the same job.

## 2. BIOS

Set the graphics memory and power settings from [docs/bios.md](../docs/bios.md), then start from the stick
(**Boot Override** on the Save & Exit tab).

## 3. Install

- A wired network gets an address by itself.
- Storage: **Use an entire disk**, and pick the internal drive, not the stick.
  **Untick "Set up this disk as an LVM group"**, or the system gets only 100 GB.
- Tick **Install OpenSSH server**.
- Skip the featured snaps. Remove the stick and reboot.

## 4. Sign in with a key

On your own computer, in PowerShell, make a key for the box and add it. Use the user name and address of the box. The
second command asks for the password of the box, once.

```powershell
ssh-keygen -t ed25519 -f $HOME\.ssh\id_ed25519_box
```

```powershell
Get-Content $HOME\.ssh\id_ed25519_box.pub | ssh user@address "umask 077; mkdir -p ~/.ssh; tr -d '\r' >> ~/.ssh/authorized_keys"
```

Then add this to `~/.ssh/config`, so that `ssh box` is enough:

```
Host box
  HostName address
  User user
  IdentityFile ~/.ssh/id_ed25519_box
  IdentitiesOnly yes
```

Reserve the address for the box in your router's DHCP settings, or it can change one day.

## 5. Set up

On the box (`ssh box`):

```bash
curl -fsSLO https://raw.githubusercontent.com/SpaceCorps/windows-node-setup/main/linux/setup.sh
sudo bash setup.sh
sudo reboot
```

[setup.sh](setup.sh) turns off automatic updates and sleep, stops unplugged network ports from delaying each start by two
minutes, and installs SSH, Docker, Git, the GitHub CLI, `jq` and Rust's `rustup`. Read it before you run it.

**Optional: `sudo` without a password**, for example to let a coding agent look after the box. Whoever can sign in as this
user, or has the key, then controls the whole box. (Members of the `docker` group nearly do already.)

```bash
echo "$USER ALL=(ALL) NOPASSWD: ALL" | sudo tee /etc/sudoers.d/$USER-nopasswd
sudo chmod 440 /etc/sudoers.d/$USER-nopasswd && sudo visudo -c
```

Delete that file to undo it.

## 6. Open Runner (optional)

[Open Runner](https://github.com/SpaceCorps/open-runner) runs builds and tests on the box, in containers with limits. On the box:

```bash
gh auth login --hostname github.com --git-protocol https --web && gh auth setup-git
rustup default stable
git clone https://github.com/SpaceCorps/open-runner && cd open-runner
cargo install --locked --path .
echo 'export PATH="$HOME/.cargo/bin:$PATH"' >> ~/.profile && . ~/.profile
open-runner --host local check
open-runner --host local budget 24G    # memory for all jobs together; this is for a box with 32 GB
```

The GitHub sign-in stays on the box and reaches every repository your account can, so don't share the box.

Clone on the box itself. A copy made by Git on Windows can get Windows line endings, and then every command fails with
`: not found`.

### Its web page

Choose a login, then keep the page running with [open-runner.service](open-runner.service):

```bash
open-runner set-login yourname
mkdir -p ~/.config/systemd/user
curl -fsSL https://raw.githubusercontent.com/SpaceCorps/windows-node-setup/main/linux/open-runner.service -o ~/.config/systemd/user/open-runner.service
systemctl --user daemon-reload
systemctl --user enable --now open-runner
```

Open `http://address:7878/` from a computer on the same network. **Whoever signs in can run any command on the box**, and
the page is not encrypted: use a password that you use nowhere else, and never open this port to the internet.

### GitHub Actions on the page (optional)

List the repositories in `~/.config/open-runner/config.toml`:

```toml
actions = ["owner/app"]
```

Create a [fine-grained token](https://github.com/settings/personal-access-tokens/new) for them with **Actions: read-only**,
and paste it into a file that only you can read:

```bash
install -m 600 /dev/null ~/.config/open-runner/github-token
nano ~/.config/open-runner/github-token
systemctl --user restart open-runner
```

## 7. Check

Reboot. The web page should open without anyone signing in to the box first. Then, on the box:

```bash
systemd-analyze                              # about half a minute, not over two
systemctl --failed                           # nothing
systemctl is-active docker ssh
systemctl --user is-active open-runner
open-runner --host local run -- echo works
```

## GitHub Actions runners (optional)

[github-runners.md](github-runners.md): runners that open while the box has room, their job hooks, the packages jobs needed,
Chrome for tests, and a fixed address.

## Desktop over Chrome Remote Desktop (optional)

A server has no desktop. If you want one, install a light desktop such as Xfce and Google's Chrome Remote Desktop
package, then follow <https://remotedesktop.google.com/headless>. It costs some RAM, and can be added at any time.
