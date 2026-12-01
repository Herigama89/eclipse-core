cmake_minimum_required(VERSION 3.22)
project(VocalBlackBox VERSION 1.0.1)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

if(DEFINED VBB_JUCE_DIR)
    add_subdirectory(${VBB_JUCE_DIR} juce)
else()
    include(FetchContent)
    FetchContent_Declare(JUCE
        GIT_REPOSITORY https://github.com/juce-framework/JUCE.git
        GIT_TAG        8.0.4
        GIT_SHALLOW    ON)
    FetchContent_MakeAvailable(JUCE)
endif()

if(NOT DEFINED VBB_FORMATS)
    if(APPLE)
        set(VBB_FORMATS AU VST3)
    else()
        set(VBB_FORMATS VST3)
    endif()
endif()

juce_add_plugin(VocalBlackBox
    COMPANY_NAME "Herigama Audio"
    COMPANY_WEBSITE "https://herigama89.github.io"
    BUNDLE_ID com.herigama.vocalblackbox
    PLUGIN_MANUFACTURER_CODE Hrgm
    PLUGIN_CODE Vbbx
    FORMATS ${VBB_FORMATS}
    PRODUCT_NAME "Vocal BlackBox"
    DESCRIPTION "Tube vocal channel strip"
    IS_SYNTH FALSE
    NEEDS_MIDI_INPUT FALSE
    NEEDS_MIDI_OUTPUT FALSE
    IS_MIDI_EFFECT FALSE
    EDITOR_WANTS_KEYBOARD_FOCUS FALSE
    COPY_PLUGIN_AFTER_BUILD FALSE
    AU_MAIN_TYPE kAudioUnitType_Effect
    VST3_CATEGORIES Fx Dynamics EQ)

file(GLOB VBB_ASSETS ${CMAKE_CURRENT_SOURCE_DIR}/Assets/*)
juce_add_binary_data(VocalBlackBoxAssets SOURCES ${VBB_ASSETS})

target_sources(VocalBlackBox PRIVATE Source/PluginProcessor.cpp Source/PluginEditor.cpp)

target_compile_definitions(VocalBlackBox PUBLIC
    JUCE_WEB_BROWSER=0
    JUCE_USE_CURL=0
    JUCE_VST3_CAN_REPLACE_VST2=0
    JUCE_DISPLAY_SPLASH_SCREEN=0)

target_link_libraries(VocalBlackBox
    PRIVATE
        VocalBlackBoxAssets
        juce::juce_audio_utils
    PUBLIC
        juce::juce_recommended_config_flags
        juce::juce_recommended_lto_flags
        juce::juce_recommended_warning_flags)
