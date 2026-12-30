#!/bin/sh
# Headless Chrome on a box without a mouse answers "(hover: none)" and "(pointer: none)", so pages hide
# what a desktop shows and their tests fail. In headless, say there is a mouse (Playwright does the same).
# Undo: sudo update-alternatives --remove google-chrome /usr/local/lib/mm1-chrome/google-chrome
for arg; do
  case $arg in
    --headless*) exec /usr/bin/google-chrome-stable --blink-settings=primaryPointerType=4,availablePointerTypes=4,primaryHoverType=2,availableHoverTypes=2 "$@" ;;
  esac
done
exec /usr/bin/google-chrome-stable "$@"
