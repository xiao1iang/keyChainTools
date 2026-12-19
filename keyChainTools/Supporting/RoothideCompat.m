//
//  RoothideCompat.m
//  keyChainTools
//
//  RootHide runtime compatibility layer.
//
//  Strategy
//  --------
//  The app must not link against libroothide: its install name is
//  @loader_path/.jbroot/usr/lib/libroothide.dylib, and because Xcode installs
//  the app into /var/containers/Bundle/Application/<UUID>/keyChainTools.app
//  (outside any jbroot), dyld aborts before main() looking for that path.
//
//  Instead we discover the jbroot at runtime and dlopen the real library from
//  it. If no RootHide library can be loaded but we still found a jbroot
//  directory, we implement the path translation ourselves ("roothide-path").
//  If no RootHide runtime exists at all we support Dopamine rootless
//  (/var/jb) or fall back to a pure identity stub. Nothing here ever dereferences
//  a libroothide symbol at link time; every entry point degrades gracefully.
//

#import "RoothideCompat.h"

#import <dlfcn.h>
#import <fcntl.h>
#import <limits.h>
#import <stdlib.h>
#import <string.h>
#import <sys/param.h>

/*
 * Keep every public entry point even when the app has no call sites yet.
 * The Swift layer does not invoke jbroot()/rootfs()/jbrand() today, so a plain
 * Release build would otherwise drop these symbols. Two attributes are needed:
 *   - used: on Mach-O clang lowers this to a .no_dead_strip directive, which
 *     the linker honours under DEAD_CODE_STRIPPING=YES, keeping the wrappers
 *     and their static dependencies alive.
 *   - visibility("default"): Release sets GCC_SYMBOLS_PRIVATE_EXTERN=YES
 *     (hidden visibility), which would make the symbols "private external" and
 *     invisible to `nm -gU`. Forcing default visibility exports them so they
 *     remain discoverable/global, matching the Debug behaviour.
 */
#if defined(__GNUC__) || defined(__clang__)
#define RH_COMPAT_USED __attribute__((used, visibility("default")))
#else
#define RH_COMPAT_USED
#endif

#pragma mark - Backend state

typedef enum {
    RHBACKEND_STUB = 0,
    RHBACKEND_ROOTHIDE,
    RHBACKEND_ROOTHIDE_PATH,
    RHBACKEND_DOPAMINE
} RHBACKEND;

typedef const char *(*rh_path_fn)(const char *);
typedef const char *(*rh_pathat_fn)(int, const char *);
typedef unsigned long long (*rh_brand_fn)(void);

static dispatch_once_t      g_once;
static RHBACKEND            g_backend = RHBACKEND_STUB;

static void                *g_handle = NULL;          /* dlopen handle, kept alive */
static char                *g_jbroot_path = NULL;     /* C copy of jbroot dir, or NULL */
static NSString            *g_jbroot_ns = nil;        /* jbroot dir as NSString, or nil */
static unsigned long long   g_jbrand = 0;             /* parsed brand for roothide-path */

static NSMutableDictionary *g_cache = nil;            /* path conversion cache */

/* Real libroothide entry points (only valid when backend == RHBACKEND_ROOTHIDE). */
static rh_path_fn   g_p_jbroot = NULL;
static rh_path_fn   g_p_rootfs = NULL;
static rh_brand_fn  g_p_jbrand = NULL;
static rh_path_fn   g_p_jbroot_alloc = NULL;
static rh_path_fn   g_p_rootfs_alloc = NULL;
static rh_pathat_fn g_p_jbrootat_alloc = NULL;

#pragma mark - Helpers

static const char *rh_backend_name(void) {
    switch (g_backend) {
        case RHBACKEND_ROOTHIDE:      return "roothide";
        case RHBACKEND_ROOTHIDE_PATH: return "roothide-path";
        case RHBACKEND_DOPAMINE:      return "dopamine-rootless";
        case RHBACKEND_STUB:
        default:                      return "stub";
    }
}

/* True when the last path component looks like ".jbroot-" + 16 hex chars. */
static BOOL rh_isJbrootName(NSString *name) {
    if (name.length != 24) { // len(".jbroot-") == 8, + 16 hex == 24
        return NO;
    }
    if (![name hasPrefix:@".jbroot-"]) {
        return NO;
    }
    static NSCharacterSet *nonHex = nil;
    static dispatch_once_t hexOnce;
    dispatch_once(&hexOnce, ^{
        nonHex = [[NSCharacterSet characterSetWithCharactersInString:
                   @"0123456789abcdefABCDEF"] invertedSet];
    });
    NSString *hex = [name substringFromIndex:8];
    return [hex rangeOfCharacterFromSet:nonHex].location == NSNotFound;
}

/* Path-prefix test that respects a '/' boundary. */
static BOOL rh_hasPathPrefix(NSString *path, NSString *prefix) {
    if (![path hasPrefix:prefix]) {
        return NO;
    }
    if (path.length == prefix.length) {
        return YES;
    }
    return [path characterAtIndex:prefix.length] == '/';
}

/* Walk up from the running bundle looking for a .jbroot-<16hex> ancestor. */
static NSString *rh_findJbrootFromBundle(void) {
    NSString *path = NSBundle.mainBundle.bundlePath;
    while (path.length > 1) {
        if (rh_isJbrootName(path.lastPathComponent)) {
            return path;
        }
        NSString *parent = [path stringByDeletingLastPathComponent];
        if (parent.length == 0 || [parent isEqualToString:path]) {
            break;
        }
        path = parent;
    }
    return nil;
}

/* Collect .jbroot-<16hex> directories up to depth 2 under `base`. */
static void rh_scanBase(NSString *base, NSMutableArray<NSString *> *out) {
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:base isDirectory:&isDir] || !isDir) {
        return;
    }
    NSArray<NSString *> *children = [fm contentsOfDirectoryAtPath:base error:NULL];
    for (NSString *child in children) {
        NSString *childPath = [base stringByAppendingPathComponent:child];
        if (rh_isJbrootName(child)) {
            [out addObject:childPath];
            continue;
        }
        // One more level down: e.g. Application/<UUID>/.jbroot-<16hex>.
        BOOL childIsDir = NO;
        if ([fm fileExistsAtPath:childPath isDirectory:&childIsDir] && childIsDir) {
            NSArray<NSString *> *grandChildren =
                [fm contentsOfDirectoryAtPath:childPath error:NULL];
            for (NSString *gc in grandChildren) {
                if (rh_isJbrootName(gc)) {
                    [out addObject:[childPath stringByAppendingPathComponent:gc]];
                }
            }
        }
    }
}

/* Pick the best candidate: prefer ones containing libroothide.dylib, then
   sort remaining ties by directory modification time (newest first). */
static NSString *rh_bestCandidate(NSArray<NSString *> *candidates) {
    if (candidates.count == 0) {
        return nil;
    }
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableArray<NSDictionary *> *rows = [NSMutableArray array];
    for (NSString *candidate in candidates) {
        BOOL hasLib = [fm fileExistsAtPath:
                       [candidate stringByAppendingPathComponent:@"usr/lib/libroothide.dylib"]];
        NSDictionary *attrs = [fm attributesOfItemAtPath:candidate error:NULL];
        NSDate *mtime = attrs[NSFileModificationDate] ?: [NSDate distantPast];
        [rows addObject:@{ @"path": candidate,
                           @"hasLib": @(hasLib),
                           @"mtime": mtime }];
    }
    [rows sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        BOOL la = [a[@"hasLib"] boolValue];
        BOOL lb = [b[@"hasLib"] boolValue];
        if (la != lb) {
            return la ? NSOrderedAscending : NSOrderedDescending;
        }
        return [b[@"mtime"] compare:a[@"mtime"]]; // newest first
    }];
    return rows.firstObject[@"path"];
}

/* Discover a jbroot directory, or nil. */
static NSString *rh_discoverJbroot(void) {
    // (a) Ancestor of the running bundle (app installed inside a jbroot).
    NSString *fromBundle = rh_findJbrootFromBundle();
    if (fromBundle) {
        return fromBundle;
    }

    // (b) Scan common container roots for .jbroot-<16hex> directories.
    NSMutableArray<NSString *> *candidates = [NSMutableArray array];
    NSArray<NSString *> *bases = @[
        @"/var/containers/Bundle/Application",
        @"/private/var/containers/Bundle/Application",
        @"/var/mobile/Containers/Shared/AppGroup",
    ];
    for (NSString *base in bases) {
        rh_scanBase(base, candidates);
    }
    return rh_bestCandidate(candidates);
}

/* Parse the 16 hex digits out of ".jbroot-XXXXXXXXXXXXXXXX". */
static unsigned long long rh_brandFromName(NSString *name) {
    if (name.length != 24 || ![name hasPrefix:@".jbroot-"]) {
        return 0;
    }
    NSString *hex = [name substringFromIndex:8];
    unsigned long long value = 0;
    NSScanner *scanner = [NSScanner scannerWithString:hex];
    if (![scanner scanHexLongLong:&value]) {
        return 0;
    }
    return value;
}

#pragma mark - Path transforms (used when we are not calling the real library)

static NSString *rh_roothide_path_jbroot(NSString *path) {
    if (![path hasPrefix:@"/"] || g_jbroot_ns == nil) {
        return path; // relative / unknown -> leave untouched
    }
    return [g_jbroot_ns stringByAppendingString:path];
}

static NSString *rh_roothide_path_rootfs(NSString *path) {
    if (g_jbroot_ns == nil) {
        return path;
    }
    if ([path isEqualToString:g_jbroot_ns]) {
        return @"/";
    }
    if (rh_hasPathPrefix(path, g_jbroot_ns)) {
        NSString *stripped = [path substringFromIndex:g_jbroot_ns.length];
        return stripped.length ? stripped : @"/";
    }
    return path;
}

static NSString *rh_dopamine_jbroot(NSString *path) {
    if (![path hasPrefix:@"/"]) {
        return path;
    }
    if ([path isEqualToString:@"/var/jb"] || [path hasPrefix:@"/var/jb/"]) {
        return path; // already under /var/jb
    }
    static NSArray<NSString *> *prefixes = nil;
    static dispatch_once_t prefixOnce;
    dispatch_once(&prefixOnce, ^{
        prefixes = @[ @"/usr", @"/Library", @"/bin", @"/sbin", @"/etc",
                      @"/Applications", @"/var/lib", @"/var/apt", @"/var/cache",
                      @"/var/run", @"/private/preboot" ];
    });
    for (NSString *prefix in prefixes) {
        if (rh_hasPathPrefix(path, prefix)) {
            return [@"/var/jb" stringByAppendingString:path];
        }
    }
    return path;
}

static NSString *rh_dopamine_rootfs(NSString *path) {
    if ([path isEqualToString:@"/var/jb"]) {
        return @"/";
    }
    if ([path hasPrefix:@"/var/jb/"]) {
        return [path substringFromIndex:7]; // len("/var/jb") == 7
    }
    return path;
}

static NSString *rh_transform_jbroot(NSString *path) {
    if (path == nil) {
        return nil;
    }
    switch (g_backend) {
        case RHBACKEND_ROOTHIDE_PATH: return rh_roothide_path_jbroot(path);
        case RHBACKEND_DOPAMINE:      return rh_dopamine_jbroot(path);
        case RHBACKEND_STUB:
        case RHBACKEND_ROOTHIDE:
        default:                      return path;
    }
}

static NSString *rh_transform_rootfs(NSString *path) {
    if (path == nil) {
        return nil;
    }
    switch (g_backend) {
        case RHBACKEND_ROOTHIDE_PATH: return rh_roothide_path_rootfs(path);
        case RHBACKEND_DOPAMINE:      return rh_dopamine_rootfs(path);
        case RHBACKEND_STUB:
        case RHBACKEND_ROOTHIDE:
        default:                      return path;
    }
}

/* Cache an NSString result and return a stable C string valid for the process
   lifetime (the dictionary retains the string, so its UTF8 buffer survives). */
static const char *rh_cached(const char *kind, NSString *value) {
    if (value == nil) {
        return NULL;
    }
    NSString *key = [NSString stringWithFormat:@"%s:%@", kind, value];
    @synchronized (g_cache) {
        NSString *stored = g_cache[key];
        if (stored == nil) {
            g_cache[key] = value;
            stored = value;
        }
        return [stored UTF8String];
    }
}

#pragma mark - Initialization

static void rh_do_init(void) {
    g_cache = [[NSMutableDictionary alloc] init];

    NSString *jbroot = rh_discoverJbroot();

    if (jbroot != nil) {
        g_jbroot_path = strdup(jbroot.UTF8String);
        g_jbroot_ns = [jbroot copy];
        g_jbrand = rh_brandFromName(jbroot.lastPathComponent);

        NSString *libPath = [jbroot stringByAppendingPathComponent:@"usr/lib/libroothide.dylib"];
        void *handle = dlopen(libPath.fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL);
        if (handle != NULL) {
            g_p_jbroot          = (rh_path_fn)dlsym(handle, "jbroot");
            g_p_rootfs          = (rh_path_fn)dlsym(handle, "rootfs");
            g_p_jbrand          = (rh_brand_fn)dlsym(handle, "jbrand");
            g_p_jbroot_alloc    = (rh_path_fn)dlsym(handle, "jbroot_alloc");
            g_p_rootfs_alloc    = (rh_path_fn)dlsym(handle, "rootfs_alloc");
            g_p_jbrootat_alloc  = (rh_pathat_fn)dlsym(handle, "jbrootat_alloc");

            if (g_p_jbroot != NULL && g_p_rootfs != NULL && g_p_jbrand != NULL) {
                g_backend = RHBACKEND_ROOTHIDE;
                g_handle = handle; // keep alive so the function pointers stay valid
            } else {
                // Loaded but missing key symbols: fall back to our own translation.
                dlclose(handle);
                g_p_jbroot = g_p_rootfs = NULL;
                g_p_jbrand = NULL;
                g_p_jbroot_alloc = g_p_rootfs_alloc = NULL;
                g_p_jbrootat_alloc = NULL;
                g_backend = RHBACKEND_ROOTHIDE_PATH;
            }
        } else {
            // Directory exists but the library could not be loaded.
            g_backend = RHBACKEND_ROOTHIDE_PATH;
        }
    } else {
        BOOL isDir = NO;
        NSFileManager *fm = [NSFileManager defaultManager];
        if ([fm fileExistsAtPath:@"/var/jb" isDirectory:&isDir] && isDir) {
            g_backend = RHBACKEND_DOPAMINE;
        } else {
            g_backend = RHBACKEND_STUB;
        }
    }

    NSLog(@"[RoothideCompat] backend=%s jbroot=%s",
          rh_backend_name(),
          g_jbroot_path ? g_jbroot_path : "(none)");
}

static void rh_init_once(void) {
    dispatch_once(&g_once, ^{
        rh_do_init();
    });
}

#pragma mark - Public C API

RH_COMPAT_USED const char *rh_compat_backend(void) {
    rh_init_once();
    return rh_backend_name();
}

RH_COMPAT_USED const char *jbroot(const char *path) {
    rh_init_once();
    if (path == NULL) {
        return NULL;
    }
    if (g_backend == RHBACKEND_ROOTHIDE && g_p_jbroot != NULL) {
        return g_p_jbroot(path);
    }
    if (path[0] == '\0') {
        return path;
    }
    @autoreleasepool {
        NSString *in = [NSString stringWithUTF8String:path];
        if (in == nil) {
            return path;
        }
        return rh_cached("jbroot", rh_transform_jbroot(in));
    }
}

RH_COMPAT_USED const char *rootfs(const char *path) {
    rh_init_once();
    if (path == NULL) {
        return NULL;
    }
    if (g_backend == RHBACKEND_ROOTHIDE && g_p_rootfs != NULL) {
        return g_p_rootfs(path);
    }
    if (path[0] == '\0') {
        return path;
    }
    @autoreleasepool {
        NSString *in = [NSString stringWithUTF8String:path];
        if (in == nil) {
            return path;
        }
        return rh_cached("rootfs", rh_transform_rootfs(in));
    }
}

RH_COMPAT_USED const char *jbroot_alloc(const char *path) {
    rh_init_once();
    if (path == NULL) {
        return NULL;
    }
    if (g_backend == RHBACKEND_ROOTHIDE && g_p_jbroot_alloc != NULL) {
        return g_p_jbroot_alloc(path);
    }
    const char *result = jbroot(path);
    return result ? strdup(result) : NULL;
}

RH_COMPAT_USED const char *rootfs_alloc(const char *path) {
    rh_init_once();
    if (path == NULL) {
        return NULL;
    }
    if (g_backend == RHBACKEND_ROOTHIDE && g_p_rootfs_alloc != NULL) {
        return g_p_rootfs_alloc(path);
    }
    const char *result = rootfs(path);
    return result ? strdup(result) : NULL;
}

RH_COMPAT_USED const char *jbrootat_alloc(int fd, const char *path) {
    rh_init_once();
    if (g_backend == RHBACKEND_ROOTHIDE && g_p_jbrootat_alloc != NULL) {
        return g_p_jbrootat_alloc(fd, path);
    }
    if (path == NULL) {
        return NULL;
    }
    @autoreleasepool {
        NSString *relative = [NSString stringWithUTF8String:path];
        if (relative == nil) {
            return NULL;
        }
        NSString *absolute = relative;
        if (![relative isAbsolutePath]) {
            char buf[PATH_MAX];
            buf[0] = '\0';
#ifdef F_GETPATH
            if (fcntl(fd, F_GETPATH, buf) == 0 && buf[0] != '\0') {
                NSString *base = [NSString stringWithUTF8String:buf];
                if (base != nil) {
                    absolute = [base stringByAppendingPathComponent:relative];
                }
            }
#endif
        }
        const char *result = jbroot(absolute.UTF8String);
        return result ? strdup(result) : NULL;
    }
}

RH_COMPAT_USED unsigned long long jbrand(void) {
    rh_init_once();
    if (g_backend == RHBACKEND_ROOTHIDE && g_p_jbrand != NULL) {
        return g_p_jbrand();
    }
    // "roothide-path" parsed it from the directory name; others return 0.
    return g_jbrand;
}

#pragma mark - Objective-C overloads

NSString * _Nonnull __attribute__((overloadable, used, visibility("default"))) jbroot(NSString * _Nonnull path) {
    rh_init_once();
    if (path == nil) {
        return path;
    }
    if (g_backend == RHBACKEND_ROOTHIDE && g_p_jbroot != NULL) {
        const char *result = g_p_jbroot(path.fileSystemRepresentation);
        if (result != NULL) {
            NSString *converted = [NSString stringWithUTF8String:result];
            if (converted != nil) {
                return converted;
            }
        }
        return path;
    }
    return rh_transform_jbroot(path);
}

NSString * _Nonnull __attribute__((overloadable, used, visibility("default"))) rootfs(NSString * _Nonnull path) {
    rh_init_once();
    if (path == nil) {
        return path;
    }
    if (g_backend == RHBACKEND_ROOTHIDE && g_p_rootfs != NULL) {
        const char *result = g_p_rootfs(path.fileSystemRepresentation);
        if (result != NULL) {
            NSString *converted = [NSString stringWithUTF8String:result];
            if (converted != nil) {
                return converted;
            }
        }
        return path;
    }
    return rh_transform_rootfs(path);
}
