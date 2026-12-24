#!/usr/bin/env python3
"""Make a PlayChoice-10 MRA holding 1 to 10 games, one per cartridge slot.

    python make_pc10_game_mra.py                 (uses MY_GAMES below)
    python make_pc10_game_mra.py "Contra" "Rygar" ...

Self contained: every game's ROM names, CRCs, sizes and config byte are in
GAME_DATA below, so neither the other MRAs nor the ROM zips are read.

  1 game    -> the same MRA as the single-game ones in _Playchoice3
               ("PC10 - <game name>.mra", the game's own zip on each <rom>)
  2-10 games -> "PC10 (N games).mra", the layout the core
               expects (slot n = position in the list):
                 index 0  playch10.zip BIOS
                 index 1  slot n's PRG/CHR image at n * 0x80000 (each padded to 0x80000;
                          PRG at +0, CHR at +0x40000, where the PPU reads it from SDRAM)
                 index 2  slot n's instruction ROM at n * 0x2000
                 index 3  slot n's security PROM at n * 0x10
                 index 4  slot n's config byte at n
               Every <part> names its own zip, so one <rom> can take parts from
               several zips.
The core marks a slot as present when its instruction ROM arrives (index 2),
so slots past the last game are simply empty.
"""
import os
import sys

# ============================================================================
#  Pick 1 to 10 games here (or give them on the command line). Use the names
#  from the list below; the " (PC10)" ending, a "PC10 - " start and letter
#  case are optional. The order is the cartridge slot order.
# ============================================================================
MY_GAMES = [
    'Castlevania',
    'Double Dragon',
    'The Goonies',
    "Mike Tyson's Punch-Out!!",
    'Ninja Gaiden',
    'Super Mario Bros.',
    'Super Mario Bros. 2',
    'Super Mario Bros. 3',
    'Teenage Mutant Ninja Turtles',
    'Teenage Mutant Ninja Turtles II The Arcade Game',
]

# Optional: the <name> and file name of a 2-10 game MRA.
# None = "PC10 (N games)".
MULTI_NAME = None

# Where the .mra is written (None = next to this script).
OUT_DIR = None

# ============================================================================
#  All the games (copy names from here into MY_GAMES):
# ============================================================================
#   --- Aboard
#   'Gradius (PC10)',
#   'Gradius - older (PC10)',
#   'Track & Field (PC10)',
#   --- Bboard
#   'Castlevania (PC10)',
#   'Contra (PC10)',
#   'Double Dribble (PC10)',
#   'Pro Wrestling (PC10)',
#   "Rush'n Attack (PC10)",
#   'Rygar (PC10)',
#   'Trojan (PC10)',
#   --- Cboard
#   'The Goonies (PC10)',
#   --- Dboard
#   'Metroid (PC10)',
#   'Rad Racer (PC10)',
#   --- Eboard
#   "Mike Tyson's Punch-Out!! (PC10)",
#   --- Fboard
#   'Baseball Stars Be a Champ! (PC10)',
#   'Bases Loaded (Prototype) (PC10)',
#   "Chip 'n Dale Rescue Rangers (PC10)",
#   'Double Dragon (PC10)',
#   'Dr. Mario (PC10)',
#   "Fester's Quest (PC10)",
#   'Ninja Gaiden (PC10)',
#   'R.C. Pro-Am (PC10)',
#   'Tecmo Bowl (PC10)',
#   'Teenage Mutant Ninja Turtles (PC10)',
#   'Virus (Prototype 3-12-90) (PC10)',
#   'Yo! Noid (PC10)',
#   --- Gboard
#   'Mega Man III (PC10)',
#   'Ninja Gaiden II The Dark Sword of Chaos (PC10)',
#   'Ninja Gaiden III The Ancient Ship of Doom (PC10)',
#   'Nintendo World Cup (PC10)',
#   'Power Blade (PC10)',
#   "Rockin' Kats (PC10)",
#   'Super C (PC10)',
#   'Super Mario Bros. 2 (PC10)',
#   'Super Mario Bros. 3 (PC10)',
#   'Teenage Mutant Ninja Turtles II The Arcade Game (PC10)',
#   'Tiny Toon Adventures (PC10)',
#   --- Hboard
#   'PinBot (PC10)',
#   --- Iboard
#   'Captain Sky Hawk (PC10)',
#   'Solar Jetman (PC10)',
#   --- Kboard
#   "Mario's Open Golf (PC10)",
#   --- fourScreen
#   'Gauntlet (PC10)',
#   'Rad Racer II (PC10)',
#   --- gun
#   'Duck Hunt (PC10)',
#   "Hogan's Alley (PC10)",
#   'Wild Gunman (PC10)',
#   --- standard
#   '1942 (PC10)',
#   'Balloon Fight (PC10)',
#   'Baseball (PC10)',
#   'Excitebike (PC10)',
#   'Golf (PC10)',
#   'Kung-Fu (PC10)',
#   'Mario Bros. (PC10)',
#   'Super Mario Bros. (PC10)',
#   'Tennis (PC10)',
#   'VolleyBall (PC10)',

SLOT = 0x80000                     # PRG/CHR space per cartridge slot

BIOS = '''    <rom index="0" zip="playch10.zip">
        <!--Region: single, Size: 0x4000 bytes-->
        <part crc="503ee8b1" name="pck1-c.8t"/>
        <!--Region: dual, Size: 0x4000 bytes-->
        <part crc="d52fa07a" name="pch1-c__8t_e-2.8t"/>
        <!--Region: gfx1, Size: 0x2000 bytes each-->
        <part crc="9acffb30" name="pch1-c__8k.8k"/>
        <part crc="c1232eee" name="pch1-c__8m_e-1.8m"/>
        <part crc="30c15e23" name="pch1-c__8p_e-1.8p"/>
        <!--Region: pal1, Size: 0x100 bytes-->
        <part crc="e5414ca3" name="pch1-c-6f.82s129an.6f"/>
        <!--Region: pal2, Size: 0x100 bytes-->
        <part crc="a2625c6e" name="pch1-c-6e.82s129an.6e"/>
        <!--Region: pal3, Size: 0x100 bytes-->
        <part crc="1213ebd4" name="pch1-c-6d.82s129an.6d"/>
    </rom>'''

# ----------------------------------------------------------------------------
# GAME_DATA[file name] = game, where
#   name, setname, year, manufacturer : the MRA header
#   zip      : the game's zip (MAME set)
#   prg_chr  : index 1 in order: '<!--comment-->' or '' (blank line),
#              (rom, crc, size) or (repeat count, byte)
#   inst     : (rom, crc) of the 0x2000 instruction ROM
#   security : (rom, crc) of the 0x10 security PROM, or (rom, crc, 'hex bytes')
#              when the zip's file is a raw RP5H01 dump (inverted and
#              bit-reversed): the MRA then carries the converted bytes inline
#   config   : config byte {mapper[3:0], mirroring, 000} as 2 hex digits
#   lf=True  : (optional) its single-game MRA has LF line ends, not CRLF
#   patches  : (optional) [(offset, 'hex bytes', comment)] patched into the
#              instruction ROM. Used to give the prototypes their real title
#              in the channel select menu (their ROMs say "NEW GAME 1/2"):
#              title text at 0x3FF (BIOS text code + key CCh), plus one byte
#              in the zero padding chosen so the BIOS cartridge check (1451h)
#              still comes out C9.
# ----------------------------------------------------------------------------
GAME_DATA = {
    # ---------------- Aboard
    'Gradius (PC10)': dict(
        name='Gradius (PC10)', setname='pc_grdus', year='1986',
        manufacturer='Konami / Nintendo', zip='pc_grdus.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('gr-u2', 'aa96889c', 0x8000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x8000 bytes-->',
            ('gr-u3', 'de963bec', 0x8000),
            (98304, '00'),
        ],
        inst=('gr-u4', '27d76160'), security=('security.prm', 'b8d5bf8a'), config='18'),
    'Gradius - older (PC10)': dict(
        name='Gradius-older(PC10)', setname='pc_grdue', year='1986',
        manufacturer='Konami / Nintendo', zip='pc_grdus.zip|pc_grdue.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('gr-u1e', '9204a65d', 0x8000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x8000 bytes-->',
            ('gr-u3', 'de963bec', 0x8000),
            (98304, '00'),
        ],
        inst=('gr-u4', '27d76160'), security=('security.prm', 'b8d5bf8a'), config='18'),
    'Track & Field (PC10)': dict(
        name='Track & Field (PC10)', setname='pc_tkfld', year='1983',
        manufacturer='Konami / Nintendo', zip='pc_tkfld.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('u2tr', 'd7961e01', 0x8000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x8000 bytes-->',
            ('u3tr', '03bfbc4b', 0x8000),
            (98304, '00'),
        ],
        inst=('u4tr', '70184fd7'), security=('security.prm', '1e2e7f1e'), config='18'),
    # ---------------- Bboard
    'Castlevania (PC10)': dict(
        name='Castlevania (PC10)', setname='pc_cvnia', year='1987',
        manufacturer='Konami / Nintendo', zip='pc_cvnia.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes, banked-->',
            ('u1cv', 'add4fc52', 0x10000),
            ('u2cv', '7885e567', 0x10000),
            (131072, '00'),
            '<!--No gfx2 region: uses CHRRAM-->',
            (131072, '00'),
        ],
        inst=('u4cv', 'a2d4245d'), security=('security.prm', '7da2f045'), config='28'),
    'Contra (PC10)': dict(
        name='Contra (PC10)', setname='pc_cntra', year='1988',
        manufacturer='Konami / Nintendo', zip='pc_cntra.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes, banked-->',
            ('u1ct', '9fcc91d4', 0x10000),
            ('u2ct', '612ad51d', 0x10000),
            (131072, '00'),
            '<!--No gfx2 region: uses CHRRAM-->',
            (131072, '00'),
        ],
        inst=('u4ct', '431486cf'), security=('security.prm', '8ab3977a'), config='28'),
    'Double Dribble (PC10)': dict(
        name='Double Dribble (PC10)', setname='pc_dbldr', year='1986',
        manufacturer='Konami / Nintendo', zip='pc_dbldr.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes, banked-->',
            ('dw-u1', '78e08e61', 0x10000),
            ('dw-u2', 'ab554cde', 0x10000),
            (131072, '00'),
            '<!--No gfx2 region: uses CHRRAM-->',
            (131072, '00'),
        ],
        inst=('dw-u4', '5006eef8'), security=('security.prm', '9b5f4bd2'), config='28'),
    'Pro Wrestling (PC10)': dict(
        name='Pro Wrestling (PC10)', setname='pc_pwrst', year='1986',
        manufacturer='Nintendo', zip='pc_pwrst.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes, banked-->',
            ('pw-u1', '6242c2ce', 0x8000),
            ('pw-u1', '6242c2ce', 0x8000),
            ('pw-u2', 'ef6aa17c', 0x10000),
            (131072, '00'),
            '<!--No gfx2 region: uses CHRRAM-->',
            (131072, '00'),
        ],
        inst=('pw-u4', '0f03d71b'), security=('security.prm', '4c6b7983'), config='28'),
    "Rush'n Attack (PC10)": dict(
        name="Rush'n Attack (PC10)", setname='pc_rnatk', year='1985',
        manufacturer='Konami / Nintendo', zip='pc_rnatk.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes, banked-->',
            ('ra-u1', '5660b3a6', 0x10000),
            ('ra-u2', '2a1bca39', 0x10000),
            (131072, '00'),
            '<!--No gfx2 region: uses CHRRAM-->',
            (131072, '00'),
        ],
        inst=('ra-u4', 'ebab7f8c'), security=('security.prm', '1f6596b2'), config='28'),
    'Rygar (PC10)': dict(
        name='Rygar (PC10)', setname='pc_rygar', year='1987',
        manufacturer='Tecmo / Nintendo', zip='pc_rygar.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes, banked-->',
            ('ry-u1', 'aa2e54bc', 0x10000),
            ('ry-u2', '80cb158b', 0x10000),
            (131072, '00'),
            '<!--No gfx2 region: uses CHRRAM-->',
            (131072, '00'),
        ],
        inst=('ry-u4', '7149071b'), security=('security.prm', 'b69309ab'), config='28'),
    'Trojan (PC10)': dict(
        name='Trojan (PC10)', setname='pc_trjan', year='1986',
        manufacturer='Capcom / Nintendo', zip='pc_trjan.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes, banked-->',
            ('tj-u1', '335c0e62', 0x10000),
            ('tj-u2', 'c0ddc79e', 0x10000),
            (131072, '00'),
            '<!--No gfx2 region: uses CHRRAM-->',
            (131072, '00'),
        ],
        inst=('tj-u4', '10835e1d'), security=('security.prm', '14df772f'), config='28'),
    # ---------------- Cboard
    'The Goonies (PC10)': dict(
        name='The Goonies (PC10)', setname='pc_goons', year='1986',
        manufacturer='Konami / Nintendo', zip='pc_goons.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('gn-u1', 'efeb0c34', 0x8000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x4000 bytes-->',
            ('gn-u2', '0f9c7f49', 0x4000),
            (114688, '00'),
        ],
        inst=('gn-u3', '33adedd2'), security=('security.prm', 'cdd62d08'), config='38'),
    # ---------------- Dboard
    'Metroid (PC10)': dict(
        name='Metroid (PC10)', setname='pc_mtoid', year='1986',
        manufacturer='Nintendo', zip='pc_mtoid.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('mt-u1', '4006ff10', 0x10000),
            ('mt-u2', 'ace6bbd8', 0x10000),
            '<!--No gfx2 region: this game uses CHRRAM for graphics-->',
        ],
        inst=('mt-u5', '3dc25049'), security=('security.prm', 'efab54c9'), config='41'),
    'Rad Racer (PC10)': dict(
        name='Rad Racer (PC10)', setname='pc_radrc', year='1987',
        manufacturer='Square / Nintendo', zip='pc_radrc.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('rc-u1', 'dce369a7', 0x10000),
            ('rc-u2', '389a79b5', 0x10000),
            '',
            '<!--No gfx2 region: this game uses CHRRAM for graphics-->',
        ],
        inst=('rc-u5', 'ae60fd08'), security=('security.prm', '17c880f9'), config='41'),
    # ---------------- Eboard
    "Mike Tyson's Punch-Out!! (PC10)": dict(
        name="Mike Tyson's Punch-Out!! (PC10)", setname='pc_miket', year='1987',
        manufacturer='Nintendo', zip='pc_miket.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('u1pt', 'dfd9a2ee', 0x20000),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('u3pt', '570b48ea', 0x20000),
        ],
        inst=('u5pt', 'b434e567'), security=('security.prm', '60f7ea1d'), config='51'),
    # ---------------- Fboard
    'Baseball Stars Be a Champ! (PC10)': dict(
        name='Baseball Stars: Be a Champ! (PC10)', setname='pc_bstar', year='1989',
        manufacturer='SNK', zip='pc_bstar.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('b9-u4', 'd007231a', 0x20000),
            ('b9-u4', 'd007231a', 0x20000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('b9-u1', 'ce149864', 0x20000),
        ],
        inst=('b9-u2', '69f3fd7c'), security=('security.prm', '3e871350'), config='61'),
    'Bases Loaded (Prototype) (PC10)': dict(
        name='Bases Loaded (Prototype) (PC10)', setname='pc_bload', year='1987',
        manufacturer='Jaleco', zip='pc_bload.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x40000 bytes-->',
            ('u3', '14a77a61', 0x20000),
            ('bases loaded 9a70 prg-h.u4', 'f158f941', 0x20000),
            '',
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('u1', '02ff6ae9', 0x20000),
        ],
        inst=('new game 1.u2', '43879cc5'), security=('security.u6', '5b4f6930', 'b5 65 1d b5 94 e8 3f 5c 04 04 ff ff 04 04 ff ff'), config='61',
        patches=[(0x3ff, '0e 0d 1f 11 1f 42 18 1b 0d 10 11 10',
                  'how-to-play heading BASES LOADED (the ROM says NEW GAME)'),
                 (0x430, 'f5 c5 d5 e5 7d e6 c0 c6 21 5f 54 21 4a c4 01 13 00 ed b0 e1 d1 c1 f1 c3 c9 c9 0b 0a 1c 0e 1c 3f 15 18 0a 0d 0e 0d 3f 3e 3e 3e 3e 3e 3e',
                  'routine at C430h: copy the menu name BASES LOADED into the slot record (+21h), then jp C9C9h'),
                 (0xecc, 'c3 30 c4',
                  'end of the menu record program: jp C9C9h -> jp C430h'),
                 (0x1fff, '04',
                  'check adjust byte (was 44): keeps the BIOS cartridge check at C9')]),
    "Chip 'n Dale Rescue Rangers (PC10)": dict(
        name="Chip 'n Dale: Rescue Rangers (PC10)", setname='pc_rrngr2', year='1990',
        manufacturer='Capcom', zip='pc_rrngr.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('ru-u4', '02931525', 0x20000),
            ('ru-u4', '02931525', 0x20000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('ru-u1', '218d4224', 0x20000),
        ],
        inst=('ru-u2', '2a4bfc4b'), security=('security.prm', '1c2e1865'), config='61'),
    'Double Dragon (PC10)': dict(
        name='Double Dragon (PC10)', setname='pc_ddrgn', year='1988',
        manufacturer='Technos Japan', zip='pc_ddrgn.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('wd-u4', '05c97f64', 0x20000),
            ('wd-u4', '05c97f64', 0x20000),
            '<!--Region: gfx1, Size: 0x20000 bytes-->',
            ('wd-u1', '5ebe0fd0', 0x20000),
        ],
        inst=('wd-u2', 'dfca1578'), security=('security.prm', 'f9739d62'), config='60', lf=True),
    'Dr. Mario (PC10)': dict(
        name='Dr. Mario (PC10)', setname='pc_drmro', year='1990',
        manufacturer='Nintendo', zip='pc_drmro.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('vu-u4', 'cb02a930', 0x8000),
            ('vu-u4', 'cb02a930', 0x8000),
            ('vu-u4', 'cb02a930', 0x8000),
            ('vu-u4', 'cb02a930', 0x8000),
            ('vu-u4', 'cb02a930', 0x8000),
            ('vu-u4', 'cb02a930', 0x8000),
            ('vu-u4', 'cb02a930', 0x8000),
            ('vu-u4', 'cb02a930', 0x8000),
            '<!--Region: gfx2, Size: 0x08000 bytes-->',
            ('vu-u1', '064d4ab3', 0x8000),
            (98304, '00'),
        ],
        inst=('vu-u2', '4b7869ac'), security=('security.prm', '1b26e58c'), config='61'),
    "Fester's Quest (PC10)": dict(
        name="Fester's Quest (PC10)", setname='pc_ftqst', year='1989',
        manufacturer='Sunsoft', zip='pc_ftqst.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('eq-u4', '953a3eaf', 0x20000),
            ('eq-u4', '953a3eaf', 0x20000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('eq-u1', '0ca17ab5', 0x20000),
        ],
        inst=('eq-u2', '85326040'), security=('security.prm', '1c601cd7'), config='61'),
    'Ninja Gaiden (PC10)': dict(
        name='Ninja Gaiden (PC10)', setname='pc_ngaid', year='1989',
        manufacturer='Tecmo', zip='pc_ngaid.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('u4ng', '5f1e7b19', 0x20000),
            ('u4ng', '5f1e7b19', 0x20000),
            '<!--Region: gfx1, Size: 0x20000 bytes-->',
            ('u1ng', 'eccd2dcb', 0x20000),
        ],
        inst=('u2ng', '7505de96'), security=('security.prm', 'ec5641d6'), config='61', lf=True),
    'R.C. Pro-Am (PC10)': dict(
        name='R.C. Pro-Am (PC10)', setname='pc_rcpam', year='1987',
        manufacturer='Rare', zip='pc_rcpam.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('pm-u4', '82cfde25', 0x8000),
            ('pm-u4', '82cfde25', 0x8000),
            ('pm-u4', '82cfde25', 0x8000),
            ('pm-u4', '82cfde25', 0x8000),
            ('pm-u4', '82cfde25', 0x8000),
            ('pm-u4', '82cfde25', 0x8000),
            ('pm-u4', '82cfde25', 0x8000),
            ('pm-u4', '82cfde25', 0x8000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('pm-u1', '83c90d47', 0x8000),
            ('pm-u1', '83c90d47', 0x8000),
            ('pm-u1', '83c90d47', 0x8000),
            ('pm-u1', '83c90d47', 0x8000),
        ],
        inst=('pm-u2', '358c2de7'), security=('security.prm', 'd71d8085'), config='61'),
    'Tecmo Bowl (PC10)': dict(
        name='Tecmo Bowl (PC10)', setname='pc_tbowl', year='1989',
        manufacturer='Tecmo', zip='pc_tbowl.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('tw-u4', '4f0c69be', 0x20000),
            ('tw-u4', '4f0c69be', 0x20000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('tw-u1', '44b078ef', 0x20000),
        ],
        inst=('tw-u2', '162aa313'), security=('security.prm', '18b2d1d3'), config='61'),
    'Teenage Mutant Ninja Turtles (PC10)': dict(
        name='Teenage Mutant Ninja Turtles (PC10)', setname='pc_tmnt', year='1989',
        manufacturer='Konami', zip='pc_tmnt.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('u4u2', '0ccd28d5', 0x20000),
            ('u4u2', '0ccd28d5', 0x20000),
            '<!--Region: gfx1, Size: 0x20000 bytes-->',
            ('u1u2', '91f01f53', 0x20000),
        ],
        inst=('u2u2', 'bdce58c0'), security=('security.prm', 'f5a38e98'), config='61', lf=True),
    'Virus (Prototype 3-12-90) (PC10)': dict(
        name='Virus (Prototype 3-12-90) (PC10)', setname='pc_virus', year='1990',
        manufacturer='Nintendo', zip='pc_virus.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('virus 3-12-90.u4', 'a5239a77', 0x8000),
            ('virus 3-12-90.u4', 'a5239a77', 0x8000),
            ('virus 3-12-90.u4', 'a5239a77', 0x8000),
            ('virus 3-12-90.u4', 'a5239a77', 0x8000),
            ('virus 3-12-90.u4', 'a5239a77', 0x8000),
            ('virus 3-12-90.u4', 'a5239a77', 0x8000),
            ('virus 3-12-90.u4', 'a5239a77', 0x8000),
            ('virus 3-12-90.u4', 'a5239a77', 0x8000),
            '<!--Region: gfx2, Size: 0x08000 bytes-->',
            ('virus 3-12-90.u1', 'd233c2ae', 0x8000),
        ],
        inst=('u2', 'd2764d91'), security=('security.u6', '5b4f6930', 'b5 65 1d b5 94 e8 3f 5c 04 04 ff ff 04 04 ff ff'), config='61',
        patches=[(0x3ff, '22 15 1e 21 1f 00 00 00 00 00',
                  'how-to-play heading VIRUS (the ROM says NEW GAME)'),
                 (0x430, 'f5 c5 d5 e5 7d e6 c0 c6 21 5f 54 21 4a c4 01 13 00 ed b0 e1 d1 c1 f1 c3 c9 c9 1f 12 1b 1e 1c 3f 3e 3e 3e 3e 3e 3e 3e 3e 3e 3e 3e 3e 3e',
                  'routine at C430h: copy the menu name VIRUS into the slot record (+21h), then jp C9C9h'),
                 (0xec5, 'c3 30 c4',
                  'end of the menu record program: jp C9C9h -> jp C430h'),
                 (0x1fff, '11',
                  'check adjust byte (was E2): keeps the BIOS cartridge check at C9')]),
    'Yo! Noid (PC10)': dict(
        name='Yo! Noid (PC10)', setname='pc_ynoid', year='1990',
        manufacturer='Capcom', zip='pc_ynoid.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('yc-u4', '4affeee7', 0x20000),
            ('yc-u4', '4affeee7', 0x20000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('yc-u1', '868f7343', 0x20000),
        ],
        inst=('yc-u2', '0449805c'), security=('security.prm', '8c376465'), config='61'),
    # ---------------- Gboard
    'Mega Man III (PC10)': dict(
        name='Mega Man III (PC10)', setname='pc_mman3', year='1990',
        manufacturer='Capcom', zip='pc_mman3.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x40000 bytes-->',
            ('xu-u4', '98a3263c', 0x20000),
            ('xu-u5', 'd365647a', 0x20000),
            '',
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('xu-u1', '4028916e', 0x20000),
        ],
        inst=('xu-u3', 'c3984e09'), security=('security.prm', '0fe6e900'), config='70'),
    'Ninja Gaiden II The Dark Sword of Chaos (PC10)': dict(
        name='Ninja Gaiden II: The Dark Sword of Chaos (PC10)', setname='pc_ngai2', year='1990',
        manufacturer='Tecmo', zip='pc_ngai2.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('nw-u5', 'c43da8e2', 0x20000),
            ('nw-u5', 'c43da8e2', 0x20000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('nw-u1', '8e0c8bb0', 0x20000),
        ],
        inst=('nw-u3', 'bc178cde'), security=('security.prm', '682dffd1'), config='70'),
    'Ninja Gaiden III The Ancient Ship of Doom (PC10)': dict(
        name='Ninja Gaiden III: The Ancient Ship of Doom (PC10)', setname='pc_ngai3', year='1991',
        manufacturer='Tecmo', zip='pc_ngai3.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('u53n', 'f0c77dcb', 0x20000),
            ('u53n', 'f0c77dcb', 0x20000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('u13n', '584bcf5d', 0x20000),
        ],
        inst=('u33n', 'c7ba0f59'), security=('security.prm', '13755943'), config='70'),
    'Nintendo World Cup (PC10)': dict(
        name='Nintendo World Cup (PC10)', setname='pc_wcup', year='1990',
        manufacturer='Technos Japan / Nintendo', zip='pc_wcup.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('xz-u5', '314ee295', 0x20000),
            ('xz-u5', '314ee295', 0x20000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('xz-u1', '92477d53', 0x20000),
        ],
        inst=('xz-u3', 'c26cb22f'), security=('security.prm', 'e17e1d76'), config='70'),
    'Power Blade (PC10)': dict(
        name='Power Blade (PC10)', setname='pc_pwbld', year='1991',
        manufacturer='Taito', zip='pc_pwbld.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('7t-u5', 'faa957b1', 0x20000),
            ('7t-u5', 'faa957b1', 0x20000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('7t-u1', '344be4a6', 0x20000),
        ],
        inst=('7t-u3', 'edcc21c6'), security=('security.prm', '31a05a48'), config='70'),
    "Rockin' Kats (PC10)": dict(
        name="Rockin' Kats (PC10)", setname='pc_rkats', year='1991',
        manufacturer='Atlus / Nintendo', zip='pc_rkats.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('7a-u5', '319ccfcc', 0x20000),
            ('7a-u5', '319ccfcc', 0x20000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('7a-u1', '487aa440', 0x20000),
        ],
        inst=('7a-u3', '352b1e3c'), security=('security.prm', '56ab5bf9'), config='70'),
    'Super C (PC10)': dict(
        name='Super C (PC10)', setname='pc_suprc', year='1990',
        manufacturer='Konami', zip='pc_suprc.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('ue-u5', 'c7fbecc3', 0x20000),
            ('ue-u5', 'c7fbecc3', 0x20000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('ue-u1', '153295c1', 0x20000),
        ],
        inst=('ue-u3', 'a30ca248'), security=('security.prm', 'd477095e'), config='70'),
    'Super Mario Bros. 2 (PC10)': dict(
        name='Super Mario Bros. 2 (PC10)', setname='suprmrio', year='1988',
        manufacturer='Nintendo', zip='pc_smb2.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('mw-u5', '07854b3f', 0x20000),
            ('mw-u5', '07854b3f', 0x20000),
            '<!--Region: gfx1, Size: 0x4000 bytes-->',
            ('mw-u1', 'f2ba1170', 0x20000),
        ],
        inst=('mw-u3', 'beaeb43a'), security=('security.prm', '372f4e84'), config='70', lf=True),
    'Super Mario Bros. 3 (PC10)': dict(
        name='Super Mario Bros. 3 (PC10)', setname='suprmrio', year='1988',
        manufacturer='Nintendo', zip='pc_smb3.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('u4um', '590b4d7c', 0x20000),
            ('u5um', 'bce25425', 0x20000),
            '<!--Region: gfx1, Size: 0x4000 bytes-->',
            ('u1um', 'c2928c49', 0x20000),
        ],
        inst=('u3um', '45e92f7f'), security=('security.prm', 'e48f4945'), config='70', lf=True),
    'Teenage Mutant Ninja Turtles II The Arcade Game (PC10)': dict(
        name='Teenage Mutant Ninja Turtles II: The Arcade Game (PC10)', setname='pc_tmnt2', year='1990',
        manufacturer='Konami', zip='pc_tmnt2.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x40000 bytes-->',
            ('2n-u5', '717e1c46', 0x40000),
            '',
            '<!--Region: gfx2, Size: 0x40000 bytes-->',
            ('2n-u1', '0dbc575f', 0x40000),
        ],
        inst=('2n-u3', '65298370'), security=('security.prm', '237e8519'), config='70'),
    'Tiny Toon Adventures (PC10)': dict(
        name='Tiny Toon Adventures (PC10)', setname='pc_ttoon', year='1991',
        manufacturer='Konami', zip='pc_ttoon.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('tt-prg.u5', '9cb55b96', 0x20000),
            ('tt-prg.u5', '9cb55b96', 0x20000),
            '<!--Region: gfx2, Size: 0x20000 bytes-->',
            ('tt-chr.u1', 'a024ae14', 0x20000),
        ],
        inst=('tt-gm2.u3', 'd2764d91'), security=('security.u6', '5b4f6930', 'b5 65 1d b5 94 e8 3f 5c 04 04 ff ff 04 04 ff ff'), config='70',
        patches=[(0x3ff, '20 15 1a 25 42 20 1b 1b 1a 42 0d 10 22 11 1a 20 21 1e 11',
                  'how-to-play heading TINY TOON ADVENTURE (the ROM says NEW GAME)'),
                 (0x430, 'f5 c5 d5 e5 7d e6 c0 c6 21 5f 54 21 4a c4 01 13 00 ed b0 e1 d1 c1 f1 c3 c9 c9 1d 12 17 22 3f 1d 18 18 17 3f 0a 0d 1f 0e 17 1d 1e 1b 0e',
                  'routine at C430h: copy the menu name TINY TOON ADVENTURE into the slot record (+21h), then jp C9C9h'),
                 (0xec5, 'c3 30 c4',
                  'end of the menu record program: jp C9C9h -> jp C430h'),
                 (0x1fff, '69',
                  'check adjust byte (was E2): keeps the BIOS cartridge check at C9')]),
    # ---------------- Hboard
    'PinBot (PC10)': dict(
        name='PinBot (PC10)', setname='pc_pinbt', year='1990',
        manufacturer='Rare / Nintendo', zip='pc_pinbt.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('io-u5', '9f75b83b', 0x20000),
            ('io-u5', '9f75b83b', 0x20000),
            '',
            '<!--Region: gfx2, Size: 0x10000 bytes-->',
            ('io-u1', '9089fc24', 0x10000),
            ('io-u1', '9089fc24', 0x10000),
        ],
        inst=('io-u3', '15ba8a2e'), security=('security.prm', 'ac75f323'), config='90'),
    # ---------------- Iboard
    'Captain Sky Hawk (PC10)': dict(
        name='Captain Sky Hawk (PC10)', setname='pc_cshwk', year='1990',
        manufacturer='Rare / Nintendo', zip='pc_cshwk.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes, banked-->',
            ('yw-u1', 'a5e0208a', 0x20000),
            (131072, '00'),
            '<!--No gfx2 region: uses VRAM-->',
            (131072, '00'),
        ],
        inst=('yw-u3', '9d988209'), security=('security.prm', 'eb1c794f'), config='A0'),
    'Solar Jetman (PC10)': dict(
        name='Solar Jetman (PC10)', setname='pc_sjetm', year='1990',
        manufacturer='Rare', zip='pc_sjetm.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x40000 bytes, banked-->',
            ('lj-u1', '8111ba08', 0x40000),
            '',
            '<!--No gfx2 region: uses VRAM-->',
            (131072, '00'),
        ],
        inst=('lj-u3', '273d8e75'), security=('security.prm', 'f3ae712a'), config='A0'),
    # ---------------- Kboard
    "Mario's Open Golf (PC10)": dict(
        name="Mario's Open Golf (PC10)", setname='pc_moglf', year='1991',
        manufacturer='Nintendo', zip='pc_moglf.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x40000 bytes-->',
            ('ug-u4', '091a6a4c', 0x40000),
            '<!-- No cart gfx - uses CHRRAM -->',
            (131072, '00'),
        ],
        inst=('ug-u2', 'e932fe2b'), security=('security.prm', '633766d5'), config='B0'),
    # ---------------- fourScreen
    'Gauntlet (PC10)': dict(
        name='Gauntlet (PC10)', setname='pc_gntlt', year='1987',
        manufacturer='Tengen / Atari / Nintendo', zip='pc_gntlt.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x20000 bytes-->',
            ('nes-gl-0 prg', '834d1924', 0x20000),
            ('nes-gl-0 prg', '834d1924', 0x20000),
            '',
            '<!--Region: gfx2, Size: 0x10000 bytes-->',
            ('nes-gl-0 chr', '26d819a2', 0x10000),
            ('nes-gl-0 chr', '26d819a2', 0x10000),
        ],
        inst=('u3gl', '57575b92'), security=('security.prm', 'ba7f2e13'), config='80'),
    'Rad Racer II (PC10)': dict(
        name='Rad Racer II (PC10)', setname='pc_radr2', year='1990',
        manufacturer='Square', zip='pc_radr2.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x10000 bytes-->',
            ('qr-u5', 'ab90e397', 0x10000),
            ('qr-u5', 'ab90e397', 0x10000),
            ('qr-u5', 'ab90e397', 0x10000),
            ('qr-u5', 'ab90e397', 0x10000),
            '',
            '<!--Region: gfx2, Size: 0x10000 bytes-->',
            ('qr-u1', '07df55d8', 0x10000),
            ('qr-u1', '07df55d8', 0x10000),
        ],
        inst=('qr-u3', '0c8fea63'), security=('security.prm', '40c4f294'), config='80'),
    # ---------------- gun
    'Duck Hunt (PC10)': dict(
        name='Duck Hunt (PC10)', setname='pc_duckh', year='1984',
        manufacturer='Nintendo', zip='pc_duckh.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('u1', '90ca616d', 0x4000),
            ('u1', '90ca616d', 0x4000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x4000 bytes (but only 0x2000 used)-->',
            ('u2', '4e049e03', 0x2000),
            (106496, '00'),
        ],
        inst=('u3', '2f9ec5c6'), security=('security.prm', '8cd6aad6'), config='08'),
    "Hogan's Alley (PC10)": dict(
        name="Hogan's Alley (PC10)", setname='pc_hgaly', year='1984',
        manufacturer='Nintendo', zip='pc_hgaly.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('ha-u1', '8963ae6e', 0x4000),
            ('ha-u1', '8963ae6e', 0x4000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x4000 bytes (0x2000 used)-->',
            ('ha-u2', '5df42fc4', 0x2000),
            (106496, '00'),
        ],
        inst=('ha-u3', 'a2525180'), security=('security.prm', '5ac61521'), config='08'),
    'Wild Gunman (PC10)': dict(
        name='Wild Gunman (PC10)', setname='pc_wgnmn', year='1984',
        manufacturer='Nintendo', zip='pc_wgnmn.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('wg-u1', '389960db', 0x4000),
            ('wg-u1', '389960db', 0x4000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x4000 bytes (0x2000 used)-->',
            ('wg-u2', 'a5e04856', 0x2000),
            (106496, '00'),
        ],
        inst=('wg-u3', 'da08afe5'), security=('security.prm', 'def015a3'), config='08'),
    # ---------------- standard
    '1942 (PC10)': dict(
        name='1942 (PC10)', setname='pc_1942', year='1985',
        manufacturer='Capcom / Nintendo', zip='pc_1942.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('u1', 'c4e8c04a', 0x8000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x2000 bytes-->',
            ('u2', '03379b76', 0x2000),
            (106496, '00'),
        ],
        inst=('u3', '415b8807'), security=('security.prm', '29893c7f'), config='00'),
    'Balloon Fight (PC10)': dict(
        name='Balloon Fight (PC10)', setname='pc_bfght', year='1984',
        manufacturer='Nintendo', zip='pc_bfght.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('bf-u1', '575ed2fe', 0x4000),
            ('bf-u1', '575ed2fe', 0x4000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x2000 bytes-->',
            ('bf-u2', 'c642a1df', 0x2000),
            (106496, '00'),
        ],
        inst=('bf-u3', 'a9949544'), security=('security.prm', 'be3c42fb'), config='00'),
    'Baseball (PC10)': dict(
        name='Baseball (PC10)', setname='pc_bball', year='1983',
        manufacturer='Nintendo', zip='pc_bball.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('ba-u1', '39d1fa03', 0x4000),
            ('ba-u1', '39d1fa03', 0x4000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x2000 bytes-->',
            ('ba-u2', 'cde71b82', 0x2000),
            (106496, '00'),
        ],
        inst=('ba-u3', '06861a0d'), security=('security.prm', '7940cfc4'), config='00'),
    'Excitebike (PC10)': dict(
        name='Excitebike (PC10)', setname='pc_ebike', year='1984',
        manufacturer='Nintendo', zip='pc_ebike.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('u1eb', '3a94fa0b', 0x4000),
            ('u1eb', '3a94fa0b', 0x4000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x2000 bytes-->',
            ('u2eb', 'e5f72401', 0x2000),
            (106496, '00'),
        ],
        inst=('u3eb', '8ff0e787'), security=('security.prm', 'a0263750'), config='08'),
    'Golf (PC10)': dict(
        name='Golf (PC10)', setname='pc_golf', year='1984',
        manufacturer='Nintendo', zip='pc_golf.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('gf-u1', 'f9622bfa', 0x4000),
            ('gf-u1', 'f9622bfa', 0x4000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x2000 bytes-->',
            ('gf-u2', 'ff6fc790', 0x2000),
            (106496, '00'),
        ],
        inst=('gf-u3', '882dea87'), security=('security.prm', '2cd98ef6'), config='00'),
    'Kung-Fu (PC10)': dict(
        name='Kung-Fu (PC10)', setname='pc_kngfu', year='1985',
        manufacturer='Nintendo', zip='pc_kngfu.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('sx-u1', '0516375e', 0x8000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x2000 bytes-->',
            ('sx-u2', '430b49a4', 0x2000),
            (106496, '00'),
        ],
        inst=('sx-u3', 'ead71b7e'), security=('security.prm', 'a1687f01'), config='08'),
    'Mario Bros. (PC10)': dict(
        name='Mario Bros. (PC10)', setname='pc_mario', year='1983',
        manufacturer='Nintendo', zip='pc_mario.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('ma-u1', '75f6a9f3', 0x4000),
            ('ma-u1', '75f6a9f3', 0x4000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x2000 bytes-->',
            ('ma-u2', '10f77435', 0x2000),
            (106496, '00'),
        ],
        inst=('ma-u3', 'a426c5c0'), security=('security.prm', '79006635'), config='00'),
    'Super Mario Bros. (PC10)': dict(
        name='Super Mario Bros. (PC10)', setname='suprmrio', year='1985',
        manufacturer='Nintendo', zip='pc_smb.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('u1sm', '5cf548d3', 0x8000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx1, Size: 0x4000 bytes-->',
            ('u2sm', '867b51ad', 0x2000),
            (122880, '00'),
        ],
        inst=('u3sm', '4b5f717d'), security=('security.prm', 'bd82d775'), config='08', lf=True),
    'Tennis (PC10)': dict(
        name='Tennis (PC10)', setname='pc_tenis', year='1984',
        manufacturer='Nintendo', zip='pc_tenis.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('te-u1', '8b2e3e81', 0x4000),
            ('te-u1', '8b2e3e81', 0x4000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x2000 bytes-->',
            ('te-u2', '3a34c45b', 0x2000),
            (106496, '00'),
        ],
        inst=('te-u3', '6928e920'), security=('security.prm', 'bcc9a48e'), config='00'),
    'VolleyBall (PC10)': dict(
        name='VolleyBall (PC10)', setname='pc_vball', year='1986',
        manufacturer='Nintendo', zip='pc_vball.zip',
        prg_chr=[
            '<!--Region: prg, Size: 0x8000 bytes-->',
            ('vb-u1', '35226b99', 0x8000),
            (98304, '00'),
            (131072, '00'),
            '<!--Region: gfx2, Size: 0x2000 bytes-->',
            ('vb-u2', '2415dce2', 0x2000),
            (122880, '00'),
        ],
        inst=('vb-u3', '9104354e'), security=('security.prm', 'f701863f'), config='08'),
}


def esc(t):
    return t.replace('&', '&amp;').replace('"', '&quot;').replace("'", '&apos;').replace('<', '&lt;').replace('>', '&gt;')


def find_game(want):
    """GAME_DATA key for a name from MY_GAMES (suffix and case optional)"""
    w = want.strip().lower()
    if w.endswith('.mra'):
        w = w[:-4]
    if w.startswith('pc10 - '):
        w = w[7:]
    for k in GAME_DATA:
        if w in (k.lower(), k.lower().replace(' (pc10)', '')):
            return k
    near = [k for k in GAME_DATA if w.replace(' (pc10)', '') in k.lower()]
    raise SystemExit(f'unknown game "{want}"' + (f'; did you mean: {", ".join(near)}' if near else ''))


def prg_chr_size(g):
    return sum(p[2] if len(p) == 3 else p[0] for p in g['prg_chr'] if not isinstance(p, str))


def inst_patches(g, base, label=''):
    """<patch> lines for the instruction ROM (index 2), game at base"""
    if 'patches' not in g:
        return []
    L = []
    for off, data, why in g['patches']:
        L.append(f'        <!--{label}{why}-->')
        L.append(f'        <patch offset="{base + off:#x}">{data}</patch>')
    return L


def security_single(g):
    """index 3 of a single-game MRA"""
    z = g['zip']
    if len(g['security']) == 3:              # raw RP5H01 dump: use the converted bytes
        name, crc, data = g['security']
        return ['    <rom index="3">',
                '        <!--Region: security, Size: 0x10 bytes-->',
                f'        <!--{name} in {z} is a raw RP5H01 dump (every byte inverted and bit-reversed',
                "            compared with the other games' security.prm).-->",
                f'        <!--<part crc="{crc}" name="{name}"/>-->',
                f'        <part>{data}</part>',
                '    </rom>']
    return [f'    <rom index="3" zip="{z}">',
            '        <!--Region: security, Size: 0x10 bytes-->',
            f'        <part crc="{g["security"][1]}" name="{g["security"][0]}"/>',
            '    </rom>']


def single_mra(g):
    """exactly the _Playchoice3 single-game MRA"""
    z = g['zip']
    L = ['<misterromdescription>',
         f'    <name>{g["name"]}</name>',
         f'    <setname>{g["setname"]}</setname>',
         f'    <year>{g["year"]}</year>',
         f'    <manufacturer>{g["manufacturer"]}</manufacturer>',
         '    <rbf>PC10</rbf>',
         '    <rotation>horizontal</rotation>',
         '    <mameversion>277</mameversion>',
         '',
         BIOS,
         '',
         f'    <rom index="1" zip="{z}">']
    for p in g['prg_chr']:
        if isinstance(p, str):
            L.append(f'        {p}' if p else '')
        elif len(p) == 3:
            L.append(f'        <part crc="{p[1]}" name="{p[0]}"/>')
        else:
            L.append(f'        <part repeat="{p[0]}">{p[1]}</part>')
    L += ['    </rom>',
          '',
          f'    <rom index="2" zip="{z}">',
          '        <!--Region: instructions, Size: 0x2000 bytes-->',
          f'        <part crc="{g["inst"][1]}" name="{g["inst"][0]}"/>',
          ] + inst_patches(g, 0) + [
          '    </rom>',
          '',
          ] + security_single(g) + [
          '',
          '    <rom index="4">',
          f'        <part>{g["config"]}</part>',
          '    </rom>',
          '</misterromdescription>']
    eol = '\n' if g.get('lf') else '\r\n'      # as the existing single-game MRA
    return ('\n'.join(L) + '\n').replace('\n', eol), eol


def multi_mra(games, title):
    """the 2-10 game layout (as mras/make_pc10_multi_mra.py makes it)"""
    L = ['<misterromdescription>',
         f'    <name>{title}</name>',
         '    <setname>playch10</setname>',
         '    <year>1986</year>',
         '    <manufacturer>Nintendo</manufacturer>',
         '    <rbf>PC10</rbf>',
         '    <rotation>horizontal</rotation>',
         '    <mameversion>277</mameversion>',
         '',
         '    <!-- Cartridge slots:']
    for n, g in enumerate(games):
        L.append(f'         {n + 1:2d}  {g["name"]}')
    L += ['    -->', '', BIOS, '',
          '    <!-- PRG / CHR: slot n at n * 0x80000 (PRG at +0, CHR at +0x40000) -->',
          '    <rom index="1">']
    for n, g in enumerate(games):
        size = prg_chr_size(g)
        assert size <= SLOT, (g['name'], hex(size))
        L.append(f'        <!-- slot {n + 1}: {g["name"]}, {size:#x} bytes -->')
        for p in g['prg_chr']:
            if isinstance(p, str):
                continue
            if len(p) == 3:
                L.append(f'        <part zip="{g["zip"]}" crc="{p[1]}" name="{esc(p[0])}"/>')
            else:
                L.append(f'        <part repeat="{p[0]}">{p[1]}</part>')
        if size < SLOT:
            L.append(f'        <part repeat="{SLOT - size}">00</part>')
    L += ['    </rom>', '',
          '    <!-- instruction ROMs: slot n at n * 0x2000 -->',
          '    <rom index="2">']
    L += [f'        <part zip="{g["zip"]}" crc="{g["inst"][1]}" name="{esc(g["inst"][0])}"/>' for g in games]
    for n, g in enumerate(games):
        L += inst_patches(g, n * 0x2000, f'slot {n + 1}: ')
    L += ['    </rom>', '',
          '    <!-- security PROMs: slot n at n * 0x10 -->',
          '    <rom index="3">']
    #L += [f'        <part zip="{g["zip"]}" crc="{g["security"][1]}" name="{esc(g["security"][0])}"/>' for g in games]
    for g in games:
        if len(g['security']) == 3:          # raw RP5H01 dump: use the converted bytes
            L.append(f'        <!-- {g["name"]}: {g["security"][0]} converted (raw RP5H01 dump) -->')
            L.append(f'        <part>{g["security"][2]}</part>')
        else:
            L.append(f'        <part zip="{g["zip"]}" crc="{g["security"][1]}" name="{esc(g["security"][0])}"/>')
    L += ['    </rom>', '',
          '    <!-- config bytes {mapper, mirroring, 000}: slot n at n -->',
          '    <rom index="4">',
          f'        <part>{" ".join(g["config"] for g in games)}</part>',
          '    </rom>',
          '</misterromdescription>', '']
    return '\n'.join(L), '\n'


def make(names, out_dir=None, multi_name=None):
    """write the MRA for 1-10 games; returns its path"""
    if not 1 <= len(names) <= 10:
        raise SystemExit(f'pick 1 to 10 games, not {len(names)}')
    keys = [find_game(n) for n in names]
    games = [GAME_DATA[k] for k in keys]
    out_dir = out_dir or os.path.dirname(os.path.abspath(__file__))
    if len(games) == 1:
        text, _ = single_mra(games[0])
        fname = 'PC10 - ' + keys[0].replace(' (PC10)', '') + '.mra'
    else:
        title = multi_name or f'PC10 ({len(games)} games)'
        text, _ = multi_mra(games, title)
        fname = title + '.mra'
    path = os.path.join(out_dir, fname)
    with open(path, 'w', encoding='utf-8', newline='') as f:
        f.write(text)
    return path, keys


def main():
    names = sys.argv[1:] or MY_GAMES
    path, keys = make(names, OUT_DIR, MULTI_NAME)
    print('wrote', path)
    for n, k in enumerate(keys):
        g = GAME_DATA[k]
        print(f'  slot {n + 1:2d}  config {g["config"]}  {g["name"]}')


if __name__ == '__main__':
    main()
