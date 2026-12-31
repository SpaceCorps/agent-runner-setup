# For coding agents

Carry out [README.md](README.md) step by step. Run each step's check before the next; stop and report if it fails.

## Ask the human first

- Which path: join an existing instance (A) or a new one (B). Whether GitHub runners are wanted.
- The new machine's name, address and user; for path A, the coordinator's SSH destination and the memory budget.
- For GitHub runners: the organisations, runner group, labels, and which model (see the guide; default to isolated).

## Only the human does

Steps 1 to 3 (BIOS, stick boot, installer), any password prompt, the router, the web page's login, browser sign-ins and
the creation of tokens or keys, including running `config.sh`, which asks for the registration token. Give them the exact
command and wait. Never ask for a password or token in the chat, and never print or copy the contents of key, token or login files.

`sudo` asks for a password over SSH unless the human turned that off (README, step 5). Then they run the `sudo` commands.

## Care

- A coordinator is usually busy with other people's jobs. Change only what steps A2 and A3 name, and only after a yes.
  Do not restart Docker or Open Runner, and do not prune.
- `write-usb.ps1` erases a disk: let the human pick the disk number.
- Do not commit addresses, user names, organisation or repository names, or secrets here. The repository is public.
- Path A has never been run. Where reality differs from the guide, say so and propose the correction.
