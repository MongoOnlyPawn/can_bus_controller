include(cmake/SystemLink.cmake)
include(cmake/LibFuzzer.cmake)
include(CMakeDependentOption)
include(CheckCXXCompilerFlag)


include(CheckCXXSourceCompiles)


macro(can_bus_controller_supports_sanitizers)
  if((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND NOT WIN32)

    message(STATUS "Sanity checking UndefinedBehaviorSanitizer, it should be supported on this platform")
    set(TEST_PROGRAM "int main() { return 0; }")

    # Check if UndefinedBehaviorSanitizer works at link time
    set(CMAKE_REQUIRED_FLAGS "-fsanitize=undefined")
    set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=undefined")
    check_cxx_source_compiles("${TEST_PROGRAM}" HAS_UBSAN_LINK_SUPPORT)

    if(HAS_UBSAN_LINK_SUPPORT)
      message(STATUS "UndefinedBehaviorSanitizer is supported at both compile and link time.")
      set(SUPPORTS_UBSAN ON)
    else()
      message(WARNING "UndefinedBehaviorSanitizer is NOT supported at link time.")
      set(SUPPORTS_UBSAN OFF)
    endif()
  else()
    set(SUPPORTS_UBSAN OFF)
  endif()

  if((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND WIN32)
    set(SUPPORTS_ASAN OFF)
  else()
    if (NOT WIN32)
      message(STATUS "Sanity checking AddressSanitizer, it should be supported on this platform")
      set(TEST_PROGRAM "int main() { return 0; }")

      # Check if AddressSanitizer works at link time
      set(CMAKE_REQUIRED_FLAGS "-fsanitize=address")
      set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=address")
      check_cxx_source_compiles("${TEST_PROGRAM}" HAS_ASAN_LINK_SUPPORT)

      if(HAS_ASAN_LINK_SUPPORT)
        message(STATUS "AddressSanitizer is supported at both compile and link time.")
        set(SUPPORTS_ASAN ON)
      else()
        message(WARNING "AddressSanitizer is NOT supported at link time.")
        set(SUPPORTS_ASAN OFF)
      endif()
    else()
      set(SUPPORTS_ASAN ON)
    endif()
  endif()
endmacro()

macro(can_bus_controller_setup_options)
  option(can_bus_controller_ENABLE_HARDENING "Enable hardening" ON)
  option(can_bus_controller_ENABLE_COVERAGE "Enable coverage reporting" OFF)
  cmake_dependent_option(
    can_bus_controller_ENABLE_GLOBAL_HARDENING
    "Attempt to push hardening options to built dependencies"
    ON
    can_bus_controller_ENABLE_HARDENING
    OFF)

  can_bus_controller_supports_sanitizers()

  if(NOT PROJECT_IS_TOP_LEVEL OR can_bus_controller_PACKAGING_MAINTAINER_MODE)
    option(can_bus_controller_ENABLE_IPO "Enable IPO/LTO" OFF)
    option(can_bus_controller_WARNINGS_AS_ERRORS "Treat Warnings As Errors" OFF)
    option(can_bus_controller_ENABLE_USER_LINKER "Enable user-selected linker" OFF)
    option(can_bus_controller_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" OFF)
    option(can_bus_controller_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(can_bus_controller_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" OFF)
    option(can_bus_controller_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(can_bus_controller_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(can_bus_controller_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(can_bus_controller_ENABLE_CLANG_TIDY "Enable clang-tidy" OFF)
    option(can_bus_controller_ENABLE_CPPCHECK "Enable cpp-check analysis" OFF)
    option(can_bus_controller_ENABLE_PCH "Enable precompiled headers" OFF)
    option(can_bus_controller_ENABLE_CACHE "Enable ccache" OFF)
  else()
    option(can_bus_controller_ENABLE_IPO "Enable IPO/LTO" ON)
    option(can_bus_controller_WARNINGS_AS_ERRORS "Treat Warnings As Errors" ON)
    option(can_bus_controller_ENABLE_USER_LINKER "Enable user-selected linker" OFF)
    option(can_bus_controller_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" ${SUPPORTS_ASAN})
    option(can_bus_controller_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(can_bus_controller_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" ${SUPPORTS_UBSAN})
    option(can_bus_controller_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(can_bus_controller_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(can_bus_controller_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(can_bus_controller_ENABLE_CLANG_TIDY "Enable clang-tidy" ON)
    option(can_bus_controller_ENABLE_CPPCHECK "Enable cpp-check analysis" ON)
    option(can_bus_controller_ENABLE_PCH "Enable precompiled headers" OFF)
    option(can_bus_controller_ENABLE_CACHE "Enable ccache" ON)
  endif()

  if(NOT PROJECT_IS_TOP_LEVEL)
    mark_as_advanced(
      can_bus_controller_ENABLE_IPO
      can_bus_controller_WARNINGS_AS_ERRORS
      can_bus_controller_ENABLE_USER_LINKER
      can_bus_controller_ENABLE_SANITIZER_ADDRESS
      can_bus_controller_ENABLE_SANITIZER_LEAK
      can_bus_controller_ENABLE_SANITIZER_UNDEFINED
      can_bus_controller_ENABLE_SANITIZER_THREAD
      can_bus_controller_ENABLE_SANITIZER_MEMORY
      can_bus_controller_ENABLE_UNITY_BUILD
      can_bus_controller_ENABLE_CLANG_TIDY
      can_bus_controller_ENABLE_CPPCHECK
      can_bus_controller_ENABLE_COVERAGE
      can_bus_controller_ENABLE_PCH
      can_bus_controller_ENABLE_CACHE)
  endif()

  can_bus_controller_check_libfuzzer_support(LIBFUZZER_SUPPORTED)
  if(LIBFUZZER_SUPPORTED AND (can_bus_controller_ENABLE_SANITIZER_ADDRESS OR can_bus_controller_ENABLE_SANITIZER_THREAD OR can_bus_controller_ENABLE_SANITIZER_UNDEFINED))
    set(DEFAULT_FUZZER ON)
  else()
    set(DEFAULT_FUZZER OFF)
  endif()

  option(can_bus_controller_BUILD_FUZZ_TESTS "Enable fuzz testing executable" ${DEFAULT_FUZZER})

endmacro()

macro(can_bus_controller_global_options)
  if(can_bus_controller_ENABLE_IPO)
    include(cmake/InterproceduralOptimization.cmake)
    can_bus_controller_enable_ipo()
  endif()

  can_bus_controller_supports_sanitizers()

  if(can_bus_controller_ENABLE_HARDENING AND can_bus_controller_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR can_bus_controller_ENABLE_SANITIZER_UNDEFINED
       OR can_bus_controller_ENABLE_SANITIZER_ADDRESS
       OR can_bus_controller_ENABLE_SANITIZER_THREAD
       OR can_bus_controller_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    message("${can_bus_controller_ENABLE_HARDENING} ${ENABLE_UBSAN_MINIMAL_RUNTIME} ${can_bus_controller_ENABLE_SANITIZER_UNDEFINED}")
    can_bus_controller_enable_hardening(can_bus_controller_options ON ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()
endmacro()

macro(can_bus_controller_local_options)
  if(PROJECT_IS_TOP_LEVEL)
    include(cmake/StandardProjectSettings.cmake)
  endif()

  add_library(can_bus_controller_warnings INTERFACE)
  add_library(can_bus_controller_options INTERFACE)

  include(cmake/CompilerWarnings.cmake)
  can_bus_controller_set_project_warnings(
    can_bus_controller_warnings
    ${can_bus_controller_WARNINGS_AS_ERRORS}
    ""
    ""
    ""
    "")

  if(can_bus_controller_ENABLE_USER_LINKER)
    include(cmake/Linker.cmake)
    can_bus_controller_configure_linker(can_bus_controller_options)
  endif()

  include(cmake/Sanitizers.cmake)
  can_bus_controller_enable_sanitizers(
    can_bus_controller_options
    ${can_bus_controller_ENABLE_SANITIZER_ADDRESS}
    ${can_bus_controller_ENABLE_SANITIZER_LEAK}
    ${can_bus_controller_ENABLE_SANITIZER_UNDEFINED}
    ${can_bus_controller_ENABLE_SANITIZER_THREAD}
    ${can_bus_controller_ENABLE_SANITIZER_MEMORY})

  set_target_properties(can_bus_controller_options PROPERTIES UNITY_BUILD ${can_bus_controller_ENABLE_UNITY_BUILD})

  if(can_bus_controller_ENABLE_PCH)
    target_precompile_headers(
      can_bus_controller_options
      INTERFACE
      <vector>
      <string>
      <utility>)
  endif()

  if(can_bus_controller_ENABLE_CACHE)
    include(cmake/Cache.cmake)
    can_bus_controller_enable_cache()
  endif()

  include(cmake/StaticAnalyzers.cmake)
  if(can_bus_controller_ENABLE_CLANG_TIDY)
    can_bus_controller_enable_clang_tidy(can_bus_controller_options ${can_bus_controller_WARNINGS_AS_ERRORS})
  endif()

  if(can_bus_controller_ENABLE_CPPCHECK)
    can_bus_controller_enable_cppcheck(${can_bus_controller_WARNINGS_AS_ERRORS} "" # override cppcheck options
    )
  endif()

  if(can_bus_controller_ENABLE_COVERAGE)
    include(cmake/Tests.cmake)
    can_bus_controller_enable_coverage(can_bus_controller_options)
  endif()

  if(can_bus_controller_WARNINGS_AS_ERRORS)
    check_cxx_compiler_flag("-Wl,--fatal-warnings" LINKER_FATAL_WARNINGS)
    if(LINKER_FATAL_WARNINGS)
      # This is not working consistently, so disabling for now
      # target_link_options(can_bus_controller_options INTERFACE -Wl,--fatal-warnings)
    endif()
  endif()

  if(can_bus_controller_ENABLE_HARDENING AND NOT can_bus_controller_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR can_bus_controller_ENABLE_SANITIZER_UNDEFINED
       OR can_bus_controller_ENABLE_SANITIZER_ADDRESS
       OR can_bus_controller_ENABLE_SANITIZER_THREAD
       OR can_bus_controller_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    can_bus_controller_enable_hardening(can_bus_controller_options OFF ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()

endmacro()
