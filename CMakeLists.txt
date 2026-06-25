cmake_minimum_required(VERSION 3.16)

project(TerraSdkCMakeMigration LANGUAGES C CXX)

include(CTest)

set(TERRA_SDK_SOURCE_ROOT
    "${CMAKE_CURRENT_SOURCE_DIR}/.."
    CACHE PATH "Workspace source root that contains spacelib and ratman")
set(TERRA_SDK_SPACELIB_SOURCE_DIR
    "${TERRA_SDK_SOURCE_ROOT}/spacelib"
    CACHE PATH "spacelib source directory")
set(TERRA_SDK_RATMAN_SOURCE_DIR
    "${TERRA_SDK_SOURCE_ROOT}/ratman"
    CACHE PATH "ratman source directory")

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")

include(CompilerOptions)
include(InstallLayout)
include(Dependencies)
include(TargetHelpers)
include(RatmanBaseTargets)
include(RatmanCoreTargets)
include(RatmanAppTargets)
include(RatmanServiceTargets)
include(RatmanSdkSmokeTests)

terra_sdk_write_artifact_registry("${CMAKE_CURRENT_BINARY_DIR}/terra_sdk_cmake_artifacts.tsv")

message(STATUS "Terra SDK source root: ${TERRA_SDK_SOURCE_ROOT}")
message(STATUS "spacelib source dir: ${TERRA_SDK_SPACELIB_SOURCE_DIR}")
message(STATUS "ratman source dir: ${TERRA_SDK_RATMAN_SOURCE_DIR}")
message(STATUS "install prefix: ${CMAKE_INSTALL_PREFIX}")

if(EXISTS "${TERRA_SDK_SPACELIB_SOURCE_DIR}/CMakeLists.txt")
    message(STATUS "spacelib CMake project detected")
else()
    message(WARNING "spacelib CMake project not found at ${TERRA_SDK_SPACELIB_SOURCE_DIR}")
endif()

if(EXISTS "${TERRA_SDK_RATMAN_SOURCE_DIR}/ratman/ratman.pro")
    message(STATUS "ratman qmake project detected")
else()
    message(WARNING "ratman qmake project not found at ${TERRA_SDK_RATMAN_SOURCE_DIR}")
endif()

set(_terra_sdk_cmake_smoke_dependencies)
foreach(_terra_sdk_smoke_target
        vic_base_math
        vic_base_xml
        vic_base_img
        vic_base_curlstream
        vic_base_fetcher
        vic_base_qxml
        vic_base_mpi
        vic_base_gl
        vic_base_persistent
        vic_core_vfs
        vic_core_geo_base
        vic_core_geo_srs
        vic_core_geo_builder
        vic_core_cbdam_geo
        vic_core_cbdam_base
        vic_core_ratman
        vic_app_geo_raster_quadtree_builder
        vic_app_cbdam_mpi_builder
        vic_app_cbdam_viewer
        vic_app_ratman_nav3d
        vic_service_mod_victms
        terra_sdk_sdk_smoke_tests)
    if(TARGET ${_terra_sdk_smoke_target})
        list(APPEND _terra_sdk_cmake_smoke_dependencies ${_terra_sdk_smoke_target})
    endif()
endforeach()

add_custom_target(terra_sdk_cmake_smoke ALL
    COMMAND "${CMAKE_COMMAND}" -E echo "Terra SDK CMake migration skeleton configured"
    DEPENDS ${_terra_sdk_cmake_smoke_dependencies}
    VERBATIM)
