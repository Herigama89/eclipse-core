#pragma once
#include <juce_audio_processors/juce_audio_processors.h>
#include "VBBEngine.h"

class VocalBlackBoxProcessor : public juce::AudioProcessor {
public:
    VocalBlackBoxProcessor();
    ~VocalBlackBoxProcessor() override = default;

    void prepareToPlay(double sampleRate, int samplesPerBlock) override;
    void releaseResources() override {}
    bool isBusesLayoutSupported(const BusesLayout& layouts) const override;
    void processBlock(juce::AudioBuffer<float>&, juce::MidiBuffer&) override;
    void processBlock(juce::AudioBuffer<double>&, juce::MidiBuffer&) override;

    juce::AudioProcessorEditor* createEditor() override;
    bool hasEditor() const override { return true; }

    const juce::String getName() const override { return "Vocal BlackBox"; }
    bool acceptsMidi() const override { return false; }
    bool producesMidi() const override { return false; }
    bool isMidiEffect() const override { return false; }
    double getTailLengthSeconds() const override { return 0.0; }

    int getNumPrograms() override { return 1; }
    int getCurrentProgram() override { return 0; }
    void setCurrentProgram(int) override {}
    const juce::String getProgramName(int) override { return "Default"; }
    void changeProgramName(int, const juce::String&) override {}

    void getStateInformation(juce::MemoryBlock& destData) override;
    void setStateInformation(const void* data, int sizeInBytes) override;

    juce::AudioProcessorValueTreeState apvts;
    static juce::AudioProcessorValueTreeState::ParameterLayout createLayout();

    // meters for the editor (written on the audio thread)
    std::atomic<float> rmsIn { 0 }, rmsOut { 0 }, grDb { 0 }, dsDb { 0 };

private:
    void readParams();
    template <typename T> void run(juce::AudioBuffer<T>& buffer);

    vbb::Engine engine;
    vbb::Params params;
    juce::AudioBuffer<float> work;
    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(VocalBlackBoxProcessor)
};
