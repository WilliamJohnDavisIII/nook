QT += core gui qml quick quickcontrols2 network multimedia

CONFIG += c++17 release link_pkgconfig
PKGCONFIG += sdl3
TARGET = nook
TEMPLATE = app

HEADERS += \
    src/artwork.h \
    src/dolphinpad.h \
    src/filmsheet.h \
    src/gamepad.h \
    src/launcher.h \
    src/library.h \
    src/preferences.h \
    src/season.h \
    src/sounds.h \
    src/theme.h \
    src/translator.h \
    src/wrapfilm.h

SOURCES += \
    src/main.cpp \
    src/artwork.cpp \
    src/dolphinpad.cpp \
    src/filmsheet.cpp \
    src/gamepad.cpp \
    src/launcher.cpp \
    src/library.cpp \
    src/preferences.cpp \
    src/season.cpp \
    src/sounds.cpp \
    src/theme.cpp \
    src/translator.cpp \
    src/wrapfilm.cpp

RESOURCES += src/resources.qrc

# The shaders, compiled for whatever Qt draws with. bin/build runs qmake each time.
QSB = $$[QT_HOST_LIBEXECS]/qsb
!exists($$QSB): QSB = $$[QT_HOST_BINS]/qsb
!exists($$QSB): error("qsb is missing: install qt6-shadertools")
GLSL_VERSIONS = "300 es,120,150"
SHADERS = film.frag wrap.vert wrap.frag wrapshadow.frag cartridge.frag disc.frag frame.frag room.frag lit.frag shadow.frag thing.frag melt.frag
SHADER_QRC = "<RCC><qresource prefix=\"/shaders\">"
mkpath($$OUT_PWD/shaders)
for(shader, SHADERS) {
    !system($$QSB --glsl $$shell_quote($$GLSL_VERSIONS) --hlsl 50 --msl 12 -o $$OUT_PWD/shaders/$${shader}.qsb $$PWD/src/shaders/$$shader): error("$$shader didn't compile")
    SHADER_QRC += "<file alias=\"$${shader}.qsb\">$$OUT_PWD/shaders/$${shader}.qsb</file>"
}
SHADER_QRC += "</qresource></RCC>"
write_file($$OUT_PWD/shaders.qrc, SHADER_QRC)|error("Can't write shaders.qrc")
RESOURCES += $$OUT_PWD/shaders.qrc
# Nearly all of it is pictures, packed already.
QMAKE_RESOURCE_FLAGS += -no-compress
