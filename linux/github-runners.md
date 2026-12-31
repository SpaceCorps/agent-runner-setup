# GitHub Actions runners on the box

Do [the base setup](../README.md) first. This records what the first box, `mm1` (32 threads, 32 GB, Ubuntu 26.04), runs.
The commands were written from it and have not been replayed on a clean machine. `<...>` and upper-case words are yours
to fill in; commands run as your own user on the box.

Runners are registered per machine and are not part of Open Runner's pool. A job with `runs-on: mm1` never reaches
another box: give each runner its machine's name **and** a shared label such as `runner`.

## Pick a model

| | [Isolated runner](#isolated-runner-recommended) | [Shared slots](#shared-slots) |
| --- | --- | --- |
| Linux user | one per organisation, no `sudo`, `docker` or `render` | one, `ghrunner`, for all |
| Jobs that need Docker or `apt-get` | do not work | work |
| What a job can take over | its own runner user | **the whole box** |

**A job on a shared slot can take over the box**: `ghrunner` is in the `docker` group and may run `apt-get` as root.
Use such runners only for private repositories whose workflow authors you trust, never for public ones. Keep "allow
public repositories" off for the runner group in both models. An isolated runner is not a sandbox: a job can change its
own runner's files and so affect later jobs of that organisation.

## Packages

Chrome first, if tests need it, from [google.com/chrome](https://www.google.com/chrome/) as a `.deb`
(`sudo apt-get install ./google-chrome-stable_current_amd64.deb`); it adds Google's package source. Then what jobs needed:

```bash
sudo apt-get install -y liblttng-ust1t64 pkg-config libssl-dev cmake clang lld unzip zip python3-venv pipx \
  libasound2-dev libudev-dev libdbus-1-dev libxkbcommon-dev libwayland-dev libx11-dev libxcursor-dev libxrandr-dev libxi-dev \
  fonts-inter fonts-noto-cjk fonts-noto-core \
  avahi-daemon iputils-arping vulkan-tools acl postgresql-client
```

`avahi-daemon`, with its default settings, makes the box answer to `HOSTNAME.local` on the local network.

## Common files

The job hooks empty the runner's global git settings before and after a job, note the repository, and measure what the
job used for Open Runner's **Costs**. The measuring script comes from
[Open Runner](https://github.com/SpaceCorps/open-runner#costs):

```bash
[ -d ~/open-runner ] || git clone https://github.com/SpaceCorps/open-runner ~/open-runner
sudo install -D -m 755 ~/open-runner/scripts/github-runner-usage.sh /usr/local/lib/open-runner/github-runner-usage.sh
```

Download the runner (check the SHA-256 against the one on the [release page](https://github.com/actions/runner/releases)):

```bash
V=$(curl -fsSL https://api.github.com/repos/actions/runner/releases/latest | jq -r '.tag_name | ltrimstr("v")')
curl -fsSL -o /tmp/actions-runner.tar.gz https://github.com/actions/runner/releases/download/v$V/actions-runner-linux-x64-$V.tar.gz
sha256sum /tmp/actions-runner.tar.gz
```

All runners share a memory limit and, at half the normal processor weight, leave room for the rest. **Set `MemoryMax` in
[runners/ci.slice](runners/ci.slice) to your RAM** (26G is for 32 GB), then:

```bash
cd ~/agent-runner-setup/linux/runners
sudo install -m 644 ci.slice /etc/systemd/system/
```

The registration token is on the organisation's **Settings > Actions > Runners > New runner** page and expires after an
hour. `config.sh` below asks for it: paste it at the prompt, not into the command, where `sudo`'s log and other users of
the box (running jobs included) could read it. It then asks for the runner group and work folder; Enter takes the default.

## Isolated runner (recommended)

```bash
cd ~/agent-runner-setup/linux/runners
ORG=<org> CI=ci-<short> BOX=mm2
sudo useradd --system --create-home --shell /usr/sbin/nologin $CI
sudo chmod 750 /home/$CI
sudo -u $CI mkdir -m 700 /home/$CI/.cargo /home/$CI/.rustup
sudo -u $CI mkdir /home/$CI/actions-runner
sudo -u $CI tar xzf /tmp/actions-runner.tar.gz -C /home/$CI/actions-runner
sudo -u $CI sh -c "cd /home/$CI/actions-runner && ./config.sh --url https://github.com/$ORG --name $BOX-$CI-1 --labels $BOX,runner"

paths="s#/home/ghrunner/SLOT/home/cargo#/home/$CI/.cargo#; s#/home/ghrunner/SLOT/home/rustup#/home/$CI/.rustup#; s#/home/ghrunner/SLOT/home#/home/$CI#g"
sed "$paths" env | sudo -u $CI tee /home/$CI/actions-runner/.env >/dev/null
for f in job-started.sh clean-git.sh; do
  sed "$paths" $f | sudo tee /home/$CI/$f >/dev/null && sudo chmod 755 /home/$CI/$f
done
echo "/home/$CI/.cargo/bin:/home/$CI/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin" |
  sudo -u $CI tee /home/$CI/actions-runner/.path >/dev/null

sudo sh -c "cd /home/$CI/actions-runner && ./svc.sh install $CI"
UNIT=$(sudo cat /home/$CI/actions-runner/.service)
sudo install -D -m 644 10-mm1.conf /etc/systemd/system/$UNIT.d/10-mm1.conf
sudo systemctl daemon-reload && sudo systemctl enable --now $UNIT
```

Check: `systemctl is-active $UNIT` says `active`, and GitHub lists the runner as **Idle**.

Workflows that use Rust install a toolchain into this user's `.rustup` (`rustup toolchain install stable`).

## Shared slots

A runner takes one job at a time, so each runner is a slot. Each organisation gets several, in folders under
`/home/ghrunner`. The user, once:

```bash
sudo useradd --create-home --shell /bin/bash ghrunner
sudo chmod 750 /home/ghrunner
sudo usermod -aG docker,render ghrunner
echo 'ghrunner ALL=(root) NOPASSWD: /usr/bin/apt-get' | sudo tee /etc/sudoers.d/ghrunner-apt
sudo chmod 440 /etc/sudoers.d/ghrunner-apt && sudo visudo -c
```

For each slot (`SLOT` a folder name such as `r1`, unique on the box):

```bash
cd ~/agent-runner-setup/linux/runners
ORG=<org> SLOT=r1 NAME=mm2-1 BOX=mm2
H=/home/ghrunner/$SLOT
sudo -u ghrunner mkdir -p $H/home/cargo
sudo -u ghrunner tar xzf /tmp/actions-runner.tar.gz -C $H
sudo -u ghrunner sh -c "cd $H && ./config.sh --url https://github.com/$ORG --name $NAME --labels $BOX,runner"

sed "s/SLOT/$SLOT/g" env | sudo -u ghrunner tee $H/.env >/dev/null
for f in job-started.sh clean-git.sh; do
  sed "s/SLOT/$SLOT/g" $f | sudo -u ghrunner tee $H/home/$f >/dev/null && sudo chmod 755 $H/home/$f
done
echo "$H/home/cargo/bin:/home/ghrunner/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/snap/bin" |
  sudo -u ghrunner tee $H/.path >/dev/null
# each cargo run compiles and links at most this many at once, so parallel jobs do not swamp memory and disk
echo CARGO_BUILD_JOBS=8 | sudo -u ghrunner tee -a $H/.env >/dev/null
sudo -u ghrunner env CARGO_HOME=$H/home/cargo RUSTUP_HOME=$H/home/rustup sh -c 'cd / && rustup set profile minimal && rustup default stable'

sudo sh -c "cd $H && ./svc.sh install ghrunner"
UNIT=$(sudo cat $H/.service)
sudo install -D -m 644 10-mm1.conf /etc/systemd/system/$UNIT.d/10-mm1.conf
sudo systemctl daemon-reload
```

`svc.sh install` enables the service. Start the first slot or two of each organisation with
`sudo systemctl enable --now $UNIT`; turn the others off with `sudo systemctl disable $UNIT`, and the scaler starts them.

Check: `systemctl is-active $UNIT`, and GitHub lists the started runners as **Idle**.

## Removing a runner

`svc.sh` sits in a folder the runner's user can change. **Once a runner has taken jobs, do not run it with `sudo` again**
(to uninstall or reinstall): a job may have rewritten it. Instead, take the service's name from
`systemctl list-unit-files 'actions.runner.*'`:

```bash
UNIT=<service name ending in .service>
sudo systemctl disable --now "${UNIT:?}"
sudo rm -r "/etc/systemd/system/${UNIT:?}" "/etc/systemd/system/${UNIT:?}.d"
sudo systemctl daemon-reload
```

Then delete the slot's folder, or for an isolated runner its user (`sudo userdel --remove $CI`), and remove the runner on
GitHub's runners page.

## Opening slots while there is room

[runners/ci-scaler](runners/ci-scaler) keeps one idle runner per organisation while there is memory and processor time for
another job, and closes idle ones when the box is nearly full. It never stops a busy one. `START_MB` and `STOP_MB` at its
top are for 32 GB: scale them with your RAM.

```bash
cd ~/agent-runner-setup/linux/runners
sudo install -m 755 ci-scaler /usr/local/sbin/ci-scaler
sudo install -m 644 ci-scaler.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now ci-scaler
```

Check: `systemctl is-active ci-scaler`; `journalctl -u ci-scaler` shows slots it opens and closes.

## Chrome without a mouse

Headless Chrome on a box without a mouse reports no pointer, so pages hide what a desktop shows.
[chrome-wrapper.sh](chrome-wrapper.sh) says there is one:

```bash
sudo install -D -m 755 ~/agent-runner-setup/linux/chrome-wrapper.sh /usr/local/lib/mm1-chrome/google-chrome
sudo update-alternatives --install /usr/bin/google-chrome google-chrome /usr/local/lib/mm1-chrome/google-chrome 300
```

It works for programs that start `google-chrome`, not `google-chrome-stable`. Undo:
`sudo update-alternatives --remove google-chrome /usr/local/lib/mm1-chrome/google-chrome`.

## Optional: package cache for runner jobs

`mm1` does **not** use this, so it is untested here. Open Runner's
[github-runner-cache.sh](https://github.com/SpaceCorps/open-runner/blob/main/scripts/github-runner-cache.sh) points a
job's cargo and pnpm at the shared cache. Install it and call it from each runner's job-started hook
(`/home/ghrunner/SLOT/home/job-started.sh` for a shared slot, `/home/ci-<short>/job-started.sh` for an isolated runner):

```bash
[ -d ~/open-runner ] || git clone https://github.com/SpaceCorps/open-runner ~/open-runner
sudo install -D -m 755 ~/open-runner/scripts/github-runner-cache.sh /usr/local/lib/open-runner/github-runner-cache.sh
echo 'sh /usr/local/lib/open-runner/github-runner-cache.sh || true' | sudo tee -a <path to job-started.sh>
```

It reads `/etc/open-runner/package_cache`, which on a worker you create by hand with the cache's URL as its one line.

The script leaves a cargo `config.toml` that it did not write alone, and then does **nothing, for pnpm too**, without a
message. So a runner's `CARGO_HOME` must hold none of your own. That is why the slot steps above limit jobs with
`CARGO_BUILD_JOBS` in `.env`; `mm1`'s slots use a `config.toml` for it, which would have to go first.

## Desktop over Chrome Remote Desktop (optional)

A server has no desktop. If you want one, install a light desktop such as Xfce and Google's Chrome Remote Desktop
package, then follow <https://remotedesktop.google.com/headless>.

**This opens the box to control from anywhere, not only your network**: whoever holds that Google account and the PIN gets
in. Use 2-step verification on the account, set it up only for your own user, or skip it.
