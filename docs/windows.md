# Windows build machine (secondary path)

The main guide, [How to set up a runner for agents and GitHub Actions](../README.md), uses Ubuntu Server. Use this page
only if the machine has to stay on Windows: Open Runner has no native Windows workers.

Scripts that turn a fresh Windows 11 Pro PC into a clean, always-on build machine. First used on a Minisforum MS-A2.

**Read the scripts before running them.** They remove apps and turn off automatic updates.

See also [BIOS settings](bios.md).

## Run

1. Finish Windows setup and install the updates you want in Settings > Windows Update.
2. On the repository page choose **Code > Download ZIP** and extract it.
3. Open PowerShell from the Start menu (not as administrator), go to that folder and run the command below. Do not run it from a terminal inside another app: a packaged app can keep registry changes in a private copy, so they never reach Windows.

```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

4. Click **Yes** on the administrator prompt.

Add `-KeepOneDrive` to keep OneDrive. Edit [apps-to-remove.txt](../apps-to-remove.txt) to keep or remove other apps.

## What it does

| Area | Change |
| --- | --- |
| Apps | Removes the bundled apps in `apps-to-remove.txt`, and OneDrive |
| Startup | Removes OneDrive, Edge and Logitech auto-start; turns off suggestions and widgets |
| Updates | No automatic Windows, driver, Store app or Edge updates |
| Power | High performance; no sleep or hibernate; screen off after 10 minutes; power button does nothing |

It keeps Defender, Store, Terminal, Notepad, Calculator, Photos, Paint, Snipping Tool, drivers and remote access tools.

## Do by hand

- In the BIOS, set the PC to power on when AC power returns.
- Install updates yourself, regularly. **Security patches wait until you do.**

## Check

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\verify.ps1
```

The administrator step writes a log to `%TEMP%\windows-node-setup.log`.

## Known limits

- Defender definitions still update, and some apps update themselves. Microsoft can occasionally push an update despite the policy.
- Removing the preinstalled app copies failed with "Access is denied" when the script was started from inside another app, and worked from a normal terminal. The script reports a failure and carries on.

## Undo

Use the restore point "Before windows-node-setup" (Windows makes at most one per 24 hours), or delete `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate` to turn automatic updates back on. Removed apps can be reinstalled from the Microsoft Store.
