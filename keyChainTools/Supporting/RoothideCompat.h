//
//  RoothideCompat.h
//  keyChainTools
//
//  RootHide runtime compatibility layer.
//
//  This header intentionally does NOT include <roothide.h> or any other
//  libroothide header. The app never links against libroothide directly;
//  instead RoothideCompat.m discovers the jbroot at runtime and loads
//  <jbroot>/usr/lib/libroothide.dylib with dlopen(). When no RootHide
//  runtime is present we fall back to a Dopamine rootless translation or a
//  plain identity stub, so the app launches in a normal App container.
//
//  The C API mirrors libs/roothide-devkit/libroothide/libroothide.h so the
//  existing Swift source can keep calling jbroot(...) / rootfs(...) /
//  jbrand() unchanged through the bridging header.
//

#ifndef ROOTHIDE_COMPAT_H
#define ROOTHIDE_COMPAT_H

#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wnullability-completeness"

#ifdef __OBJC__
#import <Foundation/Foundation.h>
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* Convert a rootfs-based path to a jbroot-based path (auto cached). */
const char *jbroot(const char *path);

/* Convert a jbroot-based path to a rootfs-based path (auto cached). */
const char *rootfs(const char *path);

/* Same as jbroot()/rootfs() but the caller must free() the result. */
const char *jbroot_alloc(const char *path);              /* free() after use */
const char *rootfs_alloc(const char *path);              /* free() after use */
const char *jbrootat_alloc(int fd, const char *path);    /* free() after use */

/* System-wide random value of the current jailbreak state. 0 when unknown. */
unsigned long long jbrand(void);

/*
 * Diagnostic: name of the active backend as a static string.
 * One of: "roothide", "roothide-path", "dopamine-rootless", "stub".
 */
const char *rh_compat_backend(void);

#ifdef __OBJC__
NSString * _Nonnull __attribute__((overloadable)) jbroot(NSString * _Nonnull path);
NSString * _Nonnull __attribute__((overloadable)) rootfs(NSString * _Nonnull path);
#endif

#ifdef __cplusplus
}
#endif

#pragma GCC diagnostic pop

#endif /* ROOTHIDE_COMPAT_H */
