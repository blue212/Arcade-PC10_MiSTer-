#  [PC10](https://en.wikipedia.org/wiki/Nintendo_Entertainment_System_models#PlayChoice-10) for [MiSTer Platform](https://github.com/MiSTer-devel/Main_MiSTer/wiki)

This is a FPGA implementation of the PC10 arcade system supporting single or dual bios allowing single or multi screens. 

## OSD Options

* SNAC - Allows using NES accessories, can be used simultaneously with USB controls
* Swap Joysticks - Swaps P1 and P2 controls
* Aspect Ratio - Original or stretched to 16:9
* Palette Override - Override the default palette
* Palette - Options (when overridden) 2C02,2C03,2C04-99,PC10Better,Kitrinx,Smooth,Wavebeam,SonyCXA
* Swap Screen - Will swap screens between outputs. In DUAL will swap the outputs or in splitscreen swap positions
* Split Screen - When in DUAL bios mode will enable vertical or horizontal split screen over HDMI
* Keep Aspect Ratio - Tries to keep aspect ratio when using splitscreen
* Rotate - When using splitscreen on hdmi, this rotates both screens CW or CCW
* BIOStype - Single or dual - Single switches automatically between PC10 and NES screens. Dual allows splitscreen over HDMI or dual screens.
* Cabinet type - 4 or 5 buttons cabinet (single bios only).
* Timer - timer LED overlay (single bios only).
* Save State Slot - 1-4
* Save State - saves the save state.
* Load State - loads the save state.

* DIPS - DIP switch settings
* Time per Coin
* Prime Time
* Prime Bonus
* Free Play
* Attract Music
* Service

*AN example 10 game .mra is supplied, use the python script in tools/ to make your own.(make_pc10_game_mra.py)

## Installation

1. Copy the core `.rbf` file to your MiSTer `/_Arcade/cores` folder.
2. Copy the '.mra' file to your MiSTer '/_Arcade' folder.
3. Place the appropriate ROM `.zip` files in your `/games/mame` directory.

## Credits

* Sorgelig - ddram.sv, sdram.sv, framework, etc
* Andkorzh - [RP2A03](https://github.com/andkorzh/RP2A03-7-) and [RP2C02](https://github.com/andkorzh/RP2C02-7-)
* Mister Community - Thanks for all the help

