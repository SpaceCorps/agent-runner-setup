# BIOS settings for a mini PC used as a server

To open the BIOS from Windows, run this in an administrator PowerShell (or press `Del` while the PC starts):

```powershell
shutdown /r /fw /t 0
```

## Graphics memory (VRAM)

The built-in graphics takes part of the RAM before any operating system starts. On a PC with no screen that memory is
wasted: with 32 GB installed and 2 GB given to graphics, Windows showed 29.7 GB.

Find **UMA Frame Buffer Size** and set it to **512 MB**, or the smallest it offers. (The first runner box, `mm1`,
currently reports 1024 MB.) Under Linux, `sudo dmesg | grep -i 'VRAM'` shows what graphics took. On AMD boards it is often under
`Advanced > AMD CBS > NBIO > GFX Configuration`, and may need **iGPU Configuration** set to `UMA_SPECIFIED` first.
Menu names differ between BIOS versions.

If the PC no longer shows a picture afterwards, reset the BIOS to its defaults.

## Power

Set the PC to power on when AC power returns (often called **Restore on AC Power Loss** or **State After G3**), so it
comes back by itself after a power cut.
