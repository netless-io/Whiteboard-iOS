//
//  WhiteSlideDelegate.h
//  Whiteboard
//
//  Created by xuyunshi on 2023/3/2.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NSString * WhiteSlideErrorType NS_STRING_ENUM;

extern WhiteSlideErrorType const WhiteSlideErrorTypeResourceError;
extern WhiteSlideErrorType const WhiteSlideErrorTypeRuntimeError;
extern WhiteSlideErrorType const WhiteSlideErrorTypeRuntimeWarn;
extern WhiteSlideErrorType const WhiteSlideErrorTypeCanvasCrash;
extern WhiteSlideErrorType const WhiteSlideErrorTypeCanvasUnknown;

typedef void (^SlideUrlInterrupterCallback)(NSString * _Nullable result);

/** 多窗口 Slide 回调。 */
@protocol WhiteSlideDelegate <NSObject>

@optional

/**
 Slide 资源拦截回调。
 
 **Note:**
 
 - 要触发该回调，必须在初始化白板 SDK 时，设置 `WhiteSdkConfiguration.enableSlideInterrupterAPI(YES)` 开启 Slide 拦截替换功能。详见 [WhiteSdkConfiguration](WhiteSdkConfiguration)。
 @param url 资源原地址。
 @param completionHandler 替换后的地址回调，完成 url 替换后请调用该方法。
 */
- (void)slideUrlInterrupter:(NSString * _Nullable)url completionHandler:(SlideUrlInterrupterCallback _Nullable )completionHandler;

/**
 - 当 ppt 点击链接时触发该回调。
 @param url 点击的链接地址。
 */
- (void)slideOpenUrl:(NSString *)url;

/**
 Slide 资源加载失败达到最大重试次数时触发。
 @param url 资源地址。
 @param error 错误信息。`NSLocalizedDescriptionKey` 为错误消息，`NSDebugDescriptionErrorKey` 为 JS 堆栈。
 */
- (void)onSlideResourceMaxRetries:(NSString *)url error:(NSError *)error;

/** 首选资源失败回调。pageIndex 从 1 开始，缺失或不关联页面时为 nil。 */
- (void)onSlideResourceMaxRetries:(NSString *)url
                           error:(NSError *)error
                           appId:(NSString * _Nullable)appId
                         slideId:(NSString * _Nullable)slideId
                       pageIndex:(NSNumber * _Nullable)pageIndex
                       isPreload:(NSNumber * _Nullable)isPreload;

/** 未识别的错误类型映射为 UNKNOWN；slideIndex 保留底层 0，缺失或无效时为 -1。 */
- (void)onSlideError:(WhiteSlideErrorType)slideError errorMessage:(NSString *)errorMessage slideId:(NSString *)slideId slideIndex:(NSInteger)slideIndex;

/** appId 为出错的课件窗口 ID，无法确定窗口时为 nil。实现后优先于原错误回调。 */
- (void)onSlideError:(WhiteSlideErrorType)slideError
       errorMessage:(NSString *)errorMessage
            slideId:(NSString *)slideId
         slideIndex:(NSInteger)slideIndex
              appId:(NSString * _Nullable)appId;

/** 本端开始渲染指定课件页，pageIndex 从 1 开始。 */
- (void)onSlideRenderStart:(NSString *)appId pageIndex:(NSInteger)pageIndex;

/** 本端成功渲染指定课件页，pageIndex 从 1 开始。 */
- (void)onSlideRenderEnd:(NSString *)appId pageIndex:(NSInteger)pageIndex;

/**
 Slide 页面状态变化回调。

 @param appId SlideApp 的窗口 ID。
 @param page 当前页码，从 1 开始。
 @param pageCount 页面总数。
 */
- (void)onSlidePageStateChanged:(NSString *)appId page:(NSInteger)page pageCount:(NSInteger)pageCount;

@end

NS_ASSUME_NONNULL_END
