#include "PluginProcessor.h"
#include "PluginEditor.h"

namespace {
using Range = juce::NormalisableRange<float>;

Range logRange(float lo, float hi) {
    return Range(lo, hi,
        [](float a, float b, float v) { return a * std::pow(b / a, v); },
        [](float a, float b, float x) { return std::log(x / a) / std::log(b / a); },
        [](float, float, float x) { return x; });
}
juce::String hz(float v, int) { return v >= 1000.f ? juce::String(v / 1000.f, v >= 10000.f ? 1 : 2) + " kHz" : juce::String(juce::roundToInt(v)) + " Hz"; }
juce::String db(float v, int) { return (v > 0 ? "+" : "") + juce::String(v, 1) + " dB"; }
juce::String ms(float v, int) { return (v < 10.f ? juce::String(v, 1) : juce::String(juce::roundToInt(v))) + " ms"; }

void addFloat(juce::AudioProcessorValueTreeState::ParameterLayout& l, const char* id, const char* name, Range r, float def,
              std::function<juce::String(float, int)> txt) {
    l.add(std::make_unique<juce::AudioParameterFloat>(juce::ParameterID { id, 1 }, name, r, def,
        juce::AudioParameterFloatAttributes().withStringFromValueFunction(std::move(txt))));
}
void addBool(juce::AudioProcessorValueTreeState::ParameterLayout& l, const char* id, const char* name, bool def) {
    l.add(std::make_unique<juce::AudioParameterBool>(juce::ParameterID { id, 1 }, name, def));
}
} // namespace

juce::AudioProcessorValueTreeState::ParameterLayout VocalBlackBoxProcessor::createLayout() {
    juce::AudioProcessorValueTreeState::ParameterLayout l;
    // preamp
    addFloat(l, "gain", "Gain", Range(10.f, 60.f), 50.f, [](float v, int) { return juce::String(v, 1) + " dB"; });
    addBool(l, "drive", "Drive", false);
    addBool(l, "locut", "Lo Cut 80 Hz", false);
    addBool(l, "phase", "Phase", false);
    addBool(l, "pad", "Pad -20 dB", false);
    // compressor
    addBool(l, "compin", "Comp In", true);
    addFloat(l, "thresh", "Threshold", Range(-40.f, 0.f), -8.2f, db);
    addFloat(l, "ratio", "Ratio", logRange(1.5f, 20.f), 3.0f, [](float v, int) { return juce::String(v, 1) + ":1"; });
    addFloat(l, "makeup", "Makeup", Range(0.f, 20.f), 0.f, db);
    addFloat(l, "attack", "Attack", logRange(0.1f, 80.f), 28.f, ms);
    addFloat(l, "release", "Release", logRange(50.f, 2000.f), 500.f, ms);
    addFloat(l, "mix", "Mix", Range(0.f, 100.f), 100.f, [](float v, int) { return juce::String(juce::roundToInt(v)) + "%"; });
    // EQ
    addBool(l, "eqin", "EQ In", true);
    addBool(l, "lowshelf", "Low Shelf", false);
    addBool(l, "highshelf", "High Shelf", false);
    addFloat(l, "lowgain", "Low Gain", Range(-15.f, 15.f), 0.f, db);
    addFloat(l, "lowfreq", "Low Freq", logRange(30.f, 400.f), 70.f, hz);
    addFloat(l, "lmgain", "Low Mid Gain", Range(-15.f, 15.f), 0.f, db);
    addFloat(l, "lmfreq", "Low Mid Freq", logRange(120.f, 2000.f), 400.f, hz);
    addFloat(l, "lmq", "Low Mid Q", logRange(0.3f, 4.f), 0.8f, [](float v, int) { return "Q " + juce::String(v, 2); });
    addFloat(l, "hmgain", "High Mid Gain", Range(-15.f, 15.f), 0.f, db);
    addFloat(l, "hmfreq", "High Mid Freq", logRange(600.f, 8000.f), 1500.f, hz);
    addFloat(l, "hmq", "High Mid Q", logRange(0.3f, 4.f), 0.8f, [](float v, int) { return "Q " + juce::String(v, 2); });
    addFloat(l, "highgain", "High Gain", Range(-15.f, 15.f), 0.f, db);
    addFloat(l, "highfreq", "High Freq", logRange(2000.f, 20000.f), 12000.f, hz);
    // de-esser
    addFloat(l, "dsfreq", "De-Ess Freq", logRange(3000.f, 12000.f), 6000.f, hz);
    addFloat(l, "dsamount", "De-Ess Amount", Range(0.f, 10.f), 0.f, [](float v, int) { return juce::String(v, 1); });
    addBool(l, "listen", "De-Ess Listen", false);
    // output
    addFloat(l, "output", "Output", Range(-24.f, 12.f), 0.f, db);
    l.add(std::make_unique<juce::AudioParameterChoice>(juce::ParameterID { "meter", 1 }, "Meter", juce::StringArray { "In", "GR", "Out" }, 2));
    addBool(l, "power", "Power", true);
    return l;
}

VocalBlackBoxProcessor::VocalBlackBoxProcessor()
    : AudioProcessor(BusesProperties().withInput("Input", juce::AudioChannelSet::stereo(), true)
                                      .withOutput("Output", juce::AudioChannelSet::stereo(), true)),
      apvts(*this, nullptr, "VocalBlackBox", createLayout()) {}

bool VocalBlackBoxProcessor::isBusesLayoutSupported(const BusesLayout& layouts) const {
    const auto out = layouts.getMainOutputChannelSet();
    if (out != juce::AudioChannelSet::mono() && out != juce::AudioChannelSet::stereo()) return false;
    return layouts.getMainInputChannelSet() == out;
}

void VocalBlackBoxProcessor::prepareToPlay(double sampleRate, int samplesPerBlock) {
    engine.prepare(sampleRate);
    work.setSize(2, samplesPerBlock);
    readParams();
    engine.update(params);
}

void VocalBlackBoxProcessor::readParams() {
    auto f = [this](const char* id) { return (double) apvts.getRawParameterValue(id)->load(); };
    auto b = [this](const char* id) { return apvts.getRawParameterValue(id)->load() > 0.5f; };
    params.gainDb = f("gain"); params.drive = b("drive"); params.loCut = b("locut"); params.phase = b("phase"); params.pad = b("pad");
    params.compIn = b("compin"); params.thresholdDb = f("thresh"); params.ratio = f("ratio"); params.makeupDb = f("makeup");
    params.attackMs = f("attack"); params.releaseMs = f("release"); params.mix = f("mix") / 100.0;
    params.eqIn = b("eqin"); params.lowShelf = b("lowshelf"); params.highShelf = b("highshelf");
    params.lowGain = f("lowgain"); params.lowFreq = f("lowfreq");
    params.lmGain = f("lmgain"); params.lmFreq = f("lmfreq"); params.lmQ = f("lmq");
    params.hmGain = f("hmgain"); params.hmFreq = f("hmfreq"); params.hmQ = f("hmq");
    params.highGain = f("highgain"); params.highFreq = f("highfreq");
    params.dsFreq = f("dsfreq"); params.dsAmount = f("dsamount"); params.dsListen = b("listen");
    params.outputDb = f("output"); params.power = b("power");
}

template <typename T>
void VocalBlackBoxProcessor::run(juce::AudioBuffer<T>& buffer) {
    juce::ScopedNoDenormals noDenormals;
    const int n = buffer.getNumSamples(), nch = std::min(buffer.getNumChannels(), 2);
    for (int c = getTotalNumInputChannels(); c < buffer.getNumChannels(); ++c) buffer.clear(c, 0, n);
    if (n == 0 || nch == 0) return;
    readParams();
    engine.update(params);
    if (work.getNumSamples() < n) work.setSize(2, n, false, false, true);
    double si = 0, so = 0;
    for (int c = 0; c < nch; ++c) {
        const T* src = buffer.getReadPointer(c); float* dst = work.getWritePointer(c);
        for (int i = 0; i < n; ++i) { dst[i] = (float) src[i]; si += (double) src[i] * src[i]; }
    }
    engine.process(work.getWritePointer(0), nch > 1 ? work.getWritePointer(1) : nullptr, n);
    for (int c = 0; c < nch; ++c) {
        const float* src = work.getReadPointer(c); T* dst = buffer.getWritePointer(c);
        for (int i = 0; i < n; ++i) { dst[i] = (T) src[i]; so += (double) src[i] * src[i]; }
    }
    // meters: block mean-square (the editor applies VU ballistics) and gain reduction
    const double k = 1.0 / (n * nch);
    rmsIn.store((float) (si * k)); rmsOut.store((float) (so * k));
    grDb.store((float) engine.meterGrDb); dsDb.store((float) engine.meterDsDb);
}

void VocalBlackBoxProcessor::processBlock(juce::AudioBuffer<float>& b, juce::MidiBuffer&) { run(b); }
void VocalBlackBoxProcessor::processBlock(juce::AudioBuffer<double>& b, juce::MidiBuffer&) { run(b); }

void VocalBlackBoxProcessor::getStateInformation(juce::MemoryBlock& destData) {
    auto state = apvts.copyState();
    if (auto xml = state.createXml()) copyXmlToBinary(*xml, destData);
}
void VocalBlackBoxProcessor::setStateInformation(const void* data, int sizeInBytes) {
    if (auto xml = getXmlFromBinary(data, sizeInBytes))
        if (xml->hasTagName(apvts.state.getType())) apvts.replaceState(juce::ValueTree::fromXml(*xml));
}

juce::AudioProcessorEditor* VocalBlackBoxProcessor::createEditor() { return new VocalBlackBoxEditor(*this); }
juce::AudioProcessor* JUCE_CALLTYPE createPluginFilter() { return new VocalBlackBoxProcessor(); }
