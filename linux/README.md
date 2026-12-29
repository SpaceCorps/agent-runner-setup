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

## 4. Set up

From another computer, sign in with `ssh user@address`, then:

```bash
curl -fsSLO https://raw.githubusercontent.com/SpaceCorps/windows-node-setup/main/linux/setup.sh
sudo bash setup.sh
sudo reboot
```

[setup.sh](setup.sh) turns off automatic updates and sleep, and installs SSH, Docker, Git, the GitHub CLI, Rust's
`rustup` and Tailscale. Read it before you run it. Then join your network:

```bash
sudo tailscale up
```

## Desktop over Chrome Remote Desktop (optional)

A server has no desktop. If you want one, install a light desktop such as Xfce and Google's Chrome Remote Desktop
package, then follow <https://remotedesktop.google.com/headless>. It costs some RAM, and can be added at any time.
