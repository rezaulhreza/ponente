#!/bin/bash
# Builds the add-on for Apple silicon. Needs only the Xcode command line tools.
cd "$(dirname "$0")" && clang -O2 -fobjc-arc -fmodules -arch arm64 -mmacosx-version-min=13.0 -fvisibility=hidden -Wall -Wno-unused-variable -dynamiclib -o ../addons/wheelforce/libwheelforce.dylib wheelforce.m -framework Foundation -framework IOKit -framework GameController -framework ForceFeedback -framework CoreFoundation -install_name @rpath/libwheelforce.dylib && codesign --force -s - ../addons/wheelforce/libwheelforce.dylib && ls -la ../addons/wheelforce/libwheelforce.dylib
