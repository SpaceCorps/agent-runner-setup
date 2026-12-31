# How to set up a runner for agents and GitHub Actions

Takes a new machine from bare metal to:

- **a)** a place where coding agents (and you) run builds and tests, through [Open Runner](https://github.com/SpaceCorps/open-runner), and
- **b)** optionally, a host for [GitHub Actions runners](linux/github-runners.md).

Open Runner has one **coordinator** (queue and web page, itself also runs jobs) and any number of **workers**. A worker
needs only Linux, Docker and SSH. After the machine is set up (steps 1 to 6), take **path A** to add a worker to an
instance that already runs, or **path B** to set up the first machine of a new one.

A coding agent carrying this out should read [AGENTS.md](AGENTS.md) first.

## What has been tested

The base setup and the GitHub runner layout were recorded from a working box, `mm1` (Minisforum MS-A2, 32 threads,
32 GB, Ubuntu Server 26.04). **No second machine has been set up with this guide.** Path A comes from reading Open
Runner 0.2.2's code and has never been run. The commands in path B and in the GitHub runner guide were put together
from what is on `mm1`, not replayed on a clean machine. Expect to fix details, and fix them here.

## What you need

- An x86_64 PC that may be erased, wired to your network. (Other architectures are not covered.)
- A USB stick, and another computer to make it and to sign in from.
- For path A: SSH access to the coordinator. For GitHub runners: admin rights in the GitHub organisation.

## What only you can do

| Task | Step |
| --- | --- |
| BIOS settings, booting from the stick, the Ubuntu installer, choosing the password | 1 to 3 |
| Typing that password for the first key sign-in and for `sudo` | 4, 5 |
| Reserving the address in your router | 6 |
| Choosing the web page's login | B4 |
| Signing in to GitHub in the browser; creating tokens and keys there | B1, B6, runners |
| Saying yes to changes on a coordinator that others already use | A2, A3 |

In the commands, `<address>` is the machine's address, `<user>` your user on it, and `mm2` the new machine's name.

## Set up the machine

### 1. Make the USB stick

**Installing erases everything on the drive.** Copy off what you want to keep. If the PC has Windows, this shows whether
it is activated (`LicenseStatus` 1) and by which key channel; with `OEM:DM` a later reinstall activates by itself:

```powershell
Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f'" | Select-Object Name, LicenseStatus, ProductKeyChannel
```

Download the Ubuntu Server ISO from <https://ubuntu.com/download/server> and compare its SHA-256 with the published one.
On Windows, in an administrator PowerShell, in a copy of this repository. **This erases the stick.**

```powershell
Get-Disk | Where-Object BusType -eq USB
powershell -ExecutionPolicy Bypass -File .\linux\write-usb.ps1 -Iso C:\path\to\ubuntu-live-server-amd64.iso -DiskNumber <number>
```

Check: the script ends with `Done: the stick matches the ISO.` On other systems use balenaEtcher or Rufus.

### 2. BIOS

Set graphics memory and power-on after a power cut ([docs/bios.md](docs/bios.md)), then start from the stick
(**Boot Override** on the Save & Exit tab).

### 3. Install Ubuntu Server

- A wired network gets an address by itself.
- Name the machine (`mm2`) and your user.
- Storage: **Use an entire disk**, the internal drive, not the stick. **Untick "Set up this disk as an LVM group"**.
  Left ticked, the system gets only 100 GB ([Grow the disk](#grow-the-disk) fixes that later).
- Tick **Install OpenSSH server**. Skip the featured snaps. Remove the stick and reboot.

Check: the machine shows a login prompt. `ip -4 addr` there shows `<address>`.

### 4. Sign in with a key

On your own computer (PowerShell):

```powershell
ssh-keygen -t ed25519 -f $HOME\.ssh\id_ed25519_box
Get-Content $HOME\.ssh\id_ed25519_box.pub | ssh <user>@<address> "umask 077; mkdir -p ~/.ssh; tr -d '\r' >> ~/.ssh/authorized_keys"
```

On macOS or Linux: `ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_box`, then
`ssh-copy-id -i ~/.ssh/id_ed25519_box.pub <user>@<address>`. Add to `~/.ssh/config`:

```
Host mm2
  HostName <address>
  User <user>
  IdentityFile ~/.ssh/id_ed25519_box
  IdentitiesOnly yes
```

Check: `ssh mm2 hostname` prints the name without asking for the box's password.

**Password sign-in over SSH stays on** after this, and no firewall is turned on. Never forward port 22 from your router.
Optional, once the check above passes, to accept keys only (on the box, `ssh mm2`):

```bash
printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\n' | sudo tee /etc/ssh/sshd_config.d/00-keys-only.conf
sudo sshd -t && sudo systemctl restart ssh
sudo sshd -T | grep -E '^(passwordauthentication|kbdinteractiveauthentication) '    # both say no
```

Keep that session open until a second `ssh mm2 hostname` works. A further computer's key then has to be added from one
that already signs in.

### 5. Run the setup script

On the box (`ssh mm2`). Read [linux/setup.sh](linux/setup.sh) first.

```bash
git clone https://github.com/SpaceCorps/agent-runner-setup
sudo bash agent-runner-setup/linux/setup.sh
sudo reboot
```

It turns off automatic updates (**security patches then wait for you**) and sleep, stops unplugged network ports from
delaying each start, installs SSH, Docker, Git, the GitHub CLI, `jq` and `rustup`, adds you to the `docker` group (**as
good as root**: anything running as your user can take over the box) and the `render` group, and lets your services run
without a sign-in. Running it again is safe. Docker is Ubuntu's `docker.io` with default settings;
no firewall is turned on.

Check, after signing in again:

```bash
systemd-analyze                      # about half a minute, not over two
systemctl --failed                   # nothing
systemctl is-active docker ssh       # active, active
docker info >/dev/null && echo ok    # without sudo
df -h /                              # about the size of the drive
```

#### Grow the disk

Only if `/` is about 100 GB:

```bash
sudo lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
```

#### Optional: `sudo` without a password

For example to let a coding agent look after the box. Whoever signs in as this user then controls the whole box.

```bash
echo "$USER ALL=(ALL) NOPASSWD: ALL" | sudo tee /etc/sudoers.d/$USER-nopasswd
sudo chmod 440 /etc/sudoers.d/$USER-nopasswd && sudo visudo -c
```

Delete that file to undo it.

### 6. Fix the address

Reserve the address in the router's DHCP settings. To also set it on the box, copy
[linux/90-fixed-address.yaml](linux/90-fixed-address.yaml) and fill in the copy, not the file in this repository
(`ip route` shows the interface and router):

```bash
sudo install -m 600 ~/agent-runner-setup/linux/90-fixed-address.yaml /etc/netplan/90-fixed-address.yaml
sudoedit /etc/netplan/90-fixed-address.yaml
sudo netplan try          # press Enter to keep it; otherwise it is undone after two minutes
```

The installer's own netplan file stays. Check: `ip -4 addr` shows `<address>`, also after a reboot.

## Path A: join an existing instance

The new machine becomes a worker. It needs **no Open Runner install and no web page**: the coordinator sends its scripts
with each job. Clients keep talking to the coordinator. Open Runner never needs `sudo` on a worker, but the `docker`
group is as good as root, and a worker receives jobs' source and environment: use a trusted, dedicated machine.

### A1. A user for the jobs (on the new machine)

```bash
sudo useradd --create-home --shell /bin/bash openrunner
sudo usermod -aG docker openrunner
sudo install -d -m 700 -o openrunner -g openrunner /home/openrunner/.ssh
sudo loginctl enable-linger openrunner     # precaution, so jobs survive sign-outs
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub   # write down the fingerprint for A2
```

Check: `sudo -u openrunner docker info >/dev/null && echo ok`.

### A2. Let the coordinator sign in

On the **coordinator**, as the user that runs Open Runner. Make a key only if it has none; no passphrase, as Open Runner
signs in unattended:

```bash
[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -t ed25519 -N '' -f ~/.ssh/id_ed25519
cat ~/.ssh/id_ed25519.pub
```

On the **new machine**, add that public key:

```bash
echo '<the coordinator public key line>' | sudo tee -a /home/openrunner/.ssh/authorized_keys
sudo chown openrunner:openrunner /home/openrunner/.ssh/authorized_keys
sudo chmod 600 /home/openrunner/.ssh/authorized_keys
```

On the **coordinator** again:

```bash
cat >> ~/.ssh/config <<'END'
Host mm2
  HostName <address>
  User openrunner
  IdentityFile ~/.ssh/id_ed25519
END
chmod 600 ~/.ssh/config
ssh mm2 docker info        # compare the fingerprint with A1 before answering yes
ssh -o BatchMode=yes -o StrictHostKeyChecking=yes mm2 docker info >/dev/null && echo ok
```

Check: the last command prints `ok`.

### A3. Register it

From any client, or on the coordinator with `~/.cargo/bin/open-runner --host local`:

```bash
open-runner worker add mm2 mm2 --budget <memory>   # name, SSH destination, memory for jobs
```

Leave `--budget` out for 75% of RAM; `24G` suits a 32 GB box.

**Jobs of everyone using the instance can land on it from this moment.** This only records the worker on the coordinator.
To change the address or budget, remove it and add it again. If the machine will also run GitHub runners, set the budget
so that both fit in its memory: Open Runner does not count the runners on a worker.

Check: `open-runner worker list` shows `mm2` online with its system, processor, threads and memory.

### A4. Run a job on it

From a client, in an empty folder (the current folder is sent):

```bash
mkdir runner-demo && cd runner-demo
open-runner run --worker mm2 --cpu 1 --mem 256M --out result.txt -- 'echo hello > result.txt'
open-runner list
```

Check: `open-runner-out/<job-id>/result.txt` holds `hello`, and the list shows `mm2` as the job's worker.

If the coordinator has a package cache, check on the new machine that it can reach it:
`curl -fsS http://<cache-address>:7879/health`. Without that, jobs still run, from the public registries.

### A5. Optional: its Task Manager page

On the new machine:

```bash
sudo -u openrunner -H sh -c 'cd && rustup default stable && cargo install --locked --git https://github.com/SpaceCorps/RustTaskManager rtm-cli'
```

Check: the web page's **Task Manager** shows `mm2`.

### Removing a worker

`open-runner worker remove mm2` (refused while a job runs on it). Then on the worker, ending the user's processes first
(`userdel` refuses while there are any):

```bash
sudo loginctl disable-linger openrunner
sudo loginctl terminate-user openrunner
sleep 5 && sudo userdel --remove openrunner
```

On the coordinator, delete the `Host mm2` block and run `ssh-keygen -R <address>`.

## Path B: first machine of a new instance

On the box, as your own user. It becomes the coordinator. **Keep it for yourself**: its GitHub sign-in reaches every
repository your account can.

### B1. Sign in to GitHub

```bash
gh auth login --hostname github.com --git-protocol https --web && gh auth setup-git
```

Check: `gh auth status`. Needed for jobs on private repositories; you can skip it if you only send folders.

### B2. Install Open Runner

```bash
rustup default stable
git clone https://github.com/SpaceCorps/open-runner ~/open-runner
cargo install --locked --path ~/open-runner
grep -q '.cargo/bin' ~/.profile || echo 'export PATH="$HOME/.cargo/bin:$PATH"' >> ~/.profile
. ~/.profile
```

Clone on the box itself: a copy made by Git on Windows can have Windows line endings, and every command then fails with
`: not found`.

Check: `open-runner --host local check` says the box is ready.

### B3. Set the memory budget

```bash
open-runner --host local budget auto     # start jobs by what is really free; counts GitHub runners too
```

Or a fixed number such as `24G` for a 32 GB box. Check: `open-runner --host local run -- echo works` prints `works`.

### B4. The web page

`set-login` asks you for a password. **Whoever signs in can run any command on the box**, and the page is not encrypted:
use a password you use nowhere else, and never open the port to the internet. The service listens on the address of the
default route, so check first that it is a private one (`10.x`, `172.16.x` to `172.31.x`, `192.168.x`). **Do not use it
on a machine with a public address**, such as a rented server.

```bash
ip -j -4 route get 1.1.1.1 | jq -r '.[0].prefsrc'
```

```bash
open-runner set-login <name>
install -D -m 644 ~/agent-runner-setup/linux/open-runner.service ~/.config/systemd/user/open-runner.service
systemctl --user daemon-reload
systemctl --user enable --now open-runner
```

Check: reboot, then `http://<address>:7878/` opens from another computer without anyone signed in on the box.

### B5. Optional: shared package cache

One cache of crates and npm packages for all jobs and workers. Plain HTTP with no login: private networks only. Anyone on
the network can reach it, jobs included, and builds trust what it serves: enable it only where you trust every device.

```bash
sudo install -d -o "$USER" -m 755 /etc/open-runner      # lets GitHub runners read the address
open-runner --host local cache start --listen <address>:7879 --size 50G
open-runner --host local cache use http://<address>:7879
```

Check: `curl -fsS http://<address>:7879/health` and `open-runner --host local cache`.

### B6. Optional: GitHub Actions on the page

List the repositories in `~/.config/open-runner/config.toml`, above any `[table]`: `actions = ["<owner>/<repo>"]`.
Create a [fine-grained token](https://github.com/settings/personal-access-tokens/new) for them with **Actions: read-only**,
then paste it into the script, which hides, checks and saves it:

```bash
install -D -m 755 ~/agent-runner-setup/linux/set-github-token ~/.local/bin/set-github-token
~/.local/bin/set-github-token && systemctl --user restart open-runner
```

Check: the script says it works, and the page lists queued GitHub jobs. Open Runner's
[README](https://github.com/SpaceCorps/open-runner) covers costs and sending metrics elsewhere.

### B7. Optional: its Task Manager page

```bash
cargo install --locked --git https://github.com/SpaceCorps/RustTaskManager rtm-cli    # Rust 1.95 or newer
```

Check: the web page's **Task Manager** shows the box.

Workers for this instance are added with path A.

## Use it from another computer

**The key you add here gives that computer a full shell on the coordinator**, including its GitHub sign-in, root through
Docker, and access to the workers. Add only your own computers and agents you trust with all of that.

Install the client from [Open Runner's releases](https://github.com/SpaceCorps/open-runner/releases/latest), and add the
computer's public SSH key to `~/.ssh/authorized_keys` of the coordinator's user. Give the coordinator a `Host` block in
the computer's `~/.ssh/config`, as in step 4, with its address, user and `IdentityFile`. Then set, at the top of
`~/.config/open-runner/config.toml`, that block's name:

```toml
host = "<ssh alias>"
```

(or `OPEN_RUNNER_HOST`). Check: `open-runner check`. Keep clients up to date: the client supplies the job scripts.
For agents, see Open Runner's [Claude Code notes](https://github.com/SpaceCorps/open-runner/blob/main/docs/claude-code.md).

## GitHub Actions runners (optional)

[linux/github-runners.md](linux/github-runners.md). They are separate from Open Runner's pool and are registered on each
machine.

## Keep Rust at the latest version

Run this on every machine that runs jobs. Each hour it updates the stable toolchain of every idle GitHub runner, makes it that runner's default, and pulls the `rust:1` images that are already there. A repository that needs another version pins it in `rust-toolchain.toml`.

```sh
cd ~/agent-runner-setup/linux
sudo install -m 755 rust-latest /usr/local/sbin/rust-latest
sudo install -m 644 rust-latest.service rust-latest.timer /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now rust-latest.timer
```

Check it with `sudo systemctl start rust-latest && journalctl -u rust-latest -n 20`.

## Limits of remote workers

From the code of Open Runner 0.2.2, not observed:

- `clean`, `repo clean` and `repo remove` act on the coordinator only. A worker sweeps jobs older than 7 days when a
  later job starts there; **Docker images grow without limit**, so now and then run on it
  `docker image prune -af --filter until=168h && docker builder prune -af --filter until=168h`.
- A repository's disk limit applies per machine. A worker is skipped for disk only when its home has almost no space left,
  and Docker's own folder is not measured. Disk and load figures on the page cover the coordinator only.
- `budget auto` is for the coordinator. A worker has a fixed budget and hard per-job limits.
- Jobs default to any system and processor. Restrict with `--arch`, `--os` or `--worker`. Images built or logged in to on
  the coordinator are not on the worker.
- GitHub runners on a worker: their jobs and costs do not show on the page, and queued jobs that ask for a label only the
  worker has are hidden. The package cache address file `/etc/open-runner/package_cache` is not written there.
- History and costs include worker jobs, but do not record which worker ran them.
- A lost connection marks a job `lost`. It may still run on the worker, and is not started again.
- One worker belongs to one coordinator.

## Windows instead

[docs/windows.md](docs/windows.md) cleans up and locks down a Windows 11 build machine. It cannot join an Open Runner pool.
