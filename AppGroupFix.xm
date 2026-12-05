#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <Security/Security.h>
#import <dlfcn.h>
#import <mach/mach.h>
#import <mach/vm_map.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <string.h>

// 1. Direct GOT Pointer Patching (works on iOS 18-27 LC_DYLD_CHAINED_FIXUPS binaries
//    like VoyagerLibs.framework where dysymtab->nindirectsyms == 0).
//    Fixes LinkedIn's launch crash inside SecRequestSharedWebCredential when signed
//    with a wildcard cert (associated-domains = "*" NSString instead of NSArray).

static void hooked_SecRequestSharedWebCredential(CFStringRef fqdn, CFStringRef account,
                                                 void (^completionHandler)(CFArrayRef credentials, CFErrorRef error)) {
    (void)fqdn;
    (void)account;
    if (completionHandler) {
        dispatch_async(dispatch_get_main_queue(), ^{
            completionHandler(NULL, NULL);
        });
    }
}

static void hooked_SecAddSharedWebCredential(CFStringRef fqdn, CFStringRef account, CFStringRef password,
                                             void (^completionHandler)(CFErrorRef error)) {
    (void)fqdn;
    (void)account;
    (void)password;
    if (completionHandler) {
        dispatch_async(dispatch_get_main_queue(), ^{
            completionHandler(NULL);
        });
    }
}

static void *gTargetReq = NULL;
static void *gTargetAdd = NULL;

static inline uintptr_t NoDisLIStripPtr(const void *p) {
    return ((uintptr_t)p) & 0x0000FFFFFFFFFFFFULL;
}

static void NoDisLIPatchGOTInImage(const struct mach_header *header, intptr_t slide) {
    if (!header || header->magic != MH_MAGIC_64) return;
    if (!gTargetReq && !gTargetAdd) return;

    uintptr_t reqAddr = gTargetReq ? NoDisLIStripPtr(gTargetReq) : 0;
    uintptr_t addAddr = gTargetAdd ? NoDisLIStripPtr(gTargetAdd) : 0;

    const struct mach_header_64 *hdr = (const struct mach_header_64 *)header;
    uintptr_t cur = (uintptr_t)hdr + sizeof(struct mach_header_64);

    for (uint32_t i = 0; i < hdr->ncmds; i++) {
        const struct load_command *lc = (const struct load_command *)cur;
        if (lc->cmd == LC_SEGMENT_64) {
            const struct segment_command_64 *seg = (const struct segment_command_64 *)cur;
            if (strcmp(seg->segname, "__DATA_CONST") == 0 ||
                strcmp(seg->segname, "__DATA") == 0 ||
                strcmp(seg->segname, "__AUTH_CONST") == 0) {
                const struct section_64 *sects = (const struct section_64 *)(cur + sizeof(struct segment_command_64));
                for (uint32_t j = 0; j < seg->nsects; j++) {
                    const struct section_64 *sect = &sects[j];
                    if (strstr(sect->sectname, "got") != NULL ||
                        strstr(sect->sectname, "symbol_ptr") != NULL) {
                        void **ptrs = (void **)((uintptr_t)slide + sect->addr);
                        size_t count = sect->size / sizeof(void *);
                        bool hasMatch = false;
                        for (size_t k = 0; k < count; k++) {
                            uintptr_t slot = NoDisLIStripPtr(ptrs[k]);
                            if ((reqAddr && slot == reqAddr) || (addAddr && slot == addAddr)) {
                                hasMatch = true;
                                break;
                            }
                        }
                        if (hasMatch) {
                            kern_return_t kr = vm_protect(mach_task_self(),
                                                          (vm_address_t)ptrs,
                                                          (vm_size_t)sect->size,
                                                          FALSE,
                                                          VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
                            if (kr == KERN_SUCCESS) {
                                for (size_t k = 0; k < count; k++) {
                                    uintptr_t slot = NoDisLIStripPtr(ptrs[k]);
                                    if (reqAddr && slot == reqAddr) {
                                        ptrs[k] = (void *)&hooked_SecRequestSharedWebCredential;
                                    } else if (addAddr && slot == addAddr) {
                                        ptrs[k] = (void *)&hooked_SecAddSharedWebCredential;
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        cur += lc->cmdsize;
    }
}

__attribute__((constructor))
static void NoDisLIInstallSecurityFixes(void) {
    gTargetReq = dlsym(RTLD_DEFAULT, "SecRequestSharedWebCredential");
    gTargetAdd = dlsym(RTLD_DEFAULT, "SecAddSharedWebCredential");
    _dyld_register_func_for_add_image(NoDisLIPatchGOTInImage);
}

// 2. App Group fallback for sideloaded LinkedIn
static NSURL *NoDisLILocalGroupURL(NSString *groupIdentifier) {
    NSArray<NSURL *> *docs = [[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory
                                                                    inDomains:NSUserDomainMask];
    NSURL *docDir = docs.firstObject;
    if (!docDir || groupIdentifier.length == 0) return nil;
    NSURL *target = [docDir URLByAppendingPathComponent:groupIdentifier isDirectory:YES];
    if (![[NSFileManager defaultManager] fileExistsAtPath:target.path]) {
        [[NSFileManager defaultManager] createDirectoryAtURL:target
                                 withIntermediateDirectories:YES
                                                  attributes:nil
                                                       error:nil];
    }
    return target;
}

%hook NSFileManager

- (NSURL *)containerURLForSecurityApplicationGroupIdentifier:(NSString *)groupIdentifier {
    NSURL *orig = %orig;
    if (orig) return orig;
    if (groupIdentifier.length > 0) {
        return NoDisLILocalGroupURL(groupIdentifier);
    }
    return nil;
}

%end
