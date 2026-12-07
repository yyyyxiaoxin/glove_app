cmake_minimum_required(VERSION 3.16)

project(first_try VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.10 REQUIRED COMPONENTS Quick QuickControls2 Quick3D Multimedia)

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

if(WIN32)
    find_package(Qt6 REQUIRED COMPONENTS SerialPort)
    set(glove_qml GloveDashboard.qml GloveCard.qml GloveHandStatus.qml GloveScene.qml GloveReadings.qml GloveBindings.js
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
    set(glove_sources gloveport.cpp gloveport.h)
    target_link_libraries(appfirst_try PRIVATE Qt6::SerialPort)
endif()

qt_add_qml_module(appfirst_try
    URI first_try
    QML_FILES
        Main.qml
        HandRig.qml
        LandmarkOverlay.qml
        importedcontent/DemoHand.qml
        ${glove_qml}
    RESOURCES importedcontent/meshes/meshes_0__mesh.mesh ${glove_meshes}
    SOURCES handtracking.cpp handtracking.h ${glove_sources}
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

target_link_libraries(appfirst_try
    PRIVATE Qt6::Quick Qt6::QuickControls2 Qt6::Quick3D Qt6::Multimedia
)

if(ANDROID)
    target_sources(appfirst_try PRIVATE handtracking_android.cpp)

    set(android_package_dir "${CMAKE_CURRENT_BINARY_DIR}/android-package")
    set(qt_gradle_template "${QT6_INSTALL_PREFIX}/src/android/templates/build.gradle")
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${qt_gradle_template}")
    file(READ "${qt_gradle_template}" android_gradle)
    string(APPEND android_gradle [=[

dependencies {
    implementation 'com.google.mediapipe:tasks-vision:0.10.32'
}

android {
    androidResources {
        noCompress += 'task'
    }
}
]=])
    file(GENERATE OUTPUT "${android_package_dir}/build.gradle" CONTENT "${android_gradle}")
    set(android_bridge src/org/example/handpose/HandLandmarkerBridge.java)
    configure_file("android/${android_bridge}" "${android_package_dir}/${android_bridge}" COPYONLY)
    configure_file(tracking/hand_landmarker.task
        "${android_package_dir}/assets/hand_landmarker.task" COPYONLY)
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
    )
    qt_add_android_permission(appfirst_try NAME android.permission.CAMERA)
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
