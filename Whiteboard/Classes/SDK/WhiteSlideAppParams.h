//
//  WhiteSlideAppParams.h
//  Whiteboard
//
//  Created by xuyunshi on 2023/3/2.
//

#import "WhiteObject.h"

NS_ASSUME_NONNULL_BEGIN

typedef NSString * PPTInvisibleBehaviorKey NS_STRING_ENUM;

extern PPTInvisibleBehaviorKey const PPTInvisibleBehaviorKeyFrozen;
extern PPTInvisibleBehaviorKey const PPTInvisibleBehaviorKeyPause;

typedef NSString * WhiteSlideSyncEventQueuePolicy NS_STRING_ENUM;

extern WhiteSlideSyncEventQueuePolicy const WhiteSlideSyncEventQueuePolicyFIFO;
extern WhiteSlideSyncEventQueuePolicy const WhiteSlideSyncEventQueuePolicyLatestPendingRender;

typedef NSString * WhiteSlideNavigationButtonMode NS_STRING_ENUM;

extern WhiteSlideNavigationButtonMode const WhiteSlideNavigationButtonModePage;
extern WhiteSlideNavigationButtonMode const WhiteSlideNavigationButtonModeStep;

/** Fixed Slide frame in CSS pixels; unrelated to UIView points. */
@interface WhiteSlideFixedFrameSize : WhiteObject
@property (nonatomic, assign) double width;
@property (nonatomic, assign) double height;
- (instancetype)initWithWidth:(double)width height:(double)height;
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
@end

@interface WhiteSlideAppParams : WhiteObject

/**
 是否显示 Slide 中的错误提示
 
 - `YES`：显示。
 - `NO`：不显示 (默认)。
 */
@property (nonatomic, assign) BOOL showRenderError;

/**
 是否开启 Debug 模式 (默认 NO)。
*/
@property (nonatomic, assign) BOOL debug;

/**
 是否可以通过点击 ppt 画面执行下一步功能 (默认 YES)。
*/
@property (nonatomic, assign) BOOL enableGlobalClick;

/**
 设置最小 fps, 应用会尽量保证实际 fps 高于此值, 此值越小, cpu 开销越小。未设置时由内嵌 Bridge 根据 WebView UA 决定。
 */
@property (nonatomic, strong, nullable) NSNumber *minFPS;

/**
 设置最大 fps, 应用会保证实际 fps 低于此值, 此值越小, cpu 开销越小。未设置时由内嵌 Bridge 根据 WebView UA 决定。
 */
@property (nonatomic, strong, nullable) NSNumber *maxFPS;

/**
 渲染分辨倍率, 原始 ppt 有自己的像素尺寸，当在 2k 或者 4k 屏幕下，如果按原始 ppt 分辨率显示，画面会比较模糊。可以调整此值，使画面更清晰，同时性能开销也变高。
 未设置时由内嵌 Bridge 根据 WebView UA 决定。
 */
@property (nonatomic, strong, nullable) NSNumber *resolution;

/**
 Used to set the maximum display resolution. This value not only affects the canvas rendering resolution, but also affects the texture quality.
 On low-end devices, reducing this value can greatly improve memory usage and image black screen phenomenon.
 
 [0] 640 * 360
 
 [1] 960 * 540;
 
 [2] Normal 1280 * 720; --- default setting for mobile devices.
 
 [3] HD 1920 * 1080;
 
 [4] 3K 3200 × 1800, greater than 4 is calculated as 4; --- default setting for PC devices.
 
 If unset, the embedded Bridge chooses a value based on the WebView user agent.
 */
@property (nonatomic, strong, nullable) NSNumber *maxResolutionLevel;

/**
 Whether to force the use of 2D rendering, forcing the use of 2D rendering will lose some 3D, filters, and effects. (默认 NO)。
 */
@property (nonatomic, assign) BOOL forceCanvas;

/**
 background color for slide animations. ex. "#ff0000" (默认 nil）。
 */
@property (nonatomic, copy, nullable) NSString *bgColor;

/**
 Specify the behavior after hiding the slide; Freeze will destroy the slide and replace it with a snapshot, while Pause simply pauses the slide @default: 'frozen'
 */
@property (nonatomic, copy, nullable) PPTInvisibleBehaviorKey invisibleBehavior;

/**
 设置 Slide 资源加载最大重试次数 (默认 3)。
 */
@property (nonatomic, strong) NSNumber *resourceMaxRetries;

/**
 是否允许缩放 Slide 内容 (默认 NO)。
 */
@property (nonatomic, assign) BOOL enableScale;

/** 是否开启 Slide 课件媒体音量共享，默认 NO。 */
@property (nonatomic, assign) BOOL enableSharedMediaVolume;

/**
 Slide 同步事件队列策略。`fifo` 按顺序处理全部事件；`latest-pending-render` 允许交互模式跳过积压的中间页面渲染。未设置时由 Slide 使用 `fifo`。
 */
@property (nonatomic, copy, nullable) WhiteSlideSyncEventQueuePolicy syncEventQueuePolicy;

/**
 Slide 底部前后导航按钮的行为。未设置时由 Slide 使用按页切换。
 */
@property (nonatomic, copy, nullable) WhiteSlideNavigationButtonMode navigationButtonMode;

/** 缩放时同步调整分辨率，未设置沿用 Slide 默认 false。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *resize;

/** 关闭 300ms 点击防抖，默认 false。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *disableClickDebounce;

/** Slide 内置日志追踪，默认 false；不同于 Native 本地日志。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *enableTracking;

/** 按 PPT 自动换片时间推进，默认 false。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *enableAutoForward;

/** 抗锯齿，默认 true。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *antialias;

/** 自动降低 FPS，默认 true。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *autoFPS;

/** 自动调整分辨率，默认 true。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *autoResolution;

/** 旧版 NVIDIA 兼容选项，默认 false，上游已废弃。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *enableNvidiaDetect;

/** Slide 音频播放选项，默认 true。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *enableWebAudio;

/** WebView IndexedDB 资源缓存，默认 true。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *useLocalCache;

/** 冻结时跳过动作，默认 true。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *skipActionWhenFrozen;

/** 仅 Slide 内容只读，默认 false；保留上游参数拼写。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *justSildeReadonly;

/** 方向键导航，默认 true。 nil 使用上游默认；显式使用 @YES / @NO。 */
@property (nonatomic, strong, nullable) NSNumber *enableHotKey;

/** 切页截图分辨率等级，0~4。 nil 使用上游默认；取值 0…4。 */
@property (nonatomic, strong, nullable) NSNumber *transitionResolutionLevel;

/** 单 GIF 压缩数据大小上限（bytes），默认 64 MiB。 nil 使用上游默认；取值 1…9007199254740991。 */
@property (nonatomic, strong, nullable) NSNumber *localGifMaxCompressedBytes;

/** 单缓存页 GIF 估算工作集（bytes），非桌面默认 192 MiB。 nil 使用上游默认；取值 1…9007199254740991。 */
@property (nonatomic, strong, nullable) NSNumber *localGifMaxWorkingSetBytes;

/** 单次资源加载超时（ms），默认 15000。 nil 使用上游默认；取值 1…2147483647。 */
@property (nonatomic, strong, nullable) NSNumber *resourceTimeout;

/** 首屏等待阈值（ms），默认 5000；0 为立即触发阈值，lazy host 仍等真实就绪。 nil 使用上游默认；取值 0…2147483647。 */
@property (nonatomic, strong, nullable) NSNumber *setupReadyTimeout;

/** 固定渲染尺寸（CSS px）；nil 表示随容器。 */
@property (nonatomic, strong, nullable) WhiteSlideFixedFrameSize *fixedFrameSize;

@end

NS_ASSUME_NONNULL_END
