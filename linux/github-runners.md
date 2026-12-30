# GitHub Actions runners on the box

What the first box, `mm1` (32 threads, 32 GB, Ubuntu 26.04), runs besides [the base setup](README.md). Upper-case words and
parts in `<>` are yours to fill in.

**A job on these runners can take over the box.** The `ghrunner` user is in the `docker` group and may run `apt-get` as
root. Either one is enough to become root, and so to read what other users keep there, such as a GitHub sign-in. Use them
only for private repositories whose workflow authors you trust, never for public ones.

## Packages

Chrome first, from [google.com/chrome](https://www.google.com/chrome/) as a `.deb` (`sudo apt-get install ./google-chrome-stable_current_amd64.deb`);
it adds Google's package source. Then what jobs needed:

```bash
sudo apt-get install -y liblttng-ust1t64 pkg-config libssl-dev cmake clang lld unzip zip python3-venv pipx \
  libasound2-dev libudev-dev libdbus-1-dev libxkbcommon-dev libwayland-dev libx11-dev libxcursor-dev libxrandr-dev libxi-dev \
  fonts-inter fonts-noto-cjk fonts-noto-core \
  avahi-daemon iputils-arping vulkan-tools acl postgresql-client
```

`avahi-daemon`, with its default settings, makes the box answer to `HOSTNAME.local` on the home network.

## The runner user

```bash
sudo useradd --create-home --shell /bin/bash ghrunner
sudo usermod -aG docker,render ghrunner
echo 'ghrunner ALL=(root) NOPASSWD: /usr/bin/apt-get' | sudo tee /etc/sudoers.d/ghrunner-apt
sudo chmod 440 /etc/sudoers.d/ghrunner-apt && sudo visudo -c
```

## Slots

A runner takes one job at a time, so each runner is a slot. The runners belong to organisations (the `Default` runner
group, public repositories not allowed), and each organisation has several slots in its own folders under `/home/ghrunner`.
All carry the label `mm1` besides `self-hosted`, `Linux` and `X64`.

For each slot, with `SLOT` a folder name such as `r1` and `NAME` such as `mm1-1`: unpack the
[runner](https://github.com/actions/runner/releases) into `/home/ghrunner/SLOT` as `ghrunner`, then, in that folder:

```bash
./config.sh --unattended --url https://github.com/ORG --token REGISTRATION_TOKEN --name NAME --labels mm1
sudo ./svc.sh install ghrunner
```

The registration token is on the organisation's **Settings > Actions > Runners > New runner** page.

Each slot has its own Rust and git settings, in `SLOT/home`:

| File here | Goes to |
| --- | --- |
| [runners/env](runners/env) | `SLOT/.env` |
| [runners/job-started.sh](runners/job-started.sh) | `SLOT/home/job-started.sh`, executable |
| [runners/clean-git.sh](runners/clean-git.sh) | `SLOT/home/clean-git.sh`, executable |
| [runners/10-mm1.conf](runners/10-mm1.conf) | `/etc/systemd/system/actions.runner.ORG.NAME.service.d/10-mm1.conf` |

Replace `SLOT` in the first three. `SLOT/.path` is the `PATH` of the jobs; it starts with `SLOT/home/cargo/bin` and
`/home/ghrunner/.local/bin`. Give each slot a `rustup` with the stable toolchain in its `home` folder.

### Job hooks and costs

The hooks empty the slot's global git settings before and after a job, note which repository the job is from, and measure
what it used for Open Runner's **Costs**. The measuring script comes from Open Runner, which
[documents it](https://github.com/SpaceCorps/open-runner#costs):

```bash
sudo install -D -m 755 open-runner/scripts/github-runner-usage.sh /usr/local/lib/open-runner/github-runner-usage.sh
```

## Opening slots while there is room

[runners/ci-scaler](runners/ci-scaler) keeps one idle runner per organisation while there is memory and processor time for
another job, and closes idle ones when the box is nearly full. It never stops a busy one. [runners/ci.slice](runners/ci.slice)
limits all runners together to 26 GB, at half the normal processor weight. From the `linux/runners` folder:

```bash
sudo install -m 755 ci-scaler /usr/local/sbin/ci-scaler
sudo install -m 644 ci-scaler.service ci.slice /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now ci-scaler
```

Enable only the first slot or two of each organisation (`sudo systemctl enable --now actions.runner.ORG.NAME`). Leave the
others disabled; the scaler starts them.

## Chrome without a mouse

Headless Chrome on a box without a mouse reports no pointer, so pages hide what a desktop shows.
[chrome-wrapper.sh](chrome-wrapper.sh) says there is one. From the `linux` folder:

```bash
sudo install -D -m 755 chrome-wrapper.sh /usr/local/lib/mm1-chrome/google-chrome
sudo update-alternatives --install /usr/bin/google-chrome google-chrome /usr/local/lib/mm1-chrome/google-chrome 300
```

It works for programs that start `google-chrome`, not `google-chrome-stable`. Undo:
`sudo update-alternatives --remove google-chrome /usr/local/lib/mm1-chrome/google-chrome`.

## Fixed address

Fill in [90-fixed-address.yaml](90-fixed-address.yaml), then:

```bash
sudo install -m 600 90-fixed-address.yaml /etc/netplan/90-fixed-address.yaml
sudo netplan try
```

`ip route` shows the interface and the router. The installer's `00-installer-config.yaml` stays.

## Token for the web page

Instead of `nano` in [step 6](README.md#github-actions-on-the-page-optional), [set-github-token](set-github-token) asks for the token
without showing it, checks it against the first repository in Open Runner's settings, and saves it:

```bash
install -D -m 755 set-github-token ~/.local/bin/set-github-token
~/.local/bin/set-github-token && systemctl --user restart open-runner
```
