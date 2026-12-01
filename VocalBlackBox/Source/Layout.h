// generated from the panel layout — native coordinates of the 4152 x 976 panel
#pragma once

namespace vbb::layout {
constexpr float kW = 4152, kH = 976;
constexpr int kFrames = 128;

struct Knob { const char* label; const char* id; const char* res; float x, y, size, ox, oy, r; };
inline const Knob knobs[] = {
  {"GAIN", "gain", "knob_00_jpg", 100.0f, 250.0f, 280.0f, 240.5f, 389.5f, 131.5f},
  {"THRESHOLD", "thresh", "knob_01_jpg", 823.0f, 199.0f, 182.0f, 913.5f, 290.5f, 84.3f},
  {"RATIO", "ratio", "knob_02_jpg", 1081.0f, 199.0f, 166.0f, 1163.5f, 281.5f, 76.2f},
  {"MAKEUP", "makeup", "knob_03_jpg", 1348.0f, 200.0f, 176.0f, 1436.5f, 288.5f, 81.9f},
  {"ATTACK", "attack", "knob_04_jpg", 818.0f, 492.0f, 184.0f, 909.5f, 583.5f, 85.5f},
  {"RELEASE", "release", "knob_05_jpg", 1081.0f, 491.0f, 182.0f, 1172.5f, 582.5f, 84.4f},
  {"MIX", "mix", "knob_06_jpg", 1341.0f, 493.0f, 182.0f, 1432.5f, 584.5f, 84.6f},
  {"LOW GAIN", "lowgain", "knob_07_jpg", 1720.0f, 154.0f, 168.0f, 1803.5f, 238.5f, 77.3f},
  {"LOW MID GAIN", "lmgain", "knob_08_jpg", 1996.0f, 154.0f, 176.0f, 2083.5f, 242.5f, 81.7f},
  {"HIGH MID GAIN", "hmgain", "knob_09_jpg", 2279.0f, 157.0f, 174.0f, 2366.5f, 244.5f, 80.3f},
  {"HIGH GAIN", "highgain", "knob_10_jpg", 2564.0f, 154.0f, 176.0f, 2651.5f, 241.5f, 81.0f},
  {"LOW FREQ", "lowfreq", "knob_11_jpg", 1729.0f, 413.0f, 146.0f, 1802.5f, 485.5f, 66.3f},
  {"LOW MID FREQ", "lmfreq", "knob_12_jpg", 2016.0f, 418.0f, 136.0f, 2083.5f, 486.5f, 61.1f},
  {"HIGH MID FREQ", "hmfreq", "knob_13_jpg", 2294.0f, 416.0f, 148.0f, 2367.5f, 490.5f, 67.2f},
  {"HIGH FREQ", "highfreq", "knob_14_jpg", 2578.0f, 416.0f, 148.0f, 2652.5f, 490.5f, 67.1f},
  {"LOW MID Q", "lmq", "knob_15_jpg", 2034.0f, 650.0f, 104.0f, 2085.5f, 701.5f, 45.9f},
  {"HIGH MID Q", "hmq", "knob_16_jpg", 2315.0f, 649.0f, 106.0f, 2368.5f, 701.5f, 46.2f},
  {"DE-ESS FREQ", "dsfreq", "knob_17_jpg", 2972.0f, 138.0f, 172.0f, 3057.5f, 223.5f, 79.5f},
  {"DE-ESS AMOUNT", "dsamount", "knob_18_jpg", 2973.0f, 429.0f, 174.0f, 3060.5f, 515.5f, 80.7f},
  {"OUTPUT", "output", "knob_19_jpg", 3492.0f, 522.0f, 192.0f, 3588.0f, 618.0f, 89.8f},
};

struct Button { const char* label; const char* id; const char* res; float x, y, w, h, fx0, fy0, fx1, fy1; };
inline const Button buttons[] = {
  {"COMP IN", "compin", "btn_00_jpg", 1075.f, 714.f, 146.f, 109.f, 1093.f, 732.f, 1203.f, 805.f},
  {"EQ IN", "eqin", "btn_01_jpg", 2602.f, 18.f, 172.f, 92.f, 2620.f, 36.f, 2756.f, 92.f},
  {"LOW SHELF", "lowshelf", "btn_02_jpg", 1714.f, 658.f, 175.f, 112.f, 1732.f, 676.f, 1871.f, 752.f},
  {"HIGH SHELF", "highshelf", "btn_03_jpg", 2567.f, 658.f, 173.f, 112.f, 2585.f, 676.f, 2722.f, 752.f},
  {"LISTEN", "listen", "btn_04_jpg", 2974.f, 694.f, 174.f, 106.f, 2992.f, 712.f, 3130.f, 782.f},
  {"METER IN", "meter:0", "btn_05_jpg", 3759.f, 510.f, 173.f, 98.f, 3777.f, 528.f, 3914.f, 590.f},
  {"METER GR", "meter:1", "btn_06_jpg", 3759.f, 586.f, 173.f, 98.f, 3777.f, 604.f, 3914.f, 666.f},
  {"METER OUT", "meter:2", "btn_07_jpg", 3759.f, 661.f, 173.f, 98.f, 3777.f, 679.f, 3914.f, 741.f},
  {"DRIVE", "drive", "btn_08_jpg", 389.f, 184.f, 161.f, 119.f, 407.f, 202.f, 532.f, 285.f},
  {"LO CUT", "locut", "btn_09_jpg", 534.f, 184.f, 163.f, 120.f, 552.f, 202.f, 679.f, 286.f},
  {"PHASE", "phase", "btn_10_jpg", 388.f, 321.f, 161.f, 116.f, 406.f, 339.f, 531.f, 419.f},
  {"PAD", "pad", "btn_11_jpg", 534.f, 321.f, 164.f, 117.f, 552.f, 339.f, 680.f, 420.f},
};

struct Led { float x, y, w, h; };
inline const Led grLeds[] = {{883.f, 79.f, 39.f, 19.f}, {932.f, 79.f, 39.f, 19.f}, {980.f, 79.f, 39.f, 19.f}, {1029.f, 79.f, 39.f, 19.f}, {1077.f, 79.f, 39.f, 19.f}, {1126.f, 79.f, 39.f, 19.f}, {1175.f, 79.f, 39.f, 19.f}, {1223.f, 79.f, 39.f, 19.f}, {1272.f, 79.f, 39.f, 19.f}, {1320.f, 79.f, 39.f, 19.f}, {1369.f, 79.f, 39.f, 19.f}, {1418.f, 79.f, 39.f, 19.f}, {1466.f, 79.f, 39.f, 19.f}, {1515.f, 79.f, 39.f, 19.f}};
inline const Led dsLeds[] = {{3292.f, 603.f, 33.f, 16.f}, {3292.f, 576.f, 33.f, 16.f}, {3292.f, 548.f, 33.f, 16.f}, {3292.f, 521.f, 33.f, 16.f}, {3292.f, 494.f, 33.f, 16.f}, {3292.f, 466.f, 33.f, 16.f}, {3292.f, 439.f, 33.f, 16.f}, {3292.f, 412.f, 33.f, 16.f}, {3292.f, 385.f, 33.f, 16.f}, {3292.f, 357.f, 33.f, 16.f}};
inline const unsigned dsColours[] = {0xfff084ea, 0xfff084ea, 0xfff084ea, 0xfff084ea, 0xffaa5aff, 0xffaa5aff, 0xffaa5aff, 0xffff4646, 0xffff4646, 0xffff4646};
constexpr float powerX = 4093, powerY = 891, powerR = 34;
constexpr float vuX = 3691.0f, vuY = 314.5f, vuR0 = 34.f, vuR1 = 204.f;
constexpr float humpX = 3630, humpY = 270, humpW = 130, humpH = 60;
inline const float vuMarksDb[] = {-20.f, -10.f, -7.f, -5.f, -3.f, -2.f, -1.f, 0.f, 1.f, 2.f, 3.f};
inline const float vuMarksDeg[] = {-41.9f, -34.7f, -27.5f, -18.9f, -8.2f, -1.9f, 5.3f, 13.5f, 24.0f, 34.0f, 43.7f};
}
