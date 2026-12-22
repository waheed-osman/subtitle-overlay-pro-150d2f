cmake_minimum_required(VERSION 3.14)

set(PROJECT_NAME "overlay_native")
project(${PROJECT_NAME} LANGUAGES CXX)

cmake_policy(VERSION 3.14...3.25)

set(PLUGIN_NAME "overlay_native_plugin")

list(APPEND PLUGIN_SOURCES
  "overlay_native_plugin.cpp"
  "overlay_native_plugin.h"
)

add_library(${PLUGIN_NAME} SHARED
  "include/overlay_native/overlay_native_plugin_c_api.h"
  "overlay_native_plugin_c_api.cpp"
  ${PLUGIN_SOURCES}
)

apply_standard_settings(${PLUGIN_NAME})

set_target_properties(${PLUGIN_NAME} PROPERTIES
  CXX_VISIBILITY_PRESET hidden)
target_compile_definitions(${PLUGIN_NAME} PRIVATE FLUTTER_PLUGIN_IMPL)
target_compile_definitions(${PLUGIN_NAME} PRIVATE NOMINMAX UNICODE _UNICODE)

target_include_directories(${PLUGIN_NAME} INTERFACE
  "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE
  flutter
  flutter_wrapper_plugin
  ole32
  user32
  gdi32
  shell32
)

set(overlay_native_bundled_libraries
  ""
  PARENT_SCOPE
)
