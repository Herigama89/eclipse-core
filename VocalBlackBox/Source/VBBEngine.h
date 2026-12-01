// Vocal BlackBox — DSP engine (no framework dependencies so it can be tested offline).
// Signal flow: PAD / PHASE / LO CUT -> input transformer -> tube preamp (GAIN, DRIVE)
//              -> compressor -> 4-band EQ -> de-esser -> OUTPUT
// Constants marked "fit" were measured from the reference channel strip with test tones.
#pragma once
#include <cmath>
#include <algorithm>
#include <array>

namespace vbb {

constexpr double kPi = 3.14159265358979323846;

inline double dbToGain(double db) { return std::pow(10.0, db / 20.0); }
inline double gainToDb(double g)  { return 20.0 * std::log10(std::max(g, 1e-12)); }

struct Biquad {
    double b0 = 1, b1 = 0, b2 = 0, a1 = 0, a2 = 0;
    double z1[2] = {0, 0}, z2[2] = {0, 0};
    void reset() { z1[0] = z1[1] = z2[0] = z2[1] = 0; }
    void setRaw(double B0, double B1, double B2, double A0, double A1, double A2) {
        b0 = B0 / A0; b1 = B1 / A0; b2 = B2 / A0; a1 = A1 / A0; a2 = A2 / A0;
    }
    void identity() { b0 = 1; b1 = b2 = a1 = a2 = 0; }
    inline double process(double x, int ch) {
        double y = b0 * x + z1[ch];
        z1[ch] = b1 * x - a1 * y + z2[ch];
        z2[ch] = b2 * x - a2 * y;
        return y;
    }
    // RBJ cookbook designs
    void peak(double sr, double f0, double gainDb, double Q) {
        f0 = std::min(f0, sr * 0.49);
        double A = std::pow(10.0, gainDb / 40.0), w = 2 * kPi * f0 / sr, al = std::sin(w) / (2 * Q), c = std::cos(w);
        setRaw(1 + al * A, -2 * c, 1 - al * A, 1 + al / A, -2 * c, 1 - al / A);
    }
    void lowShelf(double sr, double f0, double gainDb, double S = 0.8) {
        double A = std::pow(10.0, gainDb / 40.0), w = 2 * kPi * f0 / sr, c = std::cos(w), s = std::sin(w);
        double al = s / 2 * std::sqrt((A + 1 / A) * (1 / S - 1) + 2), sq = 2 * std::sqrt(A) * al;
        setRaw(A * ((A + 1) - (A - 1) * c + sq), 2 * A * ((A - 1) - (A + 1) * c), A * ((A + 1) - (A - 1) * c - sq),
               (A + 1) + (A - 1) * c + sq, -2 * ((A - 1) + (A + 1) * c), (A + 1) + (A - 1) * c - sq);
    }
    void highShelf(double sr, double f0, double gainDb, double S = 0.8) {
        f0 = std::min(f0, sr * 0.45);
        double A = std::pow(10.0, gainDb / 40.0), w = 2 * kPi * f0 / sr, c = std::cos(w), s = std::sin(w);
        double al = s / 2 * std::sqrt((A + 1 / A) * (1 / S - 1) + 2), sq = 2 * std::sqrt(A) * al;
        setRaw(A * ((A + 1) + (A - 1) * c + sq), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - sq),
               (A + 1) - (A - 1) * c + sq, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - sq);
    }
    void highPass(double sr, double f0, double Q = 0.70710678) {
        double w = 2 * kPi * f0 / sr, al = std::sin(w) / (2 * Q), c = std::cos(w);
        setRaw((1 + c) / 2, -(1 + c), (1 + c) / 2, 1 + al, -2 * c, 1 - al);
    }
};

struct OnePole {   // y += a (x - y)
    double a = 0, y[2] = {0, 0};
    void lowPass(double sr, double fc) { a = 1 - std::exp(-2 * kPi * fc / sr); }
    void reset() { y[0] = y[1] = 0; }
    inline double process(double x, int ch) { y[ch] += a * (x - y[ch]); return y[ch]; }
};

struct Params {
    // preamp
    double gainDb = 50;        // 10..60 "mic pre gain"; 50 = reference default (+1.2 dB through)
    bool drive = false, loCut = false, phase = false, pad = false;
    // compressor
    bool compIn = true;
    double thresholdDb = -8.2, ratio = 3.0, makeupDb = 0, attackMs = 28, releaseMs = 500, mix = 1.0;
    // EQ
    bool eqIn = true, lowShelf = false, highShelf = false;
    double lowGain = 0, lowFreq = 70;
    double lmGain = 0, lmFreq = 400, lmQ = 0.8;
    double hmGain = 0, hmFreq = 1500, hmQ = 0.8;
    double highGain = 0, highFreq = 12000;
    // de-esser
    double dsFreq = 6000, dsAmount = 0; bool dsListen = false;
    // output
    double outputDb = 0;
    bool power = true;
};

class Engine {
public:
    // meters (read by the UI)
    double meterIn = 0, meterOut = 0, meterGrDb = 0, meterDsDb = 0;

    void prepare(double sampleRate) {
        sr = sampleRate;
        dcIn.highPass(sr, 2.0, 0.5);
        dcTube.highPass(sr, 5.0, 0.5);
        xfmrFlux.lowPass(sr, 20.0);                 // fit: LF 3rd harmonic rises 12 dB/oct below ~200 Hz
        hfRoll.highShelf(sr, 15000, -0.25, 0.5);    // fit: -0.2 dB at 18 kHz
        lastP.gainDb = -999;                        // force coefficient update
        reset();
    }
    void reset() {
        for (Biquad* b : {&dcIn, &dcTube, &hfRoll, &loCut, &eqL, &eqLM, &eqHM, &eqH, &dsBand, &dsSide1, &dsSide2}) b->reset();
        xfmrFlux.reset();
        grDb = grSlow = dsGr = 0; env = 0; vuIn = vuOut = 0;
    }

    void update(const Params& p) {
        P = p;
        const bool f = (lastP.gainDb == -999);
        if (f || p.loCut != lastP.loCut) loCut.highPass(sr, 80.0);
        if (f || p.lowGain != lastP.lowGain || p.lowFreq != lastP.lowFreq || p.lowShelf != lastP.lowShelf) {
            // fit: reference low band is a broad peak, Q 0.41, gain x1.064
            if (p.lowShelf) eqL.lowShelf(sr, p.lowFreq, p.lowGain);
            else eqL.peak(sr, p.lowFreq * 1.03, p.lowGain * 1.064, 0.41);
        }
        if (f || p.lmGain != lastP.lmGain || p.lmFreq != lastP.lmFreq || p.lmQ != lastP.lmQ) eqLM.peak(sr, p.lmFreq, p.lmGain, p.lmQ);
        if (f || p.hmGain != lastP.hmGain || p.hmFreq != lastP.hmFreq || p.hmQ != lastP.hmQ)
            eqHM.peak(sr, p.hmFreq * 0.99, p.hmGain * (p.hmGain < 0 ? 1.186 : 1.0), p.hmQ);   // fit: dip -10 -> -11.9
        if (f || p.highGain != lastP.highGain || p.highFreq != lastP.highFreq || p.highShelf != lastP.highShelf) {
            if (p.highShelf) eqH.highShelf(sr, p.highFreq, p.highGain);
            else eqH.peak(sr, p.highFreq * 0.892, p.highGain * 0.963, 0.53);                 // fit: "12k" peaks at 10.7k, Q 0.53
        }
        if (f || p.dsFreq != lastP.dsFreq) {
            {   // first-order sidechain high-pass at the selected frequency (fit: 1 kHz at -12 dBFS still triggers)
                const double k = std::tan(kPi * std::min(p.dsFreq, sr * 0.45) / sr);
                dsSide1.setRaw(1, -1, 0, 1 + k, k - 1, 0);
                dsSide2.identity();
            }
        }
        gTube = dbToGain((p.gainDb - 50.0) * 1.02 + 1.2);  // fit: 50 -> +1.2 dB, 60 -> +11.4 dB
        const double ge = p.gainDb + (p.drive ? 10.0 : 0.0);
        a2 = 1.07e-3 * std::pow(10.0, 0.376 * (ge - 50.0) / 20.0);   // fit: H2 -82 dBc @ -17 dBFS (50), -68 dBc @ -7 (60)
        driveIn = p.drive ? dbToGain(10.0) : 1.0;
        lastP = p;
    }

    // process one block of stereo (or mono when R == nullptr) audio in place
    void process(float* L, float* R, int n) {
        const int nch = R ? 2 : 1;
        float* ch[2] = {L, R};
        const double tA = std::exp(-1.0 / (std::max(P.attackMs, 0.05) * 1e-3 * sr));
        const double tR = std::exp(-1.0 / (std::max(P.releaseMs, 5.0) * 1e-3 * sr));
        const double relS = std::max(P.releaseMs, 5.0) * 1e-3;
        const double tRs = std::exp(-1.0 / (std::min(relS * 20.0, relS + 1.5) * sr));   // slow tail (fit)
        const double tEnv = std::exp(-1.0 / (std::clamp(0.2 * relS, 0.005, 0.05) * sr));
        const double dsA = std::exp(-1.0 / (0.0008 * sr)), dsR = std::exp(-1.0 / (0.45 * sr));
        const double vuC = std::exp(-1.0 / (0.065 * sr));
        const double slope = 1.0 - 1.0 / std::max(P.ratio, 1.0), W = 3.0;
        const double makeup = dbToGain(P.makeupDb), outG = dbToGain(P.outputDb);
        const double inTrim = (P.pad ? 0.1 : 1.0) * (P.phase ? -1.0 : 1.0);
        const double dsT = -32.4 + (10.0 - P.dsAmount) * 3.5;   // fit: amount 10 -> -32.4 dBFS sidechain threshold
        const double dsCenter = P.dsFreq * 0.76;                  // fit: "6K" band centred at 4.56 kHz
        double peakIn = 0, peakOut = 0;
        for (int i = 0; i < n; ++i) {
            double x[2] = {0, 0};
            for (int c = 0; c < nch; ++c) x[c] = ch[c][i];
            if (!P.power) { continue; }
            // ---- preamp ----
            double lvlIn = 0;
            for (int c = 0; c < nch; ++c) {
                double v = x[c] * inTrim;
                if (P.loCut) v = loCut.process(v, c);
                v = dcIn.process(v, c);
                lvlIn = std::max(lvlIn, std::abs(v));
                // input transformer: core flux ~ integral of the signal; odd distortion grows at low frequency
                const double phi = xfmrFlux.process(v, c) * 2.5;
                v += 0.369 / 6.25 * phi * std::abs(phi);
                // tube stage
                double u = v * gTube * driveIn;
                u = softClip(u) / driveIn;
                x[c] = u;
            }
            // ---- compressor (half-wave peak detector, soft knee, log-domain ballistics) ----
            if (P.compIn) {
                double pk = 0;
                for (int c = 0; c < nch; ++c) pk = std::max(pk, x[c]);   // positive half only (fit: even ripple products)
                env = std::max(pk, env * tEnv);
                const double L = gainToDb(env), d = L - P.thresholdDb;
                double target = 0;
                if (2 * d >= W) target = slope * d;
                else if (2 * d > -W) target = slope * (d + W / 2) * (d + W / 2) / (2 * W);
                if (target > grDb) { grDb = target + (grDb - target) * tA; grSlow = std::max(grSlow, grDb); }
                else {
                    grDb = target + (grDb - target) * tR;
                    grSlow = target + (grSlow - target) * tRs;
                }
                double gr = std::max(grDb, 0.92 * grDb + 0.08 * grSlow);
                if (gr > 17.0) gr = 17.0 + 2.0 * std::tanh((gr - 17.0) / 2.0);   // fit: reduction tops out near 19 dB
                meterGrDb = gr;
                const double g = dbToGain(-gr) * makeup;
                for (int c = 0; c < nch; ++c) x[c] = P.mix * x[c] * g + (1.0 - P.mix) * x[c];
            } else { meterGrDb = 0; }
            // ---- output amplifier: tube 2nd harmonic follows the compressed level (fit) ----
            for (int c = 0; c < nch; ++c) {
                double u = x[c] * driveIn;
                u = u + a2 * u * u;
                x[c] = hfRoll.process(dcTube.process(u / driveIn, c), c);
            }
            // ---- EQ ----
            if (P.eqIn)
                for (int c = 0; c < nch; ++c) x[c] = eqH.process(eqHM.process(eqLM.process(eqL.process(x[c], c), c), c), c);
            // ---- de-esser: sidechain high-pass drives a dynamic band cut ----
            if (P.dsAmount > 0.01 || P.dsListen) {
                double side[2] = {0, 0}, sp = 0;
                for (int c = 0; c < nch; ++c) { side[c] = dsSide2.process(dsSide1.process(x[c], c), c); sp = std::max(sp, std::abs(side[c])); }
                const double L = gainToDb(sp);
                const double tgt = std::clamp(4.0 * (L - dsT), 0.0, 17.4);   // fit: steep, nearly gating
                dsGr = tgt > dsGr ? tgt + (dsGr - tgt) * dsA : tgt + (dsGr - tgt) * dsR;
                meterDsDb = P.dsAmount > 0.01 ? dsGr : 0;
                if (std::abs(dsGr - dsSet) > 0.05 || dsCenter != dsSetF) { dsBand.peak(sr, dsCenter, -dsGr, 0.86); dsSet = dsGr; dsSetF = dsCenter; }
                for (int c = 0; c < nch; ++c) {
                    const double y = dsBand.process(x[c], c);
                    x[c] = P.dsListen ? side[c] : (P.dsAmount > 0.01 ? y : x[c]);
                }
            } else meterDsDb = 0;
            for (int c = 0; c < nch; ++c) { x[c] *= outG; ch[c][i] = (float) x[c]; peakOut = std::max(peakOut, std::abs(x[c])); }
            peakIn = std::max(peakIn, lvlIn);
            vuIn = std::max(lvlIn, vuIn * vuC); vuOut = std::max(std::abs(x[0]), vuOut * vuC);
        }
        meterIn = vuIn; meterOut = vuOut;
        (void) peakIn; (void) peakOut;
    }

private:
    static inline double softClip(double u) {   // fit: tube stage clips softly above about +8 dBFS
        const double k = u > 0 ? 2.4 : 2.15, c = u > 0 ? 3.25 : 2.95, a = std::abs(u);   // slight asymmetry -> even products
        if (a <= k) return u;
        return std::copysign(k + (c - k) * std::tanh((a - k) / (c - k)), u);
    }
    double sr = 48000;
    Params P, lastP;
    Biquad dcIn, dcTube, hfRoll, loCut, eqL, eqLM, eqHM, eqH, dsBand, dsSide1, dsSide2;
    OnePole xfmrFlux;
    double gTube = 1, a2 = 1e-3, driveIn = 1;
    double grDb = 0, grSlow = 0, env = 0, dsGr = 0, dsSet = -1, dsSetF = 0, vuIn = 0, vuOut = 0;
};

} // namespace vbb
