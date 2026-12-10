cmake_minimum_required(VERSION 3.24)
project(kwindeck VERSION 0.1.0 LANGUAGES CXX)

include(GNUInstallDirs)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Quick QuickControls2 DBus Network Multimedia LinguistTools)
find_package(LayerShellQt REQUIRED)
find_package(KF6WindowSystem REQUIRED)
find_package(PkgConfig REQUIRED)
pkg_check_modules(LIBEVDEV REQUIRED IMPORTED_TARGET libevdev)

qt_standard_project_setup(REQUIRES 6.5)

qt_add_executable(kwindeck
    src/main.cpp
    src/OverlayController.h
    src/OverlayController.cpp
    src/AudioManager.h
    src/AudioManager.cpp
    src/MediaManager.h
    src/MediaManager.cpp
    src/DisplayManager.h
    src/DisplayManager.cpp
    src/LauncherManager.h
    src/LauncherManager.cpp
    src/GamepadManager.h
    src/GamepadManager.cpp
    src/SystemMonitor.h
    src/SystemMonitor.cpp
    src/VoiceDjManager.h
    src/VoiceDjManager.cpp
    src/SteamAchievementsManager.h
    src/SteamAchievementsManager.cpp
    src/SoundManager.h
    src/SoundManager.cpp
)

qt_add_qml_module(kwindeck
    URI KWinDeck
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/MonoIcon.qml
        qml/DeckButtonBadge.qml
        qml/DeckSlider.qml
        qml/DeckSwitch.qml
        qml/DeckDashboard.qml
        qml/QuickPanel.qml
        qml/DisplaySettingsView.qml
        qml/SystemSettingsView.qml
        qml/CloseConfirmModal.qml
        qml/AddGameModal.qml
        qml/LaunchSplash.qml
)

qt_add_translations(kwindeck
    TS_FILES translations/kwindeck_pt_BR.ts
    RESOURCE_PREFIX "/i18n"
)

target_link_libraries(kwindeck PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::DBus
    Qt6::Network
    Qt6::Multimedia
    LayerShellQt::Interface
    KF6::WindowSystem
    PkgConfig::LIBEVDEV
)

option(KWINDECK_DEV_SOURCE_FALLBACK "Fallback to source tree for uninstalled assets" ON)
set(KWINDECK_LICENSE_DIR "${CMAKE_INSTALL_DATADIR}/licenses/kwindeck" CACHE STRING "License install directory")

set(KWINDECK_INSTALL_DATADIR "${CMAKE_INSTALL_FULL_DATADIR}/kwindeck")
set(KWINDECK_INSTALL_BINDIR "${CMAKE_INSTALL_FULL_BINDIR}")

target_compile_definitions(kwindeck PRIVATE
    KWINDECK_VERSION="${PROJECT_VERSION}"
    KWINDECK_DATADIR="${KWINDECK_INSTALL_DATADIR}"
)

if(KWINDECK_DEV_SOURCE_FALLBACK)
    target_compile_definitions(kwindeck PRIVATE
        KWINDECK_SOURCE_DIR="${CMAKE_SOURCE_DIR}"
    )
endif()

configure_file(
    "${CMAKE_SOURCE_DIR}/systemd/kwindeck.service.in"
    "${CMAKE_BINARY_DIR}/generated/kwindeck.service"
    @ONLY
)

foreach(desktop_file
    kwindeck-dashboard.desktop
    kwindeck-quick.desktop
    kwindeck-toggle-gamemode.desktop
    kwindeck-gamemode.desktop
)
    configure_file(
        "${CMAKE_SOURCE_DIR}/desktop/${desktop_file}.in"
        "${CMAKE_BINARY_DIR}/generated/${desktop_file}"
        @ONLY
    )
endforeach()

install(TARGETS kwindeck RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")

install(PROGRAMS
    scripts/kwindeck-toggle-gamemode
    scripts/kwindeck-gamemode-startup
    scripts/kwindeck-setup-shortcuts
    DESTINATION "${CMAKE_INSTALL_BINDIR}"
)

install(FILES
    "${CMAKE_BINARY_DIR}/generated/kwindeck-dashboard.desktop"
    "${CMAKE_BINARY_DIR}/generated/kwindeck-quick.desktop"
    "${CMAKE_BINARY_DIR}/generated/kwindeck-toggle-gamemode.desktop"
    DESTINATION "${CMAKE_INSTALL_DATADIR}/applications"
)

install(FILES
    "${CMAKE_BINARY_DIR}/generated/kwindeck-gamemode.desktop"
    DESTINATION "${CMAKE_INSTALL_DATADIR}/kwindeck/autostart"
)

install(FILES
    "${CMAKE_BINARY_DIR}/generated/kwindeck.service"
    DESTINATION "lib/systemd/user"
)

install(DIRECTORY assets/sfx
    DESTINATION "${CMAKE_INSTALL_DATADIR}/kwindeck"
)

install(FILES
    voice-dj/dj_agent.py
    voice-dj/pyproject.toml
    voice-dj/uv.lock
    DESTINATION "${CMAKE_INSTALL_DATADIR}/kwindeck/voice-dj"
)

install(FILES LICENSE
    DESTINATION "${KWINDECK_LICENSE_DIR}"
)
