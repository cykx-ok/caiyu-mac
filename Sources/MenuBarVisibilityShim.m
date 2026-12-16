#import "MenuBarVisibilityShim.h"
#import <dlfcn.h>
#import <objc/message.h>

static NSString *const CaiyuMenuBarVisibilityErrorDomain = @"CaiyuMenuBarVisibility";

static NSError *CaiyuMenuBarError(NSString *reason) {
    return [NSError errorWithDomain:CaiyuMenuBarVisibilityErrorDomain
                               code:1
                           userInfo:@{NSLocalizedDescriptionKey: reason}];
}

// macOS 27 的菜单栏由系统统一绘制，旧的超长 NSStatusItem 推挤法已经失效。
// Hidden Bar 等工具使用系统评估模式背后的 MenuBarClientCore 允许列表：
// 只保留指定的系统项与 bundle id，其余菜单栏图标由系统隐藏。
static NSString *const CaiyuFrameworkPath = @"/System/Library/PrivateFrameworks/MenuBarClientCore.framework/MenuBarClientCore";
static NSString *const CaiyuConfigurationClassName = @"MBAssessmentModeConfiguration";
static NSString *const CaiyuAssertionClassName = @"MBAssessmentModeAssertion";

static SEL CaiyuConfigurationInit(void) { return @selector(initWithAllowedSystemItems:allowedBundleIdentifiers:); }
static SEL CaiyuActivate(void) { return @selector(activateWithConfiguration:completionHandler:); }
static SEL CaiyuInvalidate(void) { return @selector(invalidate); }

BOOL CaiyuMenuBarNativeAvailable(void) {
    if (!dlopen(CaiyuFrameworkPath.fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL)) {
        return NO;
    }
    Class configuration = NSClassFromString(CaiyuConfigurationClassName);
    Class assertion = NSClassFromString(CaiyuAssertionClassName);
    return configuration && assertion
        && [configuration instancesRespondToSelector:CaiyuConfigurationInit()]
        && [assertion instancesRespondToSelector:CaiyuActivate()]
        && [assertion instancesRespondToSelector:CaiyuInvalidate()];
}

void CaiyuMenuBarNativeActivate(NSArray<NSNumber *> *allowedSystemItems,
                                NSArray<NSString *> *allowedBundleIdentifiers,
                                void (^completion)(id _Nullable assertion, NSError * _Nullable error)) {
    void (^finish)(id, NSError *) = ^(id assertion, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(assertion, error);
        });
    };
    if (!CaiyuMenuBarNativeAvailable()) {
        finish(nil, CaiyuMenuBarError(@"当前 macOS 不提供可用的菜单栏可见性接口"));
        return;
    }
    @try {
        // 私有实现按 NSArray 下标取值，不能传 NSSet。
        id configuration = ((id (*)(id, SEL, NSArray *, NSArray *))objc_msgSend)(
            [NSClassFromString(CaiyuConfigurationClassName) alloc],
            CaiyuConfigurationInit(),
            [allowedSystemItems copy],
            [allowedBundleIdentifiers copy]
        );
        id assertion = [[NSClassFromString(CaiyuAssertionClassName) alloc] init];
        if (!configuration || !assertion) {
            finish(nil, CaiyuMenuBarError(@"无法创建菜单栏可见性配置"));
            return;
        }
        ((void (*)(id, SEL, id, void (^)(NSError *)))objc_msgSend)(
            assertion,
            CaiyuActivate(),
            configuration,
            ^(NSError *error) {
                finish(error ? nil : assertion, error);
            }
        );
    } @catch (NSException *exception) {
        finish(nil, CaiyuMenuBarError([NSString stringWithFormat:@"%@: %@", exception.name, exception.reason ?: @"未知错误"]));
    }
}

void CaiyuMenuBarNativeInvalidate(id _Nullable assertion) {
    if (!assertion) { return; }
    @try {
        if ([assertion respondsToSelector:CaiyuInvalidate()]) {
            ((void (*)(id, SEL))objc_msgSend)(assertion, CaiyuInvalidate());
        }
    } @catch (NSException *exception) {
        NSLog(@"CaiyuMenuBar: invalidate raised %@: %@", exception.name, exception.reason);
    }
}