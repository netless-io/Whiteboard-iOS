//
//  WhiteRoom.m
//  dsBridge
//
//  Created by leavesster on 2018/8/11.
//

#import <math.h>
#import "WhiteRoom.h"
#import "WhiteRoom+Private.h"
#import "WhiteBoardView.h"
#import "WhiteConsts.h"
#import "WhiteDisplayer+Private.h"
#import "WhiteObject.h"
#import "WhiteDisplayerState+Private.h"
#import "WhiteBoardView+Private.h"
#import "WhiteCommonCallbacks.h"

@interface WhiteRoom()<WKNavigationDelegate>
@property (nonatomic, assign, readwrite) NSTimeInterval delay;
@property (nonatomic, assign, readwrite) WhiteRoomPhase phase;
@property (nonatomic, strong, readwrite) WhiteRoomState *state;
@property (nonatomic, assign, readwrite) BOOL disconnectedBySelf;
@property (nonatomic, assign) NSUInteger disconnectAttempt;
@property (nonatomic, assign) BOOL rendererTerminated;

@end

#import "WhiteRoomCallbacks+Private.h"

NSString * const WhiteSlideSyncRecoveryErrorCodeKey = @"code";

@implementation WhiteRoom

- (instancetype)initWithUuid:(NSString *)uuid bridge:(WhiteBoardView *)bridge;
{
    self = [super initWithUuid:uuid bridge:bridge];
    _state = [[WhiteRoomState alloc] init];
    _uuid = uuid;
    _isUpdatingWritable = NO;
    _unsentNativeLogs = [NSMutableArray array];
    bridge.navigationDelegate = self;
    return self;
}

#pragma mark - Property

- (WhiteGlobalState *)globalState {
    return self.bridge.room.state.globalState;
}

- (void)setGlobalState:(WhiteGlobalState *)modifyState
{
    [self.bridge callHandler:@"room.setGlobalState" arguments:@[modifyState]];
}

- (void)setMemberState:(WhiteMemberState *)modifyState
{
    [self.bridge callHandler:@"room.setMemberState" arguments:@[modifyState]];
    if (modifyState.currentApplianceName) {
        [self.applePencilDrawHandler roomApplianceDidManualUpdate];
    }
}

- (WhiteReadonlyMemberState *)memberState {
    return self.state.memberState;
}

- (NSArray<WhiteRoomMember *>*)roomMembers
{
    return self.state.roomMembers;
}

- (WhiteBroadcastState *)broadcastState
{
    return self.state.broadcastState;
}

- (CGFloat)scale
{
    return [self.state.zoomScale floatValue];
}

- (WhiteSceneState *)sceneState
{
    return self.state.sceneState;
}

#pragma mark - Private
- (void)updatePhase:(WhiteRoomPhase)phase
{
    _phase = phase;
    if (phase == WhiteRoomPhaseDisconnected) {
        [self.applePencilDrawHandler invalidate];
        self.applePencilDrawHandler = nil;
    }
    
    // 连接成功后，把本地记录的一些断连期间无法上报的日志上报。
    if (phase == WhiteRoomPhaseConnected) {
        if (self.unsentNativeLogs.count > 0) {
            __weak typeof(self) weakSelf = self;
            [self.bridge callHandler:@"sdk.nativeLog" arguments:@[self.unsentNativeLogs] completionHandler:^(id  _Nullable value) {
                [weakSelf.unsentNativeLogs removeAllObjects];
            }];
        }
    }
}

- (void)updateRoomState:(WhiteRoomState *)state {
    [_state _white_yy_modelSetWithJSON:[state _white_yy_modelToJSONObject]];
}

#pragma mark - Apple Pencil
- (void)setDrawOnlyApplePencil:(BOOL)drawOnlyPencil
{
    if (self.applePencilDrawHandler) {
        self.applePencilDrawHandler.drawOnlyApplePencil = drawOnlyPencil;
    } else if (drawOnlyPencil && UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad) {
        [self prepareForApplePencilDrawOnly:drawOnlyPencil];
    }
}

- (void)prepareForApplePencilDrawOnly:(BOOL)drawOnly
{
    [self.applePencilDrawHandler invalidate];
    self.applePencilDrawHandler = [[ApplePencilDrawHandler alloc] initWithRoom:self drawOnlyPencil:drawOnly];
}

- (void)dealloc
{
    [self.applePencilDrawHandler invalidate];
}

#pragma mark - Set Action
- (void)setViewMode:(WhiteViewMode)viewMode;
{
    NSString *viewModeString;
    switch (viewMode) {
        case WhiteViewModeFreedom:
            viewModeString = @"Freedom";
            break;
        case WhiteViewModeFollower:
            viewModeString = @"Follower";
            break;
        case WhiteViewModeBroadcaster:
            viewModeString = @"Broadcaster";
            break;
        default:
            viewModeString = @"Freedom";
            break;
    }
    [self.bridge callHandler:@"room.setViewMode" arguments:@[viewModeString]];
}

#pragma mark - action API

- (void)disconnect:(void (^ _Nullable) (void))completeHandler
{
    NSUInteger attempt = ++self.disconnectAttempt;
    self.disconnectedBySelf = YES;
    [self.applePencilDrawHandler recoverApplianceFromTempRemove];
    __weak typeof(self) weakSelf = self;
    [self.bridge callHandler:@"room.disconnect" completionHandler:^(id  _Nullable value) {
        __strong typeof(weakSelf) self = weakSelf;
        if (self && attempt == self.disconnectAttempt) {
            NSData *data = [value isKindOfClass:NSString.class] ? [value dataUsingEncoding:NSUTF8StringEncoding] : nil;
            NSDictionary *result = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            NSString *code = result[@"__error"][@"code"];
            if ([code isEqual:@"LeaveRetryable"]) {
                self.disconnectedBySelf = NO;
            } else if (![code isEqual:@"LeavePending"]) {
                // The room may outlive the WebView binding after disconnect.
                [self.applePencilDrawHandler invalidate];
                self.applePencilDrawHandler = nil;
            }
        }
        // Legacy completion means this call ended. The owner retains a failed close;
        // leaveRoomWithCompletionHandler provides its error when the caller needs it.
        if (completeHandler) completeHandler();
    }];
}

- (void)disableCameraTransform:(BOOL)disableCameraTransform
{
    [self.bridge callHandler:@"room.disableCameraTransform" arguments:@[@(disableCameraTransform)]];
}

- (void)disableDeviceInputs:(BOOL)disable
{
    [self.bridge callHandler:@"room.disableDeviceInputs" arguments:@[@(disable)]];
}

- (void)debugInfo:(void (^ _Nullable)(NSDictionary * _Nullable dict))completionHandler
{
    [self.bridge callHandler:@"room.state.debugInfo" completionHandler:^(id  _Nullable value) {
        if (completionHandler) {
            if ([value isKindOfClass:[NSDictionary class]]) {
                completionHandler(value);
            }
        }
    }];
}

#pragma mark - PPT
- (void)pptNextStep
{
    [self.bridge callHandler:@"ppt.nextStep" arguments:nil];
}
- (void)pptPreviousStep
{
    [self.bridge callHandler:@"ppt.previousStep" arguments:nil];
}

#pragma mark - Scene API

- (void)setPrefersColorScheme:(WhitePrefersColorScheme)colorScheme
{
    [self.bridge callHandler:@"room.setPrefersColorScheme" arguments:@[colorScheme]];
}

- (void)setContainerSizeRatio:(NSNumber *)ratio
{
    [self.bridge callHandler:@"room.setContainerSizeRatio" arguments:@[ratio]];
}

- (void)setWindowManagerWithAttributes:(NSDictionary *)attributes
{
    [self.bridge callHandler:@"room.setWindowManagerAttributes" arguments:@[attributes]];
}

- (void)setWindowBoxState:(WhiteWindowBoxState)state
{
    if (![state isEqualToString:WhiteWindowBoxStateNormal] &&
        ![state isEqualToString:WhiteWindowBoxStateMini] &&
        ![state isEqualToString:WhiteWindowBoxStateMax]) {
        return;
    }
    [self.bridge callHandler:@"room.setWindowBoxState" arguments:@[state]];
}

- (void)putScenes:(NSString *)dir scenes:(NSArray<WhiteScene *> *)scenes index:(NSUInteger)index
{
    [self.bridge callHandler:@"room.putScenes" arguments:@[dir, scenes, @(index)]];
}

- (void)cleanScene:(BOOL)retainPPT
{
    [self.bridge callHandler:@"room.cleanScene" arguments:@[@(retainPPT)]];
}

- (void)setScenePath:(NSString *)path
{
    [self.bridge callHandler:@"room.setScenePath" arguments:@[path]];
}

- (void)setScenePath:(NSString *)dirOrPath completionHandler:(void (^ _Nullable)(BOOL success, NSError * _Nullable error))completionHandler
{
    [self.bridge callHandler:@"room.setScenePath" arguments:@[dirOrPath] completionHandler:^(id  _Nullable value) {
        if (completionHandler) {
            NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
            NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSDictionary *error = dict[@"__error"];
            if (error) {
                NSString *desc = error[@"message"] ? : @"";
                NSString *description = error[@"jsStack"] ? : @"";
                NSDictionary *userInfo = @{NSLocalizedDescriptionKey: desc, NSDebugDescriptionErrorKey: description};
                completionHandler(NO, [NSError errorWithDomain:WhiteConstErrorDomain code:-1000 userInfo:userInfo]);
            } else {
                completionHandler(YES, nil);
            }
        }
    }];
}

- (void)setSceneIndex:(NSUInteger)index completionHandler:(void (^ _Nullable)(BOOL success, NSError * _Nullable error))completionHandler;
{
    [self.bridge callHandler:@"room.setSceneIndex" arguments:@[@(index)] completionHandler:^(id  _Nullable value) {
        if (completionHandler) {
            NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
            NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSDictionary *error = dict[@"__error"];
            if (error) {
                NSString *desc = error[@"message"] ? : @"";
                NSString *description = error[@"jsStack"] ? : @"";
                NSDictionary *userInfo = @{NSLocalizedDescriptionKey: desc, NSDebugDescriptionErrorKey: description};
                completionHandler(NO, [NSError errorWithDomain:WhiteConstErrorDomain code:-1000 userInfo:userInfo]);
            } else {
                completionHandler(YES, nil);
            }
        }
    }];
}

- (void)setWritable:(BOOL)writable completionHandler:(void (^ _Nullable)(BOOL isWritable, NSError * _Nullable error))completionHandler;
{
    NSAssert(!self.isUpdatingWritable, @"Do not set writable when you are setting writable");
    self.isUpdatingWritable = YES;
    [self.bridge callHandler:@"room.setWritable" arguments:@[@(writable)] completionHandler:^(id  _Nullable value) {
        self.isUpdatingWritable = NO;
        if (completionHandler) {
            NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
            NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSDictionary *error = dict[@"__error"];
            if (error) {
                NSString *desc = error[@"message"] ? : @"";
                NSString *description = error[@"jsStack"] ? : @"";
                NSDictionary *userInfo = @{NSLocalizedDescriptionKey: desc, NSDebugDescriptionErrorKey: description};
                completionHandler(NO, [NSError errorWithDomain:WhiteConstErrorDomain code:-1000 userInfo:userInfo]);
            } else {
                BOOL isWritable = [dict[@"isWritable"] boolValue];
                self.writable = isWritable;
                self.observerId = @([dict[@"observerId"] longLongValue]);
                completionHandler(isWritable, nil);
            }
        }
    }];
}


- (void)removeScenes:(NSString *)dirOrPath
{
    [self.bridge callHandler:@"room.removeScenes" arguments:@[dirOrPath]];
}

- (void)moveScene:(NSString *)source target:(NSString *)target
{
    [self.bridge callHandler:@"room.moveScene" arguments:@[source, target]];
}

- (void)addPage
{
    [self addPage:nil];
}

- (void)addPage:(void (^)(BOOL))completionHandler
{
    [self addPageWithScene:nil afterCurrentScene:YES completionHandler:completionHandler];
}

- (void)removePage:(void (^)(BOOL))completionHandler
{
    [self removePage:-1 completionHandler:completionHandler];
}

- (void)removePage:(NSUInteger)index completionHandler:(void (^ _Nullable)(BOOL))completionHandler
{
    NSDictionary *params = (index == -1) ? @{} : @{@"index": @(index)};
    [self.bridge callHandler:@"room.removePage" arguments:@[params] completionHandler:^(id  _Nullable value) {
        if (completionHandler) {
            if ([value isKindOfClass:[NSNumber class]]) {
                return completionHandler([(NSNumber *)value boolValue]);
            }
            if (value) {
                NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
                NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                NSDictionary *error = dict[@"__error"];
                if (error) {
                    completionHandler(NO);
                    return;
                }
            }
            completionHandler(YES);
        }
    }];
}

- (void)addPageWithScene:(WhiteScene *)scene afterCurrentScene:(BOOL)afterCurrentScene
{
    [self addPageWithScene:scene afterCurrentScene:afterCurrentScene completionHandler:nil];
}

- (void)addPageWithScene:(WhiteScene *)scene afterCurrentScene:(BOOL)afterCurrentScene completionHandler:(void (^)(BOOL))completionHandler
{
    NSArray *args;
    if (scene) {
        args = @[@{@"after": @(afterCurrentScene), @"scene": scene}];
    } else {
        args = @[@{@"after": @(afterCurrentScene)}];
    }
    [self.bridge callHandler:@"room.addPage" arguments:args completionHandler:^(id  _Nullable value) {
        if (completionHandler) {
            if (value) {
                NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
                NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                NSDictionary *error = dict[@"__error"];
                if (error) {
                    completionHandler(NO);
                    return;
                }
            }
            completionHandler(YES);
        }
    }];
}

// Legacy callbacks have no NSError parameter. Report failures through the existing
// common callback and still finish the operation with NO/empty ID (or void for closeApp).
- (BOOL)white_reportBridgeError:(id)value
{
    id decoded = value;
    if ([value isKindOfClass:NSString.class]) {
        NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
        decoded = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingFragmentsAllowed error:nil];
    }
    if (![decoded isKindOfClass:NSDictionary.class]) return NO;
    NSDictionary *payload = decoded[@"__error"];
    if (![payload isKindOfClass:NSDictionary.class]) return NO;
    NSError *error = [NSError errorWithDomain:WhiteConstErrorDomain code:-1000 userInfo:@{
        NSLocalizedDescriptionKey: payload[@"message"] ?: @"Unknown exception",
        NSDebugDescriptionErrorKey: payload[@"jsStack"] ?: @"Unknown stack"
    }];
    id<WhiteCommonCallbackDelegate> delegate = ((WhiteBoardView *)self.bridge).commonCallbacks.delegate;
    if ([delegate respondsToSelector:@selector(throwError:)]) [delegate throwError:error];
    return YES;
}

- (void)nextPage:(void(^ _Nullable)(BOOL success))completionHandler
{
    [self.bridge callHandler:@"room.nextPage" completionHandler:^(id _Nullable value) {
        BOOL failed = [self white_reportBridgeError:value];
        if (completionHandler) completionHandler(!failed && [value isKindOfClass:NSNumber.class] && [value boolValue]);
    }];
}

- (void)prevPage:(void(^ _Nullable)(BOOL success))completionHandler
{
    [self.bridge callHandler:@"room.prevPage" completionHandler:^(id _Nullable value) {
        BOOL failed = [self white_reportBridgeError:value];
        if (completionHandler) completionHandler(!failed && [value isKindOfClass:NSNumber.class] && [value boolValue]);
    }];
}

#pragma mark - Text API

- (void)insertText:(CGFloat)x y:(CGFloat)y textContent:(NSString *)textContent completionHandler:(void (^)(NSString * _Nonnull))completionHandler {
    [self.bridge callHandler:@"room.insertText" arguments:@[@(x), @(y), textContent] completionHandler:^(id _Nullable value) {
        BOOL failed = [self white_reportBridgeError:value];
        if (!failed && ![value isKindOfClass:NSString.class]) {
            [self white_reportBridgeError:@{@"__error": @{@"message": @"Expected string text identifier"}}];
            failed = YES;
        }
        if (completionHandler) completionHandler(failed ? @"" : value);
    }];
}

- (void)updateText:(NSString *)textId textContent:(NSString *)textContent {
  [self.bridge callHandler:@"room.updateText" arguments:@[textId, textContent]];
}

#pragma mark - Image API

- (void)insertImage:(WhiteImageInformation *)imageInfo;
{
    [self.bridge callHandler:@"room.insertImage" arguments:@[imageInfo]];
}

- (void)completeImageUploadWithUuid:(NSString *)uuid src:(NSString *)src;
{
    [self.bridge callHandler:@"room.completeImageUpload" arguments:@[uuid, src]];
}

- (void)insertImage:(WhiteImageInformation *)imageInfo src:(NSString *)src
{
    //虽然是异步，但也是按顺序发送的
    [self.bridge callHandler:@"room.insertImage" arguments:@[imageInfo] completionHandler:nil];
    [self.bridge callHandler:@"room.completeImageUpload" arguments:@[imageInfo.uuid, src]];
}

- (void)disableEraseImage:(BOOL)disable
{
    [self.bridge callHandler:[NSString stringWithFormat:RoomSyncNamespace, @"disableEraseImage"] arguments:@[@(disable)]];
}

#pragma mark - 延时
- (void)syncBlockTimestamp:(NSTimeInterval)timestamp;
{
    [self.bridge callHandler:[NSString stringWithFormat:RoomSyncNamespace, @"syncBlockTimestamp"] arguments:@[@(timestamp * WhiteConstTimeUnitRatio)]];
}

- (void)setTimeDelay:(NSTimeInterval)delay
{
    [self.bridge callHandler:@"room.setTimeDelay" arguments:@[@(delay * WhiteConstTimeUnitRatio)]];
    self.delay = delay;
}

- (void)setSyncMode:(BOOL)useSyncMode
{
    [self.bridge callHandler:@"room.syncMode" arguments:@[@(useSyncMode)]];
}

#pragma mark - Custom Event

- (void)dispatchMagixEvent:(NSString *)eventName payload:(NSDictionary *)payload;
{
    NSDictionary *dict = @{@"eventName": eventName, @"payload": payload};
    [self.bridge callHandler:@"room.dispatchMagixEvent" arguments:@[dict]];
}

#pragma mark - Get State API

- (void)getMemberStateWithResult:(void (^) (WhiteMemberState *state))result
{
    [self.bridge callHandler:@"room.getMemberState" completionHandler:^(id  _Nullable value) {
        if (result) {
            WhiteMemberState *jsState = [WhiteMemberState _white_yy_modelWithJSON:value];
            result(jsState);
        }
    }];
}

- (void)getGlobalStateWithResult:(void (^) (WhiteGlobalState *state))result
{
    [self.bridge callHandler:@"room.getGlobalState" completionHandler:^(id  _Nullable value) {
        if (result) {
            result([WhiteDisplayerState getGlobalStateInstanceFromJSON:value]);
        }
    }];
}

- (void)getSceneStateWithResult:(void (^) (WhiteSceneState *state))result
{
    [self.bridge callHandler:@"room.getSceneState" completionHandler:^(id  _Nullable value) {
        if (result) {
            WhiteSceneState *jsState = [WhiteSceneState _white_yy_modelWithJSON:value];
            result(jsState);
        }
    }];
}

- (void)getRoomMembersWithResult:(void (^) (NSArray<WhiteRoomMember *> *roomMembers))result;
{
    [self.bridge callHandler:@"room.getRoomMembers" completionHandler:^(id  _Nullable value) {
        if (result && [value isKindOfClass:[NSString class]]) {
            NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
            NSArray *values = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:nil];
            NSMutableArray *array = [NSMutableArray arrayWithCapacity:[values count]];
            for (id v in values) {
                [array addObject:[WhiteRoomMember _white_yy_modelWithJSON:v]];
            }
            result(array);
        }
    }];
}

- (void)getIllusionQueueLengthWithCompletionHandler:(void (^)(NSNumber *, NSError *))completionHandler
{
    if (!completionHandler) return;
    [self.bridge callHandler:@"room.getIllusionQueueLength" completionHandler:^(id value) {
        if ([value isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)value) != CFBooleanGetTypeID()) {
            double number = [value doubleValue];
            if (number >= 0 && number <= 9007199254740991.0 && floor(number) == number) {
                completionHandler(value, nil);
                return;
            }
        }
        id decoded = [value isKindOfClass:NSString.class]
            ? [NSJSONSerialization JSONObjectWithData:[value dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil] : nil;
        id error = [decoded isKindOfClass:NSDictionary.class] ? decoded[@"__error"] : nil;
        id message = [error isKindOfClass:NSDictionary.class] ? error[@"message"] : nil;
        completionHandler(nil, [NSError errorWithDomain:WhiteConstErrorDomain code:-1000
                                               userInfo:@{NSLocalizedDescriptionKey: [message isKindOfClass:NSString.class] ? message : @"Invalid illusion queue length"}]);
    }];
}

- (void)getRoomPhaseWithResult:(void (^) (WhiteRoomPhase phase))result
{
    [self.bridge callHandler:@"room.getRoomPhase" completionHandler:^(id  _Nullable value) {
        if (result && [value isKindOfClass:[NSString class]]) {
            WhiteRoomPhase phase = [WhiteRoomCallbacks convertRoomPhaseFromString:value];
            result(phase);
        }
    }];
}

- (void)getZoomScaleWithResult:(void (^) (CGFloat scale))result;
{
    [self.bridge callHandler:@"room.getZoomScale" completionHandler:^(id  _Nullable value) {
        if (result && [value isKindOfClass:[NSString class]]) {
            CGFloat scale = [value doubleValue];
            scale = roundf(scale * 100) / 100;
            result(scale);
        }
    }];
}

- (void)getRoomStateWithResult:(void (^) (WhiteRoomState *state))result
{
    [self.bridge callHandler:@"room.state.getRoomState" completionHandler:^(id  _Nullable value) {
        if (result) {
            WhiteRoomState *state = [WhiteRoomState _white_yy_modelWithJSON:value];
            result(state);
        }
    }];
}

- (void)getScenesWithResult:(void (^) (NSArray<WhiteScene *> *scenes))result
{
    [self.bridge callHandler:@"room.getScenes" completionHandler:^(id  _Nullable value) {
        if (result && [value isKindOfClass:[NSString class]]) {
            NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
            NSArray *values = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:nil];
            NSMutableArray<WhiteScene *> *array = [NSMutableArray arrayWithCapacity:[values count]];
            for (id v in values) {
                [array addObject:[WhiteScene _white_yy_modelWithJSON:v]];
            }
            result(array);
        }
    }];
}

- (void)getBroadcastStateWithResult:(void (^) (WhiteBroadcastState *state))result
{
    [self.bridge callHandler:@"room.getBroadcastState" completionHandler:^(id  _Nullable value) {
        if (result) {
            WhiteBroadcastState *jsState = [WhiteBroadcastState _white_yy_modelWithJSON:value];
            result(jsState);
        }
    }];
}

#pragma mark - 执行操作 API

static NSString * const RoomSyncNamespace = @"room.sync.%@";

- (void)copy
{
    [self.bridge callHandler:[NSString stringWithFormat:RoomSyncNamespace, @"copy"] arguments:nil];
}

- (void)paste
{
    [self.bridge callHandler:[NSString stringWithFormat:RoomSyncNamespace, @"paste"] arguments:nil];
}

- (void)duplicate
{
    [self.bridge callHandler:[NSString stringWithFormat:RoomSyncNamespace, @"duplicate"] arguments:nil];
}

- (void)deleteOperation
{
    [self.bridge callHandler:[NSString stringWithFormat:RoomSyncNamespace, @"delete"] arguments:nil];
}

- (void)disableSerialization:(BOOL)disable
{
    [self.bridge callHandler:[NSString stringWithFormat:RoomSyncNamespace, @"disableSerialization"] arguments:@[@(disable)]];
}

- (void)redo
{
    [self.bridge callHandler:@"room.redo" arguments:nil];
}

- (void)undo
{
    [self.bridge callHandler:@"room.undo" arguments:nil];
}

#pragma mark - WKNavigationDelegate
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
    if (![webView isKindOfClass:WhiteBoardView.class]) return;
    WhiteBoardView *board = (WhiteBoardView *)webView;
    WhiteRoom *currentRoom = board.roomCallbacks.room ?: board.room;
    if (currentRoom != self || self.rendererTerminated) return;
    self.rendererTerminated = YES;
    // Capture this Room's delegates before teardown or a reentrant host rebuild.
    id<WhiteRoomCallbackDelegate> roomDelegate = board.roomCallbacks.delegate;
    id<WhiteCommonCallbackDelegate> commonDelegate = board.commonCallbacks.delegate;
    BOOL phaseChanged = self.phase != WhiteRoomPhaseDisconnected;
    NSError *error = [NSError errorWithDomain:WhiteConstErrorDomain code:-500 userInfo:@{NSLocalizedDescriptionKey: @"Renderer exited; local host has been destroyed"}];
    [self updatePhase:WhiteRoomPhaseDisconnected];
    [board logDebugViewStateWithReason:@"webViewWebContentProcessDidTerminate" force:YES];
    [board whiteDestroy];
    if (phaseChanged && [roomDelegate respondsToSelector:@selector(firePhaseChanged:)]) {
        [roomDelegate firePhaseChanged:WhiteRoomPhaseDisconnected];
    }
    if ([roomDelegate respondsToSelector:@selector(fireDisconnectWithError:)]) {
        [roomDelegate fireDisconnectWithError:error.localizedDescription];
    }
    if ([commonDelegate respondsToSelector:@selector(throwError:)]) {
        [commonDelegate throwError:error];
    }
}

#pragma mark - MainView

- (void)disableWindowOperation:(BOOL)disable {
    [self.bridge callHandler:@"room.disableWindowOperation" arguments:@[@(disable)]];
}

- (void)addApp:(WhiteAppParam *)appParams completionHandler:(void (^)(NSString * _Nullable appId))completionHandler;
{
    [self.bridge callHandler:@"room.addApp" arguments:@[appParams.kind, appParams.options, appParams.resolvedAttrs] completionHandler:^(id  _Nullable value) {
        if (completionHandler) {
            NSString *appId = [value isKindOfClass:NSString.class] ? value : nil;
            if ([appId hasPrefix:@"{"]) {
                NSData *data = [appId dataUsingEncoding:NSUTF8StringEncoding];
                NSDictionary *dict = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
                if ([dict isKindOfClass:NSDictionary.class] && dict[@"__error"]) {
                    appId = nil;
                }
            }
            completionHandler(appId.length > 0 ? appId : nil);
        }
    }];
}

- (void)fitOriginSizeAndCamera
{
    [self.bridge callHandler:@"room.fitOriginSizeAndCamera" arguments:@[]];
}

- (void)closeApp:(NSString *)appId completionHandler:(void (^)(void))completionHandler {
    [self.bridge callHandler:@"room.closeApp" arguments:@[appId] completionHandler:^(id  _Nullable value) {
        [self white_reportBridgeError:value];
        if (completionHandler) {
            completionHandler();
        }
    }];
}

- (void)focusApp:(NSString *)appId {
    [self.bridge callHandler:@"room.focusApp" arguments:@[appId]];
}

- (void)focusApp:(NSString *)appId completionHandler:(void (^)(BOOL committed))completionHandler {
    [self.bridge callHandler:@"room.focusApp" arguments:@[appId] completionHandler:^(id _Nullable value) {
        if (completionHandler) {
            completionHandler([value respondsToSelector:@selector(boolValue)] && [value boolValue]);
        }
    }];
}

- (void)queryAllAppsWithCompletionHandler:(void (^)(NSDictionary<NSString *, WhiteAppSyncAttributes *> *apps, NSError * _Nullable error))completionHandler {
    [self.bridge callHandler:@"room.queryAllApps" arguments:@[] completionHandler:^(id  _Nullable value) {
        NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
        NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        NSDictionary *error = dict[@"__error"];
        if (error) {
            NSString *desc = error[@"message"] ? : @"";
            NSString *description = error[@"jsStack"] ? : @"";
            NSDictionary *userInfo = @{NSLocalizedDescriptionKey: desc, NSDebugDescriptionErrorKey: description};
            completionHandler(nil, [NSError errorWithDomain:WhiteConstErrorDomain code:-1000 userInfo:userInfo]);
            return;
        }
        NSMutableDictionary *results = [NSMutableDictionary dictionary];
        
        for (NSString *key in dict.allKeys) {
            WhiteAppSyncAttributes *para = [WhiteAppSyncAttributes _white_yy_modelWithJSON:dict[key]];
            results[key] = para;
        }
        completionHandler(results, nil);
    }];
}

- (void)queryApp:(NSString *)appId completionHandler:(void (^)(WhiteAppSyncAttributes * _Nullable, NSError * _Nullable))completionHandler {
    [self.bridge callHandler:@"room.queryApp" arguments:@[appId] completionHandler:^(id  _Nullable value) {
        NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
        NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        NSDictionary *error = dict[@"__error"];
        if (error) {
            NSString *desc = error[@"message"] ? : @"";
            NSString *description = error[@"jsStack"] ? : @"";
            NSDictionary *userInfo = @{NSLocalizedDescriptionKey: desc, NSDebugDescriptionErrorKey: description};
            completionHandler(nil, [NSError errorWithDomain:WhiteConstErrorDomain code:-1000 userInfo:userInfo]);
            return;
        }
        WhiteAppSyncAttributes* result = [WhiteAppSyncAttributes _white_yy_modelWithJSON:dict];
        completionHandler(result, nil);
    }];
}

- (void)dispatchDocsEvent:(WhiteWindowDocsEventKey)docsEvent options:(WhiteWindowDocsEventOptions *)options completionHandler:(void (^)(WhiteDispatchDocsEventResult *))completionHandler {
    WhiteWindowDocsEventOptions *ops = options;
    if (!ops) {
        ops = [[WhiteWindowDocsEventOptions alloc] init];
    }
    [self.bridge callHandler:@"room.dispatchDocsEvent" arguments:@[docsEvent, ops] completionHandler:^(id _Nullable value) {
        NSDictionary *dict = nil;
        if ([value isKindOfClass:NSString.class]) {
            NSData *data = [(NSString *)value dataUsingEncoding:NSUTF8StringEncoding];
            dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        } else if ([value isKindOfClass:NSDictionary.class]) {
            dict = value;
        }
        if (![dict isKindOfClass:NSDictionary.class] || ![dict[@"accepted"] isKindOfClass:NSNumber.class]) {
            dict = @{
                @"accepted": @NO,
                @"reason": WhiteDispatchDocsEventFailureReasonCommandFailed,
                @"message": @"Invalid dispatchDocsEvent response",
            };
        }
        completionHandler([WhiteDispatchDocsEventResult _white_yy_modelWithJSON:dict]);
    }];
}

- (void)recoverSlideSync:(NSString *)appId slideId:(NSString *)slideId completionHandler:(void (^)(NSError * _Nullable))completionHandler
{
    NSCharacterSet *spaces = NSCharacterSet.whitespaceAndNewlineCharacterSet;
    if (![appId stringByTrimmingCharactersInSet:spaces].length || ![slideId stringByTrimmingCharactersInSet:spaces].length) {
        completionHandler([NSError errorWithDomain:WhiteConstErrorDomain code:-1000 userInfo:@{
            NSLocalizedDescriptionKey: @"appId and slideId are required",
            WhiteSlideSyncRecoveryErrorCodeKey: @"SLIDE_SYNC_RECOVERY_INVALID_ARGUMENT"
        }]);
        return;
    }
    [self.bridge callHandler:@"room.recoverSlideSync" arguments:@[appId, slideId] completionHandler:^(id value) {
        id decoded = value;
        if ([value isKindOfClass:NSString.class]) {
            NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
            decoded = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
        }
        if ([decoded isKindOfClass:NSDictionary.class] && !decoded[@"__error"]) {
            completionHandler(nil);
            return;
        }
        id failure = [decoded isKindOfClass:NSDictionary.class] ? decoded[@"__error"] : nil;
        NSDictionary *payload = [failure isKindOfClass:NSDictionary.class] ? failure : @{};
        NSString *message = [payload[@"message"] isKindOfClass:NSString.class] ? payload[@"message"] : @"Invalid Slide recovery response";
        NSString *stack = [payload[@"jsStack"] isKindOfClass:NSString.class] ? payload[@"jsStack"] : @"";
        NSString *code = [payload[@"code"] isKindOfClass:NSString.class] ? payload[@"code"] : nil;
        if (!code.length) code = [message isEqualToString:@"StaleScope"] ? message : @"SLIDE_SYNC_RECOVERY_FAILED";
        completionHandler([NSError errorWithDomain:WhiteConstErrorDomain code:-1000 userInfo:@{
            NSLocalizedDescriptionKey: message,
            NSDebugDescriptionErrorKey: stack,
            WhiteSlideSyncRecoveryErrorCodeKey: code
        }]);
    }];
}

- (void)querySlidePageStateWithCompletionHandler:(void (^)(WhiteSlidePageState * _Nullable, NSError * _Nullable))completionHandler
{
    [self querySlidePageState:nil completionHandler:completionHandler];
}

- (void)querySlidePageState:(NSString *)appId completionHandler:(void (^)(WhiteSlidePageState * _Nullable, NSError * _Nullable))completionHandler
{
    NSArray *args = appId ? @[appId] : @[[NSNull null]];
    [self.bridge callHandler:@"room.querySlidePageState" arguments:args completionHandler:^(id  _Nullable value) {
        NSDictionary *dict = nil;
        if ([value isKindOfClass:[NSString class]]) {
            NSData *data = [(NSString *)value dataUsingEncoding:NSUTF8StringEncoding];
            dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        } else if ([value isKindOfClass:[NSDictionary class]]) {
            dict = value;
        }
        if (![dict isKindOfClass:[NSDictionary class]]) {
            NSDictionary *userInfo = @{
                NSLocalizedDescriptionKey: @"Invalid slide page state response",
                NSDebugDescriptionErrorKey: [NSString stringWithFormat:@"%@", value ?: @"nil"]
            };
            completionHandler(nil, [NSError errorWithDomain:WhiteConstErrorDomain code:-1000 userInfo:userInfo]);
            return;
        }
        NSDictionary *error = dict[@"__error"];
        if (error) {
            NSString *desc = error[@"message"] ? : @"";
            NSString *description = error[@"jsStack"] ? : @"";
            NSDictionary *userInfo = @{NSLocalizedDescriptionKey: desc, NSDebugDescriptionErrorKey: description};
            completionHandler(nil, [NSError errorWithDomain:WhiteConstErrorDomain code:-1000 userInfo:userInfo]);
            return;
        }
        WhiteSlidePageState *result = [WhiteSlidePageState _white_yy_modelWithJSON:dict];
        completionHandler(result, nil);
    }];
}

- (void)getPageState:(WhiteWindowPageStateOptions *)options completionHandler:(void (^)(WhiteUnifiedPageState * _Nullable, NSError * _Nullable))completionHandler {
    WhiteWindowPageStateOptions *ops = options ?: [[WhiteWindowPageStateOptions alloc] init];
    [self.bridge callHandler:@"room.getPageState" arguments:@[ops] completionHandler:^(id _Nullable value) {
        NSDictionary *dict = nil;
        if ([value isKindOfClass:NSString.class]) {
            dict = [NSJSONSerialization JSONObjectWithData:[value dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
        } else if ([value isKindOfClass:NSDictionary.class]) {
            dict = value;
        }
        NSDictionary *error = dict[@"__error"];
        if (error) {
            completionHandler(nil, [NSError errorWithDomain:WhiteConstErrorDomain code:-1000 userInfo:@{NSLocalizedDescriptionKey: error[@"message"] ?: @"getPageState failed"}]);
            return;
        }
        if (![dict isKindOfClass:NSDictionary.class]) {
            completionHandler(nil, [NSError errorWithDomain:WhiteConstErrorDomain code:-1000 userInfo:@{NSLocalizedDescriptionKey: @"Invalid page state response"}]);
            return;
        }
        completionHandler([WhiteUnifiedPageState _white_yy_modelWithJSON:dict], nil);
    }];
}

@end


@implementation WhiteRoom (Deprecated)

- (void)deleteOpertion
{
    [self.bridge callHandler:[NSString stringWithFormat:RoomSyncNamespace, @"delete"] arguments:nil];
}

- (void)disableOperations:(BOOL)readonly
{
    [self.bridge callHandler:@"room.disableCameraTransform" arguments:@[@(readonly)]];
    [self.bridge callHandler:@"room.disableDeviceInputs" arguments:@[@(readonly)]];
}

- (void)zoomChange:(CGFloat)scale
{
    WhiteCameraConfig *cameraConfig = [[WhiteCameraConfig alloc] init];
    cameraConfig.scale = @(scale);
    [self moveCamera:cameraConfig];
}

- (void)getPptImagesWithResult:(void (^) (NSArray <NSString *> *pptPages))result
{
    [self getScenesWithResult:^(NSArray<WhiteScene *> * _Nonnull scenes) {
        if (result) {
            NSMutableArray<NSString *> *pptPages = [NSMutableArray arrayWithCapacity:[scenes count]];
            for (WhiteScene *scene in scenes) {
                if (scene.ppt) {
                    [pptPages addObject:scene.ppt.src];
                } else {
                    [pptPages addObject:@""];
                }
            }
            result(pptPages);
        }
    }];
}

@end
