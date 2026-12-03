//
//  WhiteSdkConfiguration.h
//  WhiteSDK
//
//  Created by leavesster on 2018/8/15.
//

#import "WhiteObject.h"
#import <UIKit/UIKit.h>
#import "WhiteConsts.h"
#import "WhiteSlideAppParams.h"
#import "WhiteAppliancePluginOptions.h"


typedef NS_ENUM(NSInteger, WhiteDeviceType) {
    WhiteDeviceTypeTouch,
    WhiteDeviceTypeDesktop,
};

NS_ASSUME_NONNULL_BEGIN


typedef NSString * WhiteSdkRenderEngineKey NS_STRING_ENUM;
FOUNDATION_EXPORT WhiteSdkRenderEngineKey const WhiteSdkRenderEngineSvg;
FOUNDATION_EXPORT WhiteSdkRenderEngineKey const WhiteSdkRenderEngineCanvas;

/** 日志类型 */
typedef NSString * WhiteSDKLoggerOptionLevelKey NS_STRING_ENUM;
/** Debug 为最详细的日志，会将 WebView 上所有的 Console 信息都打印到 native 上 */
FOUNDATION_EXPORT WhiteSDKLoggerOptionLevelKey const WhiteSDKLoggerOptionLevelDebug;
/** info 主要为连接日志 */
FOUNDATION_EXPORT WhiteSDKLoggerOptionLevelKey const WhiteSDKLoggerOptionLevelInfo;
/** warn 主要为对开发者传入的部分不符合 sdk 参数时，进行自动调整的警告（API 弃用警告不会在上报） */
FOUNDATION_EXPORT WhiteSDKLoggerOptionLevelKey const WhiteSDKLoggerOptionLevelWarn;
/** error 报错，直接导致 sdk 无法正常运行的信息 */
FOUNDATION_EXPORT WhiteSDKLoggerOptionLevelKey const WhiteSDKLoggerOptionLevelError;

/** 是否上报日志 */
typedef NSString * WhiteSDKLoggerReportModeKey NS_STRING_ENUM;
/** 总是上报日志 */
FOUNDATION_EXPORT WhiteSDKLoggerReportModeKey const WhiteSDKLoggerReportAlways;
/** 不上报日志 */
FOUNDATION_EXPORT WhiteSDKLoggerReportModeKey const WhiteSDKLoggerReportBan;

@interface WhitePresentationViewport : WhiteObject
@property (nonatomic, strong, nullable) NSNumber *x;
@property (nonatomic, strong, nullable) NSNumber *y;
@property (nonatomic, strong, nullable) NSNumber *width;
@property (nonatomic, strong, nullable) NSNumber *height;
@end

@interface WhitePresentationAppOptions : WhiteObject
@property (nonatomic, strong, nullable) NSNumber *disableCameraTransform;
@property (nonatomic, strong, nullable) NSNumber *maxCameraScale;
@property (nonatomic, strong, nullable) WhitePresentationViewport *viewport;
@property (nonatomic, strong, nullable) NSNumber *justDocsViewReadonly;
@property (nonatomic, strong, nullable) NSNumber *useScrollbar;
@property (nonatomic, strong, nullable) NSNumber *debounceSync;
@property (nonatomic, strong, nullable) NSNumber *goToPageByClick;
@property (nonatomic, strong, nullable) NSNumber *useClipView;
@end

/** WebView 内本地日志配置。 */
@interface WhiteLocalLogOptions : WhiteObject

/** 是否开启 WebView 内本地日志。未设置时不启用，需要显式设置为 YES。 */
@property (nonatomic, strong, nullable) NSNumber *enabled;

/** 是否触发本地日志上传。该开关仅在 enabled 为 YES 时生效，不影响本地日志写入。 */
@property (nonatomic, strong, nullable) NSNumber *enabledUpload;

@end

/** 设置动态 PPT 参数。 */
@interface WhitePptParams : WhiteObject

/**
 更改动态 ppt 请求时的请求协议，可以将 https://www.exmaple.com/1.pptx 更改成 scheme://www.example.com/1.pptx

 该属性配合 iOS 11 WebKit 中 `WKWebViewConfiguration` 类的 `setURLSchemeHandler:forURLScheme:` 方法，可以对 PPT 的资源进行拦截，选择使用本地资源。
 */
@property (nonatomic, copy, nullable) NSString *scheme API_AVAILABLE(ios(11.0));

/**
 动态 PPT 服务端排版功能的开启状态。
 
 @since 2.12.25

 - `YES`：开启(默认开启)。
 - `NO`：关闭。

 @note 2021-02-10 之后转换的动态 PPT 支持服务端排版功能，可以确保不同平台排版一致。
 */
@property (nonatomic, assign) BOOL useServerWrap;

@end

@interface WhiteBackgroundImageLoadOptions : WhiteObject
/** 背景图片加载重试次数。`-1` 表示无限重试（内部映射为 Infinity），取值范围为 -1 或 0~10。 */
@property (nonatomic, assign) NSInteger maxRetries;
/** 背景图片加载超时时间，单位为毫秒，取值范围 1000~120000。 */
@property (nonatomic, assign) NSInteger timeoutMs;
/** 背景图片加载失败后的重试间隔，单位为毫秒，取值范围 0~30000。 */
@property (nonatomic, assign) NSInteger retryIntervalMs;
@end

/** 用于配置 `WhiteSdk` 对象。*/
@interface WhiteSdkConfiguration : WhiteObject

//+ (instancetype)defaultConfig;
- (instancetype)init NS_UNAVAILABLE;

/**
 初始化 `WhiteSdkConfiguration` 对象。

 @param appIdentifier 白板项目的唯一标识。详见[获取白板项目的 App Identifier](https://docs.agora.io/cn/whiteboard/enable_whiteboard?platform=iOS#获取-app-identifier)。
 @return 初始化的 `WhiteSdkConfiguration` 对象。
*/
- (instancetype)initWithApp:(NSString *)appIdentifier NS_DESIGNATED_INITIALIZER;

/**
 白板项目的唯一标识。
 
 @since 2.8.0 
 */
@property (nonatomic, copy) NSString *appIdentifier;

/** Region -> this platform's public OSS latest.json URL. No OSS credentials are needed.
 Missing region or unreadable JSON keeps local parameters. Construction prefetch has no deadline;
 joinRoom waits up to 5 seconds for the pending prefetch before its normal fallback.
 Example: @{ @"cn-hz": @"https://example.cn/ios/latest.json", @"sg": @"https://example.com/ios/latest.json" }.
 Supply iOS configuration URLs on iOS.
 */
@property (nonatomic, copy, nullable) NSDictionary<NSString *, NSString *> *dynamicConfig;

/**
 是否提前查询并下载房间模型，默认 NO。
 仅对已完成服务端准备的项目和区域显式开启，必须在构造 WhiteSDK 前设置。
 关闭时不请求模型预加载接口，由正常入房握手加载模型；不影响动态配置、教具或课件资源策略。
 */
@property (nonatomic, assign) BOOL enableModelPreload;

/**
 构造 WhiteSDK 时后台预加载的 App 类。nil 或 @[] 关闭；只有显式非空列表才开启。
 可选值（大小写固定）包括 @"Slide"、@"Presentation"、@"Plyr"、@"Quill" 和 @"LittleBoard"。
 旧值 @"MediaPlayer" 映射为 @"Plyr"，@"DocsViewer" 映射为 @"Presentation"。
 仅准备 App 类，不创建实例或加载课件内容；独立于 enableModelPreload。
 */
@property (nonatomic, copy, nullable) NSArray<NSString *> *preloadBuiltinApps;

/**
 是否监听图片加载失败事件。

  - `YES`：开启监听。
  - `NO`：（默认）关闭。

 @since 2.12.0
 */
@property (nonatomic, assign) BOOL enableImgErrorCallback;
/** 可见背景图片的超时与重试策略。 */
@property (nonatomic, strong, nullable) WhiteBackgroundImageLoadOptions *backgroundImageLoadOptions;
/**
 是否启用 iframe 插件。

 - `YES`：开启。
 - `NO`：未启用。

 2.10.0 默认打开，后续版本默认关闭。
 */
@property (nonatomic, assign) BOOL enableIFramePlugin;


@property (nonatomic, assign) WhiteDeviceType deviceType;

/** 
 待回放的互动白板房间所在的数据中心。
 */
@property (nonatomic, strong, nullable) WhiteRegionKey region;
/**
 画笔教具的渲染引擎模式。详见 [WhiteSdkRenderEngineKey](WhiteSdkRenderEngineKey)。

 @since 2.8.0
 
 2.8.0 版本新增 `canvas` 渲染引擎。从 2.9.0 版本开始，默认值为 `WhiteSdkRenderEngineCanvas`。
 */
@property (nonatomic, copy) WhiteSdkRenderEngineKey renderEngine;

/** 
 是否显示用户头像。

 - `YES`：显示。
 - `NO`：（默认）不显示。
 */
@property (nonatomic, assign) BOOL userCursor;
/** 自定义字体名称和地址。 */
@property (nonatomic, copy, nullable) NSDictionary *fonts;

/** 
 一次性加载动态 PPT 中的所有图片资源开启状态。
 2.12.20 以后，预加载功能通过重构，不在有性能和兼容问题，每次只预加载后一页内容。
 
 - `YES`：开启。
 - `NO`: （默认）未开启。
 */
@property (nonatomic, assign) BOOL preloadDynamicPPT;
/**
 是否开启图片拦截和替换功能。

 - `YES`：开启。
 - `NO`：关闭。
 */
@property (nonatomic, assign) BOOL enableInterrupterAPI;

/** 是否开启调试日志回调。

 - `YES`：开启。
 - `NO`：（默认）关闭。 
 */
@property (nonatomic, assign) BOOL log;

/**
 日志等级。

 日志级别顺序依次为 `error`、`warn`、`info`、和 `debug`。
 
 例如，选择 `info` 级别，就可以看到在 `error`、`warn`、`info` 级别上的所有日志信息。
 
 字段：值
 
 上报 debug 日志的模式，默认为`上报`。
 @"reportDebugLogMode": WhiteSDKLoggerReportModeKey
 上报质量数据的模式，默认为`上报`。
 @"reportQualityMode": WhiteSDKLoggerReportModeKey
 上报 debug 日志的等级过滤，默认为 `info`。
 @"reportLevelMask": WhiteSDKLoggerOptionLevelKey;
 在 webView console 打印 debug 日志的等级过滤，默认为 `info`。
 @"printLevelMask": WhiteSDKLoggerOptionLevelKey;
 */
@property (nonatomic, copy) NSDictionary *loggerOptions;

@property (nonatomic, assign) BOOL routeBackup DEPRECATED_MSG_ATTRIBUTE("this api has no effect");

/** @deprecated 该属性已废弃。请使用 WhiteSlideAppParams */
@property (nonatomic, strong) WhitePptParams *pptParams DEPRECATED_MSG_ATTRIBUTE("use WhiteSlideAppParams instead");

/** SlideApp 参数。详见 [WhiteSlideAppParams](WhiteSlideAppParams)  */
@property (nonatomic, strong) WhiteSlideAppParams *whiteSlideAppParams;

/** Window Manager 内置 Presentation 的本地配置。 */
@property (nonatomic, strong, nullable) WhitePresentationAppOptions *presentationAppOptions;

/**
 WebView 内本地日志配置。内部会序列化到 loggerOptions.localLog。

 iOS 12 及以下会强制关闭 enabled 与 enabledUpload，以规避低版本 WKWebView Worker IndexedDB 不可用问题。
 */
@property (nonatomic, strong, nullable) WhiteLocalLogOptions *localLogOptions;

/**
 是否开启 Slide 资源 url 拦截替换功能。
 开启之后，需要同时设置 `WhiteSDK.setSlideDelegate` 在 `slideUrlInterrupter` 回调中对 url 进行处理。
 
 - `YES`：开启。
 - `NO`：（默认）关闭。
 */
@property (nonatomic, assign) BOOL enableSlideInterrupterAPI;

@property (nonatomic, assign) BOOL disableDeviceInputs;

/**
 * 是否禁止新铅笔工具展示笔锋，默认是 `NO`。
 */
@property (nonatomic, assign) BOOL disableNewPencilStroke;

/** 独立的 SyncedStore 状态，与 globalState 类似，但是没有任何 SDK 内部的状态 */
@property (nonatomic, assign) BOOL enableSyncedStore;

/** 是否开启多窗口，默认为 NO，开启后，各种 API 会进行更改。*/
@property (nonatomic, assign) BOOL useMultiViews;
/**
 启用 Appliance插件。
 启用后，原基础教具将被替换。请确保同一房间的所有终端使用相同配置。
 默认为 NO。
 仅启用教具功能；默认在入房后初始化，不触发预加载。
 */
@property (nonatomic, assign) BOOL enableAppliancePlugin;
/** Enable Markmap and Mermaid rendering for this Appliance room. */
@property (nonatomic, assign) BOOL enableApplianceDiagrams;
/** 显式提前准备教具探针及所需 Worker，默认 NO。仅 enableAppliancePlugin 同时为 YES 生效。
 mainThread 不准备 Worker；useSimple 省略或 YES 仅准备 Full Worker。 */
@property (nonatomic, assign) BOOL enablePreLoadAppliancePlugin;
/** Optional SDK defaults prepared before join; WhiteRoomConfig keeps its per-room override.
 Omit to use plugin defaults, including useWorker: "auto", unless overridden by dynamic configuration. */
@property (nonatomic, strong, nullable) WhiteAppliancePluginOptions *appliancePluginOptions;

/**
 * 配置白板的 API 服务器域名列表，可以用于服务器代理。配置后，白板不再使用 sdk 自带配置。
 * @example
 * [api.example.com]
 */
@property (nonatomic, copy, nullable) NSArray<NSString*> *apiHosts;


/**
 * 用于配置是否允许通过程序聚焦到 WKWebview 上，这个开关可能会影响应用中其他 WKWebView 实例上，如果不需要自动聚焦功能可以选择关闭。
 * 默认为 YES。
 */
@property (nonatomic, assign) BOOL useWebKeyboardInjection;

@end

@implementation WhiteSdkConfiguration (Deleted)

/**
 在加入实时房间/回放房间时，将构造的 cameraBound 参数传入初始化方法中。
 具体见 WhiteDisplayer.h 中 setCameraBound API。
 */

//@property (nonatomic, assign) CGFloat zoomMinScale;
//@property (nonatomic, assign) CGFloat zoomMaxScale;

/**
 服务端连接情况配置项，可以提前使用 WhiteOriginPrefetcher 进行检测服务器连接情况，在初始化 SDK 时，直接传入。
 2.8.0 开始，sdk 算法优化，自动在请求时，选择最佳链路。该配置不再起作用。
 */
//@property (nonatomic, nullable, copy) NSDictionary *sdkStrategyConfig;

@end
NS_ASSUME_NONNULL_END
