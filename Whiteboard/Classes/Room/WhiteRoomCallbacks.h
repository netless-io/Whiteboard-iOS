//
//  WhiteNativeApi.h
//  Pods
//
//  Created by leavesster on 2018/8/12.
//

#import <Foundation/Foundation.h>

/** Room-local upload queue events. Identifiers and counts preserve zero. */
@interface WhiteIllusionQueuePressureEvent : NSObject
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
@property (nonatomic, copy, readonly, nonnull) NSString *status;
@property (nonatomic, copy, readonly, nonnull) NSNumber *generation;
@property (nonatomic, copy, readonly, nonnull) NSNumber *length;
@end

@interface WhiteActionQueueErrorEvent : NSObject
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
@property (nonatomic, copy, readonly, nonnull) NSNumber *generation;
@property (nonatomic, copy, readonly, nonnull) NSString *reason;
@property (nonatomic, copy, readonly, nonnull) NSString *message;
@property (nonatomic, copy, readonly, nullable) NSNumber *frameId;
@property (nonatomic, copy, readonly, nullable) NSNumber *requiredScopeCount;
@property (nonatomic, copy, readonly, nullable) NSNumber *availableScopeCount;
@property (nonatomic, copy, readonly, nullable) NSString *networkState;
@end

@interface WhiteActionFrameResultEvent : NSObject
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
@property (nonatomic, copy, readonly, nonnull) NSNumber *generation;
@property (nonatomic, copy, readonly, nonnull) NSString *status;
@property (nonatomic, copy, readonly, nonnull) NSString *delivery;
@property (nonatomic, copy, readonly, nonnull) NSNumber *timestamp;
@property (nonatomic, copy, readonly, nullable) NSNumber *taskId;
@property (nonatomic, copy, readonly, nullable) NSNumber *frameId;
@property (nonatomic, copy, readonly, nullable) NSString *reason;
@property (nonatomic, copy, readonly, nullable) NSString *networkState;
/** Boolean NSNumber. A nil value means the Bridge did not supply a restoration result. */
@property (nonatomic, copy, readonly, nullable) NSNumber *restored;
@end

#pragma mark - ENUM
/**
 房间连接状态。
 */
typedef NS_ENUM(NSInteger, WhiteRoomPhase) {
    /**
     连接中。
     */
    WhiteRoomPhaseConnecting,          
    /**
     已连接。
     */
    WhiteRoomPhaseConnected,      
    /**
     正在重连。
     */
    WhiteRoomPhaseReconnecting, 
    /**
     正在断开连接。
     */                             
    WhiteRoomPhaseDisconnecting,       
    /**
     已经断开连接。
     */
    WhiteRoomPhaseDisconnected,        
};

@class WhiteRoomState, WhiteEvent, WhiteUnifiedPageStateChange;

@interface WhiteNoteDrainErrorEvent : NSObject
@property(nonatomic, copy, readonly, nonnull) NSString *reason;
@property(nonatomic, copy, readonly, nonnull) NSString *kind;
@property(nonatomic, copy, readonly, nonnull) NSString *stage;
@property(nonatomic, copy, readonly, nonnull) NSArray<NSString *> *failureReasons;
@end

@interface WhiteViewStorageDeleteErrorEvent : NSObject
@property(nonatomic, copy, readonly, nonnull) NSString *viewId;
@property(nonatomic, copy, readonly, nonnull) NSString *stage;
@property(nonatomic, copy, readonly, nonnull) NSString *reason;
@property(nonatomic, copy, readonly, nullable) NSString *delivery;
@end

/** 房间事件回调。*/
@protocol WhiteRoomCallbackDelegate <NSObject>

@optional

- (void)onIllusionQueuePressure:(WhiteIllusionQueuePressureEvent * _Nonnull)event;
- (void)onActionQueueError:(WhiteActionQueueErrorEvent * _Nonnull)event;
- (void)onActionFrameResult:(WhiteActionFrameResultEvent * _Nonnull)event;
- (void)onNoteDrainError:(WhiteNoteDrainErrorEvent * _Nonnull)event;
- (void)onViewStorageDeleteError:(WhiteViewStorageDeleteErrorEvent * _Nonnull)event;

/** 房间连接状态发生变化回调。
 @param phase 房间的连接状态，详见 [WhiteRoomPhase](WhiteRoomPhase)。
 */
- (void)firePhaseChanged:(WhiteRoomPhase)phase;

/**
 房间状态属性发生变化回调。

 该回调仅返回发生变化的房间状态属性，未发生变化的房间状态字段，均为空。

 @param modifyState 发生变化的房间状态属性，详见 [WhiteRoomState](WhiteRoomState)。
 */
- (void)fireRoomStateChanged:(WhiteRoomState *)modifyState;

/**
 白板 SDK 与白板服务器连接中断回调。

 WebContent 进程退出时也会触发，错误为 `Renderer exited; local host has been destroyed`。
 此时旧 WhiteBoardView 已失效，需创建新的 WhiteBoardView 和 WhiteSDK 后重新加入房间。

 @param error 错误信息。
 */
- (void)fireDisconnectWithError:(NSString *)error;

/**
 用户被服务器移出房间回调。

 @param reason 用户被移除房间的原因。
 */
- (void)fireKickedWithReason:(NSString *)reason;

/**
 同步用户行为发生错误回调。

 **Note:** 该回调通常是可以忽略的，你可以根据业务情况自行决定是否监听。
 
 @param userId 用户 ID。
 @param error 错误原因。
 */
- (void)fireCatchErrorWhenAppendFrame:(NSUInteger)userId error:(NSString *)error;

/**
 可撤销次数发生变化回调。

 当本地用户调用 [undo](undo) 撤销上一步操作时，会触发该回调，报告剩余的可撤销次数。
 
 @param canUndoSteps 剩余的可撤销次数。
 */
- (void)fireCanUndoStepsUpdate:(NSInteger)canUndoSteps;

 /**
 可重做次数发生变化回调。

 当本地用户调用 [redo](redo) 重做上一步操作时，会触发该回调，报告剩余的可重做次数。
 
 @param canRedoSteps 剩余的可重做次数。
 */
- (void)fireCanRedoStepsUpdate:(NSInteger)canRedoSteps;

/**
 白板自定义事件回调。
 
 @param event 自定义事件。详见 [WhiteEvent](WhiteEvent)。
 */
- (void)fireMagixEvent:(WhiteEvent *)event;

/**
 高频自定义事件一次性回调。

 @param events 高频自定义事件。详见 [WhiteEvent](WhiteEvent)。
 */
- (void)fireHighFrequencyEvent:(NSArray<WhiteEvent *>*)events;

/** MainView、DocsViewer、Slide 或 Presentation 的统一页面/缩放状态变化。 */
- (void)onUnifiedPageStateChange:(WhiteUnifiedPageStateChange *)state;

@end

#pragma mark - WhiteRoomCallbacks

/** 房间事件回调。 */
@interface WhiteRoomCallbacks : NSObject

/** 房间事件回调。详见 [WhiteRoomCallbackDelegate](WhiteRoomCallbackDelegate)。 */
@property (nonatomic, weak) id<WhiteRoomCallbackDelegate> delegate;


@end
