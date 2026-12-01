#pragma once
#include <juce_audio_processors/juce_audio_processors.h>
#include "PluginProcessor.h"

class VocalBlackBoxEditor : public juce::AudioProcessorEditor, private juce::Timer {
public:
    explicit VocalBlackBoxEditor(VocalBlackBoxProcessor&);
    ~VocalBlackBoxEditor() override;

    void paint(juce::Graphics&) override;
    void resized() override;
    void mouseDown(const juce::MouseEvent&) override;
    void mouseDrag(const juce::MouseEvent&) override;
    void mouseUp(const juce::MouseEvent&) override;
    void mouseMove(const juce::MouseEvent&) override;
    void mouseExit(const juce::MouseEvent&) override;
    void mouseDoubleClick(const juce::MouseEvent&) override;
    void mouseWheelMove(const juce::MouseEvent&, const juce::MouseWheelDetails&) override;

private:
    void timerCallback() override;
    void showSizeMenu();
    static constexpr int kDefaultWidth = 1200, kMinWidth = 760, kMaxWidth = 2906;   // 100% = 1200 x 282
    bool sizeReady = false;
    float scale() const { return (float) getWidth() / 4152.f; }
    juce::Point<float> toPanel(juce::Point<float> p) const { return p / scale(); }
    int knobAt(juce::Point<float> panel) const;
    int buttonAt(juce::Point<float> panel) const;
    bool overPower(juce::Point<float> panel) const;
    juce::RangedAudioParameter* param(const char* id) const { return proc.apvts.getParameter(id); }
    void drawLed(juce::Graphics&, float x, float y, float w, float h, juce::Colour c, float s) const;
    float vuAngle(float vuDb) const;

    VocalBlackBoxProcessor& proc;
    juce::Image background, hump, powerOn, powerOff;
    std::vector<juce::Image> knobStrips, buttonImgs;
    std::vector<float> lastKnobV, lastBtn;

    int dragKnob = -1, hoverKnob = -1, pressedButton = -1;
    float dragStartV = 0, dragStartY = 0;

    // VU ballistics (spring/damper on the needle, in dB-scale position) and LED states
    float vuPos = -20.f, vuVel = 0.f, rmsInS = 0, rmsOutS = 0, grShown = 0, dsShown = 0;
    int meterMode = 2; bool powerState = true;
    double lastTime = 0;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(VocalBlackBoxEditor)
};
