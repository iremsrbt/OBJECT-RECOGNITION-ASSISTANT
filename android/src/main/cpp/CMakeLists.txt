cmake_minimum_required(VERSION 3.10.2)
project("akil")

# Set C++ standard and features for NDK compatibility
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# Add compile flags directly
set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -fexceptions -frtti")

add_library(
akil           # Library name (used in System.loadLibrary)
SHARED
native-lib.cpp        # C++ source file
)

find_library(
log-lib
log
)

target_link_libraries(
akil
${log-lib}
atomic
m
)
