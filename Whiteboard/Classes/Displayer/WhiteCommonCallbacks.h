//
//  WhiteBaseCallbacks.h
//  WhiteSDK
//
//  Created by yleaf on 2019/3/1.
//

#import <Foundation/Foundation.h>
#import "WhiteSlideDelegate.h"
@protocol WhiteRoomCallbackDelegate;

NS_ASSUME_NONNULL_BEGIN

/** Source-timed initialization state, T1-T5. */
@interface WhiteInitializationStateChangeEvent : NSObject
@property (nonatomic, assign, readonly) NSInteger schemaVersion;
@property (nonatomic, copy, readonly, nullable) NSString *attemptId;
@property (nonatomic, copy, readonly, nullable) NSString *eventId;
@property (nonatomic, copy, readonly, nullable) NSString *stage;
@property (nonatomic, copy, readonly, nullable) NSString *status;
@property (nonatomic, copy, readonly, nullable) NSString *source;
@property (nonatomic, copy, readonly, nullable) NSString *clockDomain;
@property (nonatomic, copy, readonly, nullable) NSString *roomUUID;
@property (nonatomic, copy, readonly, nullable) NSString *sdkVersion;
@property (nonatomic, copy, readonly, nullable) NSString *appId;
@property (nonatomic, copy, readonly, nullable) NSString *setupCause;
@property (nonatomic, copy, readonly, nullable) NSString *initialSnapshotId;
@property (nonatomic, copy, readonly, nullable) NSString *reasonCode;
@property (nonatomic, assign, readonly) double sourceEpochMs;
@property (nonatomic, assign, readonly) double sourceMonoMs;
@property (nonatomic, assign, readonly) double nativeReceivedMonoMs;
@property (nonatomic, strong, readonly, nullable) NSNumber *appGeneration;
@property (nonatomic, strong, readonly, nullable) NSNumber *page;
- (nullable instancetype)initWithDictionary:(NSDictionary *)dictionary;
@end

/** Optional constructor preparation only; does not indicate room readiness. */
@interface WhitePreloadResult : NSObject
@property (nonatomic, copy, readonly) NSString *state;
@property (nonatomic, copy, readonly) NSString *message;
- (nullable instancetype)initWithDictionary:(NSDictionary *)dictionary;
@end

@interface WhiteBackgroundImageLoadEvent : NSObject
@property (nonatomic, copy, readonly) NSString *name;
@property (nonatomic, copy, readonly) NSString *state;
@property (nonatomic, copy, readonly) NSString *source;
@property (nonatomic, copy, readonly) NSString *resourceId;
@property (nonatomic, copy, readonly) NSString *resourceUrl;
@property (nonatomic, copy, readonly) NSString *viewId;
@property (nonatomic, copy, readonly) NSString *scenePath;
- (instancetype)initWithDictionary:(NSDictionary *)dictionary;
@end

/** Appliance 插件初始化进度事件。 */
@interface WhiteApplianceInitLoadingChangeEvent : NSObject
@property (nonatomic, copy, readonly) NSString *name;
@property (nonatomic, assign, readonly) BOOL loading;
@property (nonatomic, copy, readonly) NSString *phase;
@property (nonatomic, copy, readonly) NSString *status;
- (instancetype)initWithDictionary:(NSDictionary *)dictionary;
@end

/** 白板通用回调。 */
@protocol WhiteCommonCallbackDelegate <NSObject>

@optional

/** Register before join; source events are independent of logger levels. */
- (void)onInitializationStateChange:(WhiteInitializationStateChangeEvent *)event;

/** Called once: success, or warn with a nonempty message. Does not gate joinRoom. */
- (void)onPreloadStateChange:(WhitePreloadResult *)result;

/** SDK 出现未捕获的全局错误回调。
 
 @param error 错误信息。
 */
- (void)throwError:(NSError *)error;


/**
 图片拦截回调。
 
 **Note:** 
 
 - 要触发该回调，必须在初始化白板 SDK 时，设置 `enableInterrupterAPI(YES)` 开启图片拦截替换功能。详见 [WhiteSdkConfiguration](WhiteSdkConfiguration)。
 - 开启图片拦截替换功能后，在白板中插入图片或场景时，会触发该回调。
 @param url 图片原地址。
 @return 替换后的图片地址。
 */
- (NSString *)urlInterrupter:(NSString *)url;

/**
 播放动态 PPT 中的音视频回调。
 */
- (void)pptMediaPlay;

/**
 暂停播放动态 PPT 中的音视频回调。
 */
- (void)pptMediaPause;

/**
  SDK 初始化失败回调。

  @since 2.9.13

  如果 SDK 初始化失败，调用加入实时房间或回放房间时会处于一直无响应状态，需要重新初始化 SDK。
  
  SDK 初始化失败可能由以下原因导致：
  
  - 初始化 SDK 时候，网络异常，导致获取配置信息失败。
  - 传入了不合法的 App Identifier。

  @param error 错误信息。

 */
- (void)sdkSetupFail:(NSError *)error;

/**
 接收到网页发送的消息回调。
 
 消息回调包括：

 - 字典格式的 iframe 数据
 - 图片加载失败信息
 - ppt 播放/暂停回调信息

 当本地用户收到了网页（如 iframe 插件、动态 PPT）发送的消息时会触发该回调。

 @param dict 字典格式的消息。只有当消息为字典格式时，本地用户才能收到。
 */
- (void)customMessage:(NSDictionary *)dict;

/** 可见背景图片加载状态回调。 */
- (void)onBackgroundImageLoad:(WhiteBackgroundImageLoadEvent *)event;

/** Appliance 插件初始化进度回调。 */
- (void)onApplianceInitLoadingChange:(WhiteApplianceInitLoadingChangeEvent *)event;

/**
 * @param dict 
 * 目前有两种日志:
 * 1. SDK 的调用日志，{funName: string, params: id} funName 为对应 API 的名称
 * 2. WebView 的 Console 日志， {[WhiteWKConsole]: string}，该日志只有在设置 `loggerOptions.printLevelMask` 为 `WhiteSDKLoggerOptionLevelDebug` 时才会打印
 */
- (void)logger:(NSDictionary *)dict;

/**
 WebView 内本地日志状态变化回调。

 @param state 本地日志运行状态。
 */
- (void)localLogStateChange:(NSDictionary *)state;

/**
 发生了内存不足问题，SDK 即将开始恢复白板
 目前只有实时房间有可能触发该回调
 该回调最多会触发三次
 
 超过三次
 */
- (void)startRecoveringFromMemoryIssues;

/**
 发生了内存不足问题，SDK 结束了一次恢复白板。
 如果恢复失败，sdk 不会主动继续重连。
 
 @param success 本次恢复是否成功
 */
-(void)endRecoveringFromMemoryIssues:(BOOL)success;

@end


/**
 通用回调。
 */
@interface WhiteCommonCallbacks : NSObject

/**
 通用回调。详见 [WhiteCommonCallbackDelegate](WhiteCommonCallbackDelegate)。
 */
@property (nonatomic, weak) id<WhiteCommonCallbackDelegate> delegate;
@property (nonatomic, weak) id<WhiteSlideDelegate> slideDelegate;
@property (nonatomic, weak) id<WhiteRoomCallbackDelegate> roomDelegate;

- (NSString *)initializationStateChange:(NSDictionary *)info;
- (NSString *)logger:(NSDictionary *)log;
- (NSString *)unifiedPageStateChange:(NSDictionary *)info;

@end

NS_ASSUME_NONNULL_END
