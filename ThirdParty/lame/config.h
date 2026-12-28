/* LAME's configuration for Circularity: the encoder only, on macOS 13 or later,
 * for arm64 and x86_64 in one build. Written by hand in place of ./configure,
 * which makes a file for one processor at a time. LAME checks for AVX2 while
 * running, so the Intel half still works on Macs without it. */
#ifndef CIRCULARITY_LAME_CONFIG_H
#define CIRCULARITY_LAME_CONFIG_H

#include <inttypes.h>
#include <stdint.h>

#define PACKAGE "lame"
#define VERSION "4.1"
#define STDC_HEADERS 1
#define HAVE_ERRNO_H 1
#define HAVE_FCNTL_H 1
#define HAVE_FENV_H 1
#define HAVE_INTTYPES_H 1
#define HAVE_LIMITS_H 1
#define HAVE_MEMCPY 1
#define HAVE_STDINT_H 1
#define HAVE_STRCHR 1
#define HAVE_SYSCTLBYNAME 1
#define USE_FAST_LOG 1
#define NOANALYSIS 1

typedef float ieee754_float32_t;

#if defined(__x86_64__)
#define HAVE_SSE2_INTRINSICS 1
#define HAVE_AVX2_INTRINSICS 1
#elif defined(__aarch64__) || defined(__arm64__)
#define HAVE_NEON_INTRINSICS 1
#endif

#endif
