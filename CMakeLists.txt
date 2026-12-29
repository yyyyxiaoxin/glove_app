cmake_minimum_required(VERSION 3.16)

project(first_try VERSION 0.1 LANGUAGES CXX)
set(glove_android_version "1.3.21" CACHE STRING "Android version name")
set(glove_android_version_code 35 CACHE STRING "Android version code")

set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.10 REQUIRED COMPONENTS Quick QuickControls2 Quick3D)
if(NOT ANDROID)
    find_package(Qt6 6.10 REQUIRED COMPONENTS Multimedia)
endif()

qt_standard_project_setup(REQUIRES 6.10)

# Content of downloaded design from Figma to Qt or similar
if(EXISTS "${CMAKE_CURRENT_LIST_DIR}/importedcontent/CMakeLists.txt")
    add_subdirectory(${CMAKE_CURRENT_LIST_DIR}/importedcontent)
endif()

qt_add_executable(appfirst_try
    main.cpp
)

if(WIN32)
    target_sources(appfirst_try PRIVATE assets/hand-pose.rc)
    set_source_files_properties(assets/hand-pose.rc PROPERTIES
        OBJECT_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/assets/hand-pose.ico"
    )
    qt_add_resources(appfirst_try windows_app_icon
        PREFIX "/"
        FILES assets/hand-pose.ico
    )
endif()

set_source_files_properties(importedcontent/DemoHand.qml PROPERTIES
    QT_RESOURCE_ALIAS DemoHand.qml
)
set_source_files_properties(importedcontent/meshes/meshes_0__mesh.mesh PROPERTIES
    QT_RESOURCE_ALIAS meshes/meshes_0__mesh.mesh
)

if(WIN32 OR ANDROID)
    set_source_files_properties(AppTheme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
    set(glove_qml AppTheme.qml GloveCard.qml GloveHandStatus.qml GloveScene.qml GloveRig.qml GloveBindings.js
        importedcontent/imu_hands/qt/left/LeftHand.qml
        importedcontent/imu_hands/qt/right/RightHand.qml)
    set(glove_meshes
        importedcontent/imu_hands/qt/left/meshes/left_Hand_Surface_mesh.mesh
        importedcontent/imu_hands/qt/right/meshes/right_Hand_Surface_mesh.mesh)
    set_source_files_properties(importedcontent/imu_hands/qt/left/LeftHand.qml
        PROPERTIES QT_RESOURCE_ALIAS LeftHand.qml)
    set_source_files_properties(importedcontent/imu_hands/qt/right/RightHand.qml
        PROPERTIES QT_RESOURCE_ALIAS RightHand.qml)
    foreach(mesh IN LISTS glove_meshes)
        get_filename_component(mesh_name "${mesh}" NAME)
        set_source_files_properties("${mesh}" PROPERTIES QT_RESOURCE_ALIAS "meshes/${mesh_name}")
    endforeach()
    foreach(side IN ITEMS left right)
        foreach(map IN ITEMS base-color.jpg metallic-roughness.png normal.png)
            set(map_path "importedcontent/imu_hands/qt/${side}/maps/${map}")
            set_source_files_properties("${map_path}" PROPERTIES QT_RESOURCE_ALIAS "maps/${side}/${map}")
            list(APPEND glove_meshes "${map_path}")
        endforeach()
    endforeach()
    set(glove_sources gloveport.cpp gloveport.h)
endif()

if(WIN32)
    find_package(Qt6 REQUIRED COMPONENTS SerialPort Network)
    list(APPEND glove_sources glovewifi.cpp glovewifi.h batteryreading.h)
    target_compile_definitions(appfirst_try PRIVATE GLOVE_ANDROID_VERSION="${glove_android_version}")
    list(APPEND glove_qml GloveDashboard.qml GloveReadings.qml ModelTiming.qml)
    target_link_libraries(appfirst_try PRIVATE Qt6::SerialPort Qt6::Network)
elseif(ANDROID)
    find_package(Qt6 REQUIRED COMPONENTS Network)
    list(APPEND glove_qml GloveAndroid.qml ThemeButton.qml Hand3DView.qml ControlPanel.qml
        MobileButton.qml ProvisionPanel.qml DevicePage.qml CapturePage.qml ButtonControlPanel.qml
        CaptureHistory.qml CaptureDetails.qml CaptureSessions.js
        TimingBreakdown.qml RecognitionWords.qml HistoryAction.qml
        FloatingDock.qml GlassSelector.qml LatencyChart.qml
        MobileNavButton.qml MobileSegments.qml ImuDetails.qml DetailHeader.qml DeviceCalibration.qml
        DeviceFeatureIcon.qml DeviceFeaturePopup.qml GloveSplash.qml)
    list(APPEND glove_sources glovewifi.cpp glovewifi.h gloveprovisioning.cpp gloveprovisioning.h)
    list(APPEND glove_meshes assets/device/glove-pair.png assets/device/glass-controller.png assets/device/studio.hdr)
    list(APPEND glove_meshes android/res/mipmap-xxxhdpi/ic_launcher.png)
    target_link_libraries(appfirst_try PRIVATE Qt6::Network)
endif()

if(ANDROID)
    set(camera_qml)
    set(camera_sources)
    set(camera_meshes)
else()
    configure_file(desktop/Main.qml.in "${CMAKE_CURRENT_BINARY_DIR}/Main.qml" COPYONLY)
    set_source_files_properties("${CMAKE_CURRENT_BINARY_DIR}/Main.qml" PROPERTIES QT_RESOURCE_ALIAS Main.qml)
    set(camera_qml "${CMAKE_CURRENT_BINARY_DIR}/Main.qml" HandRig.qml LandmarkOverlay.qml importedcontent/DemoHand.qml)
    set(camera_sources handtracking.cpp handtracking.h)
    set(camera_meshes importedcontent/meshes/meshes_0__mesh.mesh)
endif()

qt_add_qml_module(appfirst_try
    URI first_try
    QML_FILES
        ${camera_qml}
        ${glove_qml}
    RESOURCES ${camera_meshes} ${glove_meshes}
    SOURCES ${camera_sources} ${glove_sources}
)

# Qt for iOS sets MACOSX_BUNDLE_GUI_IDENTIFIER automatically since Qt 6.1.
# If you are developing for iOS or macOS you should consider setting an
# explicit, fixed bundle identifier manually though.
set_target_properties(appfirst_try PROPERTIES
    #    MACOSX_BUNDLE_GUI_IDENTIFIER com.example.appfirst_try
    MACOSX_BUNDLE_BUNDLE_VERSION ${PROJECT_VERSION}
    MACOSX_BUNDLE_SHORT_VERSION_STRING ${PROJECT_VERSION_MAJOR}.${PROJECT_VERSION_MINOR}
    MACOSX_BUNDLE TRUE
    WIN32_EXECUTABLE TRUE
)

target_link_libraries(appfirst_try PRIVATE Qt6::Quick Qt6::QuickControls2 Qt6::Quick3D)
if(NOT ANDROID)
    target_link_libraries(appfirst_try PRIVATE Qt6::Multimedia)
endif()

if(ANDROID)
    set(android_package_dir "${CMAKE_CURRENT_BINARY_DIR}/android-package")
    # Regenerate from scratch so files removed from the source tree (e.g. the old MediaPipe
    # build.gradle and model) do not linger in the APK.
    file(REMOVE_RECURSE "${android_package_dir}")
    foreach(bridge IN ITEMS GloveProvisioning GloveActivity)
        set(android_bridge "src/org/example/handpose/${bridge}.java")
        configure_file("android/${android_bridge}" "${android_package_dir}/${android_bridge}" COPYONLY)
    endforeach()
    configure_file(android/AndroidManifest.xml "${android_package_dir}/AndroidManifest.xml" COPYONLY)
    set(blufi_dir "${CMAKE_CURRENT_SOURCE_DIR}/android/third_party/espblufi")
    file(GLOB_RECURSE blufi_sources CONFIGURE_DEPENDS RELATIVE "${blufi_dir}" "${blufi_dir}/blufi/*.java")
    foreach(source IN LISTS blufi_sources)
        configure_file("${blufi_dir}/${source}" "${android_package_dir}/src/${source}" COPYONLY)
    endforeach()
    configure_file("${blufi_dir}/LICENSE" "${android_package_dir}/assets/licenses/EspBluFi.txt" COPYONLY)
    foreach(density IN ITEMS mdpi hdpi xhdpi xxhdpi xxxhdpi)
        set(android_icon "res/mipmap-${density}/ic_launcher.png")
        configure_file("android/${android_icon}" "${android_package_dir}/${android_icon}" COPYONLY)
    endforeach()
    set_target_properties(appfirst_try PROPERTIES
        QT_ANDROID_PACKAGE_SOURCE_DIR "${android_package_dir}"
        QT_ANDROID_PACKAGE_NAME org.example.handpose
        QT_ANDROID_APP_NAME "手部姿态捕捉"
        QT_ANDROID_APP_ICON "@mipmap/ic_launcher"
        QT_ANDROID_MIN_SDK_VERSION 28
        QT_ANDROID_TARGET_SDK_VERSION 36
        QT_ANDROID_VERSION_NAME "${glove_android_version}"
        QT_ANDROID_VERSION_CODE "${glove_android_version_code}"
        # Compress native libraries inside the APK; this roughly halves the update download.
        QT_ANDROID_LEGACY_PACKAGING ON
    )
    target_compile_definitions(appfirst_try PRIVATE GLOVE_ANDROID_VERSION="${glove_android_version}")
    qt_add_android_permission(appfirst_try NAME android.permission.INTERNET)
    qt_add_android_permission(appfirst_try NAME android.permission.BLUETOOTH ATTRIBUTES maxSdkVersion 30)
    qt_add_android_permission(appfirst_try NAME android.permission.BLUETOOTH_ADMIN ATTRIBUTES maxSdkVersion 30)
    qt_add_android_permission(appfirst_try NAME android.permission.ACCESS_FINE_LOCATION ATTRIBUTES maxSdkVersion 30)
    qt_add_android_permission(appfirst_try NAME android.permission.BLUETOOTH_SCAN ATTRIBUTES usesPermissionFlags neverForLocation)
    qt_add_android_permission(appfirst_try NAME android.permission.BLUETOOTH_CONNECT)
else()
    target_sources(appfirst_try PRIVATE handtracking_desktop.cpp)
    target_compile_definitions(appfirst_try PRIVATE
        HAND_TRACKER_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    set(tracking_files tracking/hand_tracker.py tracking/hand_landmarker.task)
    foreach(file IN LISTS tracking_files)
        configure_file("${file}" "${file}" COPYONLY)
    endforeach()
    install(FILES ${tracking_files} DESTINATION "${CMAKE_INSTALL_BINDIR}/tracking")
endif()

install(TARGETS appfirst_try
    BUNDLE DESTINATION .
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
