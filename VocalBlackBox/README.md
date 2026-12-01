# Vocal BlackBox

Tube vocal channel strip by Herigama Audio (AU / VST3).

Signal flow: PRE → COMP → EQ → DE-ESS → OUT.

- **Preamp**: GAIN (10–60, 50 = +1.2 dB through), DRIVE (+10 dB into the tube stage, level-matched), LO CUT 80 Hz, Ø phase, PAD −20 dB. Input transformer with low-frequency odd harmonics and a tube stage with 2nd harmonic and soft clipping.
- **Compressor**: threshold, ratio, makeup, attack, release, mix, IN. Soft knee, half-wave peak detector, two-stage release.
- **EQ**: LOW (broad peak or SHELF), LOW MID and HIGH MID (with Q), HIGH (broad peak or SHELF), EQ IN.
- **De-esser**: FREQUENCY 3–12 kHz, AMOUNT, LISTEN (hear the sidechain).
- **Output** with VU meter (IN / GR / OUT; 0 VU = −18 dBFS sine) and POWER (bypass).

The tone and dynamics constants were fitted to test-tone measurements (static curves, harmonics, frequency response and attack/release).

Controls: drag knobs up/down (Shift = fine), scroll, double-click to reset. Drag the bottom-right corner to resize.

## Install

- **Mac**: run `VocalBlackBox-x.y.z-Mac.pkg`, or copy the plugins from the .zip to `/Library/Audio/Plug-Ins/Components` and `/Library/Audio/Plug-Ins/VST3`. The plugins are ad-hoc signed: if macOS blocks them, allow them in System Settings › Privacy & Security.
- **Windows**: copy `Vocal BlackBox.vst3` to `C:\Program Files\Common Files\VST3`.
