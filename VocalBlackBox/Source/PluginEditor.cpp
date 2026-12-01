#include "PluginEditor.h"
#include "Layout.h"
#include "BinaryData.h"

using namespace vbb::layout;

namespace {
juce::Image loadRes(const char* name) {
    int size = 0;
    if (auto* data = BinaryData::getNamedResource(name, size)) return juce::ImageCache::getFromMemory(data, size);
    jassertfalse;
    return {};
}
constexpr float grSteps[14] = { 1, 2, 3, 4, 5, 6, 8, 10, 12, 14, 16, 18, 20, 24 };
constexpr float dsSteps[10] = { 0.5f, 1, 2, 3, 4, 6, 8, 10, 13, 16 };
const juce::Rectangle<float> vuArea { 3480, 60, 430, 285 }, grArea { 868, 64, 700, 50 }, dsArea { 3270, 340, 80, 300 };
} // namespace

VocalBlackBoxEditor::VocalBlackBoxEditor(VocalBlackBoxProcessor& p) : AudioProcessorEditor(&p), proc(p) {
    background = loadRes("background_jpg");
    hump = loadRes("vu_hump_png");
    powerOn = loadRes("power_on_png");
    powerOff = loadRes("power_off_png");
    for (auto& k : knobs) knobStrips.push_back(loadRes(k.res));
    for (auto& b : buttons) buttonImgs.push_back(loadRes(b.res));
    lastKnobV.assign(std::size(knobs), -1.f);
    lastBtn.assign(std::size(buttons), -1.f);

    // read the saved size before anything else: setting limits can resize the window and would overwrite it
    const int saved = (int) proc.apvts.state.getProperty("uiWidth", kDefaultWidth);
    setResizable(true, true);
    setResizeLimits(kMinWidth, juce::roundToInt(kMinWidth * kH / kW), kMaxWidth, juce::roundToInt(kMaxWidth * kH / kW));
    getConstrainer()->setFixedAspectRatio(kW / kH);
    const int w = juce::jlimit(kMinWidth, kMaxWidth, saved);
    setSize(w, juce::roundToInt(w * kH / kW));
    sizeReady = true;
    lastTime = juce::Time::getMillisecondCounterHiRes();
    startTimerHz(30);
}

VocalBlackBoxEditor::~VocalBlackBoxEditor() { stopTimer(); }

void VocalBlackBoxEditor::resized() {
    if (sizeReady) proc.apvts.state.setProperty("uiWidth", getWidth(), nullptr);   // remembered with the session / preset
}

void VocalBlackBoxEditor::showSizeMenu() {
    juce::PopupMenu m;
    m.addSectionHeader("Window size");
    const int pcts[] = { 75, 100, 125, 150, 200 };
    for (int p : pcts) {
        const int w = juce::jlimit(kMinWidth, kMaxWidth, kDefaultWidth * p / 100);
        m.addItem(p, juce::String(p) + "%", true, std::abs(getWidth() - w) < 4);
    }
    m.showMenuAsync(juce::PopupMenu::Options().withTargetComponent(this).withMousePosition(), [safe = juce::Component::SafePointer<VocalBlackBoxEditor>(this)](int r) {
        if (r <= 0 || safe == nullptr) return;
        const int w = juce::jlimit(kMinWidth, kMaxWidth, kDefaultWidth * r / 100);
        safe->setSize(w, juce::roundToInt(w * kH / kW));
    });
}

float VocalBlackBoxEditor::vuAngle(float d) const {
    const int n = (int) std::size(vuMarksDb);
    if (d <= vuMarksDb[0]) return vuMarksDeg[0] - (vuMarksDb[0] - d) * 0.5f;   // pins slightly past -20
    for (int i = 0; i + 1 < n; ++i)
        if (d <= vuMarksDb[i + 1])
            return vuMarksDeg[i] + (vuMarksDeg[i + 1] - vuMarksDeg[i]) * (d - vuMarksDb[i]) / (vuMarksDb[i + 1] - vuMarksDb[i]);
    return vuMarksDeg[n - 1] + (d - vuMarksDb[n - 1]) * 6.f;
}

void VocalBlackBoxEditor::drawLed(juce::Graphics& g, float x, float y, float w, float h, juce::Colour c, float s) const {
    juce::Rectangle<float> r(x * s, y * s, w * s, h * s);
    for (int i = 3; i >= 1; --i) {   // soft glow
        g.setColour(c.withAlpha(0.07f * (4 - i)));
        g.fillRoundedRectangle(r.expanded(i * 3.5f * s), (4.f + i * 3.5f) * s);
    }
    juce::ColourGradient gr(c.interpolatedWith(juce::Colours::white, 0.55f), r.getX(), r.getY(), c, r.getX(), r.getBottom(), false);
    g.setGradientFill(gr);
    g.fillRoundedRectangle(r, 4.f * s);
    g.setColour(juce::Colours::white.withAlpha(0.5f));
    g.fillRoundedRectangle(r.reduced(4.f * s, 0).withHeight(2.2f * s).translated(0, 1.5f * s), 1.1f * s);
}

void VocalBlackBoxEditor::paint(juce::Graphics& g) {
    const float s = scale();
    g.setImageResamplingQuality(juce::Graphics::highResamplingQuality);
    g.drawImage(background, getLocalBounds().toFloat());

    // knobs: one pre-rendered frame per position (ridges, lighting and pointer turn together)
    for (size_t i = 0; i < std::size(knobs); ++i) {
        const auto& k = knobs[i]; const auto& strip = knobStrips[i];
        if (!strip.isValid()) continue;
        const float v = param(k.id)->getValue();
        const int f = juce::jlimit(0, kFrames - 1, juce::roundToInt(v * (kFrames - 1)));
        const int fs = strip.getWidth();
        g.drawImage(strip, juce::roundToInt(k.x * s), juce::roundToInt(k.y * s), juce::roundToInt(k.size * s), juce::roundToInt(k.size * s),
                    0, f * fs, fs, fs);
    }
    // buttons: unlit / lit lamp art
    const int meter = (int) proc.apvts.getRawParameterValue("meter")->load();
    for (size_t i = 0; i < std::size(buttons); ++i) {
        const auto& b = buttons[i]; const auto& img = buttonImgs[i];
        bool on;
        if (juce::String(b.id).startsWith("meter:")) on = juce::String(b.id).getTrailingIntValue() == meter;
        else on = param(b.id)->getValue() > 0.5f;
        const int hh = img.getHeight() / 2;
        g.drawImage(img, juce::roundToInt(b.x * s), juce::roundToInt(b.y * s), juce::roundToInt(b.w * s), juce::roundToInt(b.h * s),
                    0, on ? hh : 0, img.getWidth(), hh);
        if ((int) i == pressedButton) {
            g.setColour(juce::Colours::black.withAlpha(0.22f));
            g.fillRoundedRectangle(juce::Rectangle<float>(b.fx0 + 3, b.fy0 + 3, b.fx1 - b.fx0 - 6, b.fy1 - b.fy0 - 6) * s, 8 * s);
        }
    }
    // power
    if (powerState && powerOn.isValid())
        g.drawImage(powerOn, juce::Rectangle<float>(powerX - powerR, powerY - powerR, 2 * powerR, 2 * powerR) * s);

    // LED meters
    for (int i = 0; i < 14; ++i)
        if (powerState && grShown >= grSteps[i]) drawLed(g, grLeds[i].x, grLeds[i].y, grLeds[i].w, grLeds[i].h, juce::Colour(0xfff0de5a), s);
    for (int i = 0; i < 10; ++i)
        if (powerState && dsShown >= dsSteps[i]) drawLed(g, dsLeds[i].x, dsLeds[i].y, dsLeds[i].w, dsLeds[i].h, juce::Colour(dsColours[i]), s);

    // VU needle, then the pivot dome over it
    {
        const float a = juce::degreesToRadians(vuPos - 90.f);
        const juce::Point<float> c(vuX * s, vuY * s), d(std::cos(a), std::sin(a));
        const auto p0 = c + d * (vuR0 * s), p1 = c + d * (vuR1 * s);
        g.saveState();
        g.reduceClipRegion((vuArea * s).toNearestInt());
        g.setColour(juce::Colours::black.withAlpha(0.13f));   // soft shadow on the meter face
        g.drawLine(juce::Line<float>(p0.translated(2.5f * s, 3.5f * s), p1.translated(2.5f * s, 3.5f * s)), 3.0f * s);
        g.setColour(juce::Colour(0xff15110d));
        g.drawLine(juce::Line<float>(p0, p1), 2.6f * s);
        g.restoreState();
        if (hump.isValid()) g.drawImage(hump, juce::Rectangle<float>(humpX, humpY, humpW, humpH) * s);
    }

    // value readout for the knob being turned or pointed at
    const int tk = dragKnob >= 0 ? dragKnob : hoverKnob;
    if (tk >= 0) {
        const auto& k = knobs[tk];
        auto* pr = param(k.id);
        const juce::String label(k.label), val = pr->getCurrentValueAsText();
        const float fs1 = 26.f * s, fs2 = 30.f * s;
        const juce::Font f1 { juce::FontOptions { fs1, juce::Font::bold } }, f2 { juce::FontOptions { fs2 } };
        const float w = std::max(juce::GlyphArrangement::getStringWidth(f1, label), juce::GlyphArrangement::getStringWidth(f2, val)) + 36 * s;
        juce::Rectangle<float> r(k.ox * s - w / 2, (k.oy - k.r - 98) * s, w, 86 * s);
        if (r.getY() < 2) r.setY((k.oy + k.r + 12) * s);
        g.setColour(juce::Colour(0xe6101114)); g.fillRoundedRectangle(r, 10 * s);
        g.setColour(juce::Colours::white.withAlpha(0.18f)); g.drawRoundedRectangle(r, 10 * s, 1.5f * s);
        g.setColour(juce::Colour(0xffb8b2a6)); g.setFont(f1); g.drawText(label, r.withHeight(40 * s).translated(0, 6 * s), juce::Justification::centred);
        g.setColour(juce::Colours::white); g.setFont(f2); g.drawText(val, r.withTrimmedTop(40 * s), juce::Justification::centred);
    }
}

void VocalBlackBoxEditor::timerCallback() {
    const double now = juce::Time::getMillisecondCounterHiRes();
    const float dt = (float) juce::jlimit(0.001, 0.1, (now - lastTime) * 1e-3);
    lastTime = now;
    const float s = scale();
    auto dirty = [this, s](juce::Rectangle<float> r) { repaint((r * s).getSmallestIntegerContainer().expanded(3)); };

    const bool pw = proc.apvts.getRawParameterValue("power")->load() > 0.5f;
    const int meter = (int) proc.apvts.getRawParameterValue("meter")->load();
    if (pw != powerState || meter != meterMode) { powerState = pw; meterMode = meter; dirty({ powerX - powerR, powerY - powerR, 2 * powerR, 2 * powerR }); }

    // VU: 0 VU = a -18 dBFS sine; GR mode drops from 0 VU by the gain reduction
    const float msIn = proc.rmsIn.load(), msOut = proc.rmsOut.load();
    const float kS = 1.f - std::exp(-dt / 0.05f);
    rmsInS += (msIn - rmsInS) * kS; rmsOutS += (msOut - rmsOutS) * kS;
    const float gr = proc.grDb.load(), ds = proc.dsDb.load();
    float vu;
    if (!pw) vu = -30.f;
    else if (meter == 1) vu = -gr;
    else vu = 10.f * std::log10(std::max(meter == 0 ? rmsInS : rmsOutS, 1e-12f)) + 21.f;
    const float target = vuAngle(juce::jlimit(-24.f, 3.6f, vu));
    const float w = juce::MathConstants<float>::twoPi * 2.1f, z = 0.82f;
    const float oldPos = vuPos;
    for (int i = 0; i < 6; ++i) {   // spring-damper needle (about 300 ms to settle, slight overshoot)
        const float h = dt / 6.f, acc = w * w * (target - vuPos) - 2 * z * w * vuVel;
        vuVel += acc * h; vuPos += vuVel * h;
    }
    vuPos = juce::jlimit(-46.f, 48.f, vuPos);
    if (std::abs(vuPos - oldPos) > 0.01f) dirty(vuArea);

    const float oldGr = grShown, oldDs = dsShown;
    grShown = gr >= grShown ? gr : std::max(gr, grShown - dt * 25.f);
    dsShown = ds >= dsShown ? ds : std::max(ds, dsShown - dt * 25.f);
    if (std::abs(oldGr - grShown) > 0.05f) dirty(grArea);
    if (std::abs(oldDs - dsShown) > 0.05f) dirty(dsArea);

    for (size_t i = 0; i < std::size(knobs); ++i) {
        const float v = param(knobs[i].id)->getValue();
        if (v != lastKnobV[i]) {
            lastKnobV[i] = v;
            const auto& k = knobs[i];
            dirty({ k.x, k.y, k.size, k.size });
            if ((int) i == dragKnob || (int) i == hoverKnob) dirty({ k.ox - 260, k.oy - k.r - 110, 520, 2 * k.r + 240 });
        }
    }
    for (size_t i = 0; i < std::size(buttons); ++i) {
        const auto& b = buttons[i];
        const float v = juce::String(b.id).startsWith("meter:") ? (float) (juce::String(b.id).getTrailingIntValue() == meter)
                                                                : param(b.id)->getValue();
        if (v != lastBtn[i]) { lastBtn[i] = v; dirty({ b.x, b.y, b.w, b.h }); }
    }
}

int VocalBlackBoxEditor::knobAt(juce::Point<float> p) const {
    for (size_t i = 0; i < std::size(knobs); ++i)
        if (p.getDistanceFrom({ knobs[i].ox, knobs[i].oy }) < knobs[i].r) return (int) i;
    return -1;
}
int VocalBlackBoxEditor::buttonAt(juce::Point<float> p) const {
    for (size_t i = 0; i < std::size(buttons); ++i) {
        const auto& b = buttons[i];
        if (p.x >= b.fx0 && p.x <= b.fx1 && p.y >= b.fy0 && p.y <= b.fy1) return (int) i;
    }
    return -1;
}
bool VocalBlackBoxEditor::overPower(juce::Point<float> p) const { return p.getDistanceFrom({ powerX, powerY }) < powerR * 1.3f; }

void VocalBlackBoxEditor::mouseDown(const juce::MouseEvent& e) {
    const auto p = toPanel(e.position);
    if (e.mods.isPopupMenu() && knobAt(p) < 0 && buttonAt(p) < 0 && !overPower(p)) { showSizeMenu(); return; }
    if (overPower(p)) {
        auto* pr = param("power"); pr->beginChangeGesture(); pr->setValueNotifyingHost(pr->getValue() > 0.5f ? 0.f : 1.f); pr->endChangeGesture();
        return;
    }
    if (const int b = buttonAt(p); b >= 0) {
        const juce::String id(buttons[b].id);
        if (id.startsWith("meter:")) {
            auto* pr = param("meter"); pr->beginChangeGesture();
            pr->setValueNotifyingHost(pr->convertTo0to1((float) id.getTrailingIntValue())); pr->endChangeGesture();
        } else {
            auto* pr = param(buttons[b].id); pr->beginChangeGesture(); pr->setValueNotifyingHost(pr->getValue() > 0.5f ? 0.f : 1.f); pr->endChangeGesture();
        }
        pressedButton = b;
        repaint((juce::Rectangle<float>(buttons[b].x, buttons[b].y, buttons[b].w, buttons[b].h) * scale()).getSmallestIntegerContainer());
        return;
    }
    if (const int k = knobAt(p); k >= 0) {
        dragKnob = k; dragStartY = e.position.y;
        auto* pr = param(knobs[k].id); dragStartV = pr->getValue(); pr->beginChangeGesture();
        lastKnobV[k] = -1.f;
    }
}
void VocalBlackBoxEditor::mouseDrag(const juce::MouseEvent& e) {
    if (dragKnob < 0) return;
    const float range = e.mods.isShiftDown() ? 1200.f : 260.f;
    param(knobs[dragKnob].id)->setValueNotifyingHost(juce::jlimit(0.f, 1.f, dragStartV + (dragStartY - e.position.y) / range));
}
void VocalBlackBoxEditor::mouseUp(const juce::MouseEvent&) {
    if (dragKnob >= 0) { param(knobs[dragKnob].id)->endChangeGesture(); lastKnobV[dragKnob] = -1.f; dragKnob = -1; }
    if (pressedButton >= 0) {
        const auto& b = buttons[pressedButton]; pressedButton = -1;
        repaint((juce::Rectangle<float>(b.x, b.y, b.w, b.h) * scale()).getSmallestIntegerContainer());
    }
}
void VocalBlackBoxEditor::mouseMove(const juce::MouseEvent& e) {
    const auto p = toPanel(e.position);
    const int k = knobAt(p);
    if (k != hoverKnob) {
        if (hoverKnob >= 0) lastKnobV[hoverKnob] = -1.f;
        const int old = hoverKnob; hoverKnob = k;
        if (old >= 0) { const auto& o = knobs[old]; repaint((juce::Rectangle<float>(o.ox - 260, o.oy - o.r - 110, 520, 2 * o.r + 240) * scale()).getSmallestIntegerContainer()); }
        if (k >= 0) lastKnobV[k] = -1.f;
    }
    setMouseCursor(k >= 0 ? juce::MouseCursor::UpDownResizeCursor
                          : (buttonAt(p) >= 0 || overPower(p)) ? juce::MouseCursor::PointingHandCursor : juce::MouseCursor::NormalCursor);
}
void VocalBlackBoxEditor::mouseExit(const juce::MouseEvent&) {
    if (hoverKnob >= 0 && dragKnob < 0) {
        const auto& o = knobs[hoverKnob]; hoverKnob = -1;
        repaint((juce::Rectangle<float>(o.ox - 260, o.oy - o.r - 110, 520, 2 * o.r + 240) * scale()).getSmallestIntegerContainer());
    }
}
void VocalBlackBoxEditor::mouseDoubleClick(const juce::MouseEvent& e) {
    if (const int k = knobAt(toPanel(e.position)); k >= 0) {
        auto* pr = param(knobs[k].id); pr->beginChangeGesture(); pr->setValueNotifyingHost(pr->getDefaultValue()); pr->endChangeGesture();
    }
}
void VocalBlackBoxEditor::mouseWheelMove(const juce::MouseEvent& e, const juce::MouseWheelDetails& w) {
    if (const int k = knobAt(toPanel(e.position)); k >= 0) {
        auto* pr = param(knobs[k].id);
        const float step = (e.mods.isShiftDown() ? 0.08f : 0.4f) * (w.deltaY != 0 ? w.deltaY : -w.deltaX);
        pr->beginChangeGesture(); pr->setValueNotifyingHost(juce::jlimit(0.f, 1.f, pr->getValue() + step)); pr->endChangeGesture();
    }
}
