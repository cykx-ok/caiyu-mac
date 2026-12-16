#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// 运行时探测 macOS 27 的 MenuBarClientCore 私有框架；不可用时返回 NO，
// 不会因为系统升级删改类/选择器而崩溃。
BOOL CaiyuMenuBarNativeAvailable(void);

// 请求系统只显示允许的系统项与 App 菜单栏图标；隐藏持续到 invalidate 或进程退出。
// completion 固定在主队列回调，assertion 为 nil 时 error 说明原因。
void CaiyuMenuBarNativeActivate(NSArray<NSNumber *> *allowedSystemItems,
                                NSArray<NSString *> *allowedBundleIdentifiers,
                                void (^completion)(id _Nullable assertion, NSError * _Nullable error));

void CaiyuMenuBarNativeInvalidate(id _Nullable assertion);

NS_ASSUME_NONNULL_END