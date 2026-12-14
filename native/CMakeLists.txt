cmake_minimum_required(VERSION 3.20)
project(nova68cpu C)

set(MUSASHI_DIR ${CMAKE_CURRENT_SOURCE_DIR}/musashi)
set(GEN_DIR ${CMAKE_CURRENT_BINARY_DIR}/generated)
# The finished library ends up here, without configuration subfolders (Release/ on Windows).
set(NOVA68_OUT_DIR ${CMAKE_CURRENT_SOURCE_DIR}/bin CACHE PATH "Output directory")

# 1. Musashi's code generator creates m68kops.c/h from m68k_in.c.
add_executable(m68kmake ${MUSASHI_DIR}/m68kmake.c)
if(MSVC)
  target_compile_definitions(m68kmake PRIVATE _CRT_SECURE_NO_WARNINGS)
endif()

file(MAKE_DIRECTORY ${GEN_DIR})
add_custom_command(
  OUTPUT ${GEN_DIR}/m68kops.c ${GEN_DIR}/m68kops.h
  COMMAND m68kmake ${GEN_DIR} ${MUSASHI_DIR}/m68k_in.c
  DEPENDS m68kmake ${MUSASHI_DIR}/m68k_in.c
  COMMENT "Genererar Musashi m68kops.c")

# 2. The shared library that C# loads.
add_library(nova68cpu SHARED
  nova68cpu/nova68cpu.c
  nova68cpu/nova68fpu.c
  ${MUSASHI_DIR}/m68kcpu.c
  ${MUSASHI_DIR}/m68kdasm.c
  ${MUSASHI_DIR}/softfloat/softfloat.c
  ${GEN_DIR}/m68kops.c
  # a second Musashi, the Atari ST's 68000, for the host's SNDH player (st68/st68conf.h)
  st68/st68.c
  st68/st68cpu.c
  st68/st68ops.c)

target_include_directories(nova68cpu PRIVATE ${MUSASHI_DIR} ${GEN_DIR})

# Musashi configuration (m68kconf.h uses #ifndef, so we can control it from here).
target_compile_definitions(nova68cpu PRIVATE
  M68K_EMULATE_PMMU=0          # Nova 68 has no MMU
  M68K_EMULATE_ADDRESS_ERROR=0 # 040: unaligned access is allowed
  M68K_INSTRUCTION_HOOK=M68K_OPT_SPECIFY_HANDLER # the debugger: see nova68cpu/nova68hook.h
  NOVA68_BUILDING_DLL)

if(MSVC)
  target_compile_definitions(nova68cpu PRIVATE _CRT_SECURE_NO_WARNINGS)
  target_compile_options(nova68cpu PRIVATE /FI${CMAKE_CURRENT_SOURCE_DIR}/nova68cpu/nova68hook.h)
else()
  target_compile_options(nova68cpu PRIVATE -O2 -fvisibility=hidden -fno-common -w
    -include ${CMAKE_CURRENT_SOURCE_DIR}/nova68cpu/nova68hook.h)
endif()

if(NOT WIN32)
  target_link_libraries(nova68cpu PRIVATE m)
endif()

set_target_properties(nova68cpu PROPERTIES
  LIBRARY_OUTPUT_DIRECTORY $<1:${NOVA68_OUT_DIR}>
  RUNTIME_OUTPUT_DIRECTORY $<1:${NOVA68_OUT_DIR}>)
