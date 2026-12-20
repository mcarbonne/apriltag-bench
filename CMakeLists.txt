# Built by bench.sh, which passes APRILTAG_SRC_DIR and the build type.
cmake_minimum_required(VERSION 3.20)
project(apriltag_bench LANGUAGES C)

set(CMAKE_C_STANDARD 99)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")

set(APRILTAG_SRC_DIR "" CACHE PATH "Path to an apriltag source checkout")
if(NOT APRILTAG_SRC_DIR)
    message(FATAL_ERROR "Pass -DAPRILTAG_SRC_DIR=/path/to/apriltag (or use bench.sh)")
endif()

set(BUILD_EXAMPLES OFF)
set(BUILD_PYTHON_WRAPPER OFF)
set(BUILD_TESTING OFF)
add_subdirectory("${APRILTAG_SRC_DIR}" "${CMAKE_BINARY_DIR}/apriltag-build" EXCLUDE_FROM_ALL)

# The apriltag commit ("<hash>" or "<hash>-dirty"), written in the header of --save files.
execute_process(
    COMMAND git -C "${APRILTAG_SRC_DIR}" describe --always --dirty --abbrev=40 --exclude "*"
    OUTPUT_VARIABLE APRILTAG_COMMIT OUTPUT_STRIP_TRAILING_WHITESPACE ERROR_QUIET
)
if(NOT APRILTAG_COMMIT)
    set(APRILTAG_COMMIT "unknown")
endif()

add_executable(apriltag_bench apriltag_bench.c)
target_link_libraries(apriltag_bench PRIVATE apriltag m)
target_compile_definitions(apriltag_bench PRIVATE APRILTAG_COMMIT="${APRILTAG_COMMIT}")
# -ffp-contract=off: no fused multiply-add, so that the scenes are bit-identical everywhere
target_compile_options(apriltag_bench PRIVATE -Wall -Wextra -Wpedantic -ffp-contract=off)
if(CMAKE_C_COMPILER_ID MATCHES "Clang")
    target_compile_options(apriltag_bench PRIVATE -Wno-gnu-zero-variadic-macro-arguments)
endif()
