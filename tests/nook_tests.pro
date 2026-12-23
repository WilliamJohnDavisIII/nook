QT += core gui network multimedia testlib
CONFIG += c++17 testcase link_pkgconfig
PKGCONFIG += sdl3
TARGET = nook_tests
TEMPLATE = app

INCLUDEPATH += ../src

HEADERS += ../src/artwork.h ../src/dolphinpad.h ../src/filmsheet.h ../src/gamepad.h ../src/launcher.h ../src/library.h ../src/preferences.h ../src/season.h ../src/sounds.h ../src/theme.h ../src/translator.h
SOURCES += nook_tests.cpp ../src/artwork.cpp ../src/dolphinpad.cpp ../src/filmsheet.cpp ../src/gamepad.cpp ../src/launcher.cpp ../src/library.cpp ../src/preferences.cpp ../src/season.cpp ../src/sounds.cpp ../src/theme.cpp ../src/translator.cpp
RESOURCES += finishes.qrc
DEFINES += NOOK_SOURCE=\\\"$$PWD/../src\\\"
