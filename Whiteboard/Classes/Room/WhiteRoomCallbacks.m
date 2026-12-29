//
//  WhiteNativeApi.m
//  Pods
//
//  Created by leavesster on 2018/8/12.
//

#import "WhiteRoomCallbacks.h"
#import "WhiteRoomState.h"
#import "WhiteEvent.h"
#import "WhiteRoomCallbacks+Private.h"
#import "WhiteRoom+Private.h"
#import <math.h>

static NSNumber *WhiteQueueInteger(id value) {
    if (![value isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID()) return nil;
    double number = [value doubleValue];
    return number >= 0 && number <= 9007199254740991.0 && floor(number) == number ? value : nil;
}

static NSString *WhiteQueueText(id value) {
    return [value isKindOfClass:NSString.class] ? value : nil;
}

@interface WhiteIllusionQueuePressureEvent ()
- (nullable instancetype)initWithQueuePayload:(NSDictionary *)payload;
@end

@implementation WhiteIllusionQueuePressureEvent
- (instancetype)initWithQueuePayload:(NSDictionary *)payload
{
    if (!(self = [super init])) return nil;
    _status = WhiteQueueText(payload[@"status"]);
    _generation = WhiteQueueInteger(payload[@"generation"]);
    _length = WhiteQueueInteger(payload[@"length"]);
    if (_status == nil || _generation == nil || _length == nil) return nil;
    return self;
}
@end

@interface WhiteActionQueueErrorEvent ()
- (nullable instancetype)initWithQueuePayload:(NSDictionary *)payload;
@end

@implementation WhiteActionQueueErrorEvent
- (instancetype)initWithQueuePayload:(NSDictionary *)payload
{
    if (!(self = [super init])) return nil;
    _generation = WhiteQueueInteger(payload[@"generation"]);
    _reason = WhiteQueueText(payload[@"reason"]);
    _message = WhiteQueueText(payload[@"message"]);
    _frameId = WhiteQueueInteger(payload[@"frameId"]);
    _requiredScopeCount = WhiteQueueInteger(payload[@"requiredScopeCount"]);
    _availableScopeCount = WhiteQueueInteger(payload[@"availableScopeCount"]);
    _networkState = WhiteQueueText(payload[@"networkState"]);
    if (_generation == nil || _reason == nil || _message == nil) return nil;
    return self;
}
@end

@interface WhiteActionFrameResultEvent ()
- (nullable instancetype)initWithQueuePayload:(NSDictionary *)payload;
@end

@implementation WhiteActionFrameResultEvent
- (instancetype)initWithQueuePayload:(NSDictionary *)payload
{
    if (!(self = [super init])) return nil;
    _generation = WhiteQueueInteger(payload[@"generation"]);
    _status = WhiteQueueText(payload[@"status"]);
    _delivery = WhiteQueueText(payload[@"delivery"]);
    _timestamp = WhiteQueueInteger(payload[@"timestamp"]);
    _taskId = WhiteQueueInteger(payload[@"taskId"]);
    _frameId = WhiteQueueInteger(payload[@"frameId"]);
    _reason = WhiteQueueText(payload[@"reason"]);
    _networkState = WhiteQueueText(payload[@"networkState"]);
    _restored = [payload[@"restored"] isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)payload[@"restored"]) == CFBooleanGetTypeID() ? payload[@"restored"] : nil;
    if (_generation == nil || _status == nil || _delivery == nil || _timestamp == nil) return nil;
    return self;
}
@end

static NSDictionary *WhiteQueuePayload(id json) {
    if (![json isKindOfClass:NSString.class]) return nil;
    id value = [NSJSONSerialization JSONObjectWithData:[json dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
    return [value isKindOfClass:NSDictionary.class] ? value : nil;
}

@interface WhiteNoteDrainErrorEvent ()
- (nullable instancetype)initWithPayload:(NSDictionary *)payload;
@end

@implementation WhiteNoteDrainErrorEvent
- (instancetype)initWithPayload:(NSDictionary *)payload
{
    if (!(self = [super init])) return nil;
    _reason = [WhiteQueueText(payload[@"reason"]) copy];
    _kind = [WhiteQueueText(payload[@"kind"]) copy];
    _stage = [WhiteQueueText(payload[@"stage"]) copy];
    id reasons = payload[@"failureReasons"];
    if (!_reason || !_kind || !_stage || ![reasons isKindOfClass:NSArray.class]) return nil;
    for (id reason in reasons) if (!WhiteQueueText(reason)) return nil;
    _failureReasons = [(NSArray *)reasons copy];
    return self;
}
@end

@interface WhiteViewStorageDeleteErrorEvent ()
- (nullable instancetype)initWithPayload:(NSDictionary *)payload;
@end

@implementation WhiteViewStorageDeleteErrorEvent
- (instancetype)initWithPayload:(NSDictionary *)payload
{
    if (!(self = [super init])) return nil;
    _viewId = [WhiteQueueText(payload[@"viewId"]) copy];
    _stage = [WhiteQueueText(payload[@"stage"]) copy];
    _reason = [WhiteQueueText(payload[@"reason"]) copy];
    _delivery = [WhiteQueueText(payload[@"delivery"]) copy];
    if (!_viewId || !_stage || !_reason) return nil;
    return self;
}
@end

@implementation WhiteRoomCallbacks

- (NSString *)fireIllusionQueuePressure:(NSString *)json
{
    NSDictionary *payload = WhiteQueuePayload(json);
    id<WhiteRoomCallbackDelegate> delegate = self.delegate;
    if (payload && [delegate respondsToSelector:@selector(onIllusionQueuePressure:)]) {
        WhiteIllusionQueuePressureEvent *event = [[WhiteIllusionQueuePressureEvent alloc] initWithQueuePayload:payload];
        if (event) [delegate onIllusionQueuePressure:event];
    }
    return @"";
}

- (NSString *)fireActionQueueError:(NSString *)json
{
    NSDictionary *payload = WhiteQueuePayload(json);
    id<WhiteRoomCallbackDelegate> delegate = self.delegate;
    if (payload && [delegate respondsToSelector:@selector(onActionQueueError:)]) {
        WhiteActionQueueErrorEvent *event = [[WhiteActionQueueErrorEvent alloc] initWithQueuePayload:payload];
        if (event) [delegate onActionQueueError:event];
    }
    return @"";
}

- (NSString *)fireActionFrameResult:(NSString *)json
{
    NSDictionary *payload = WhiteQueuePayload(json);
    id<WhiteRoomCallbackDelegate> delegate = self.delegate;
    if (payload && [delegate respondsToSelector:@selector(onActionFrameResult:)]) {
        WhiteActionFrameResultEvent *event = [[WhiteActionFrameResultEvent alloc] initWithQueuePayload:payload];
        if (event) [delegate onActionFrameResult:event];
    }
    return @"";
}

- (NSString *)fireNoteDrainError:(NSString *)json
{
    NSDictionary *payload = WhiteQueuePayload(json);
    id<WhiteRoomCallbackDelegate> delegate = self.delegate;
    if (payload && [delegate respondsToSelector:@selector(onNoteDrainError:)]) {
        WhiteNoteDrainErrorEvent *event = [[WhiteNoteDrainErrorEvent alloc] initWithPayload:payload];
        if (event) [delegate onNoteDrainError:event];
    }
    return @"";
}

- (NSString *)fireViewStorageDeleteError:(NSString *)json
{
    NSDictionary *payload = WhiteQueuePayload(json);
    id<WhiteRoomCallbackDelegate> delegate = self.delegate;
    if (payload && [delegate respondsToSelector:@selector(onViewStorageDeleteError:)]) {
        WhiteViewStorageDeleteErrorEvent *event = [[WhiteViewStorageDeleteErrorEvent alloc] initWithPayload:payload];
        if (event) [delegate onViewStorageDeleteError:event];
    }
    return @"";
}


+ (WhiteRoomPhase)convertRoomPhaseFromString:(NSString *)phase
{
    if ([phase isEqualToString:@"connecting"]) {
        return WhiteRoomPhaseConnecting;
    } else if ([phase isEqualToString:@"connected"]) {
        return WhiteRoomPhaseConnected;
    } else if ([phase isEqualToString:@"reconnecting"]) {
        return WhiteRoomPhaseReconnecting;
    } else if ([phase isEqualToString:@"disconnecting"]) {
        return WhiteRoomPhaseDisconnecting;
    } else if ([phase isEqualToString:@"disconnected"]) {
        return WhiteRoomPhaseDisconnected;
    }
    return WhiteRoomPhaseDisconnected;
}

- (NSString *)firePhaseChanged:(NSString *)phase
{
    WhiteRoomPhase roomPhase = [[self class] convertRoomPhaseFromString:phase];
    [self.room updatePhase:roomPhase];
    if ([self.delegate respondsToSelector:@selector(firePhaseChanged:)]) {
        [self.delegate firePhaseChanged:roomPhase];
    }
    return @"";
}

- (NSString *)fireRoomStateChanged:(id)magixPhase;
{
    WhiteRoomState *state = [WhiteRoomState _white_yy_modelWithJSON:magixPhase];
    [self.room updateRoomState:state];
    if ([self.delegate respondsToSelector:@selector(fireRoomStateChanged:)]) {
        [self.delegate fireRoomStateChanged:state];
    }
    return @"";
}

- (NSString *)fireDisconnectWithError:(NSString *)error
{
    if ([self.delegate respondsToSelector:@selector(fireDisconnectWithError:)]) {
        [self.delegate fireDisconnectWithError:error];
    }
    return @"";
}

- (NSString *)fireKickedWithReason:(NSString *)reason
{
    if ([self.delegate respondsToSelector:@selector(fireKickedWithReason:)]) {
        [self.delegate fireKickedWithReason:reason];
    }
    return @"";
}

- (NSString *)fireCatchErrorWhenAppendFrame:(NSDictionary *)object
{
    if ([self.delegate respondsToSelector:@selector(fireCatchErrorWhenAppendFrame:error:)]) {
        [self.delegate fireCatchErrorWhenAppendFrame:[object[@"userId"] integerValue] error:object[@"error"]];
    }
    return @"";
}

- (NSString *)fireMagixEvent:(NSString *)info
{
    if ([self.delegate respondsToSelector:@selector(fireMagixEvent:)]) {
        WhiteEvent *event = [WhiteEvent _white_yy_modelWithJSON:info];
        [self.delegate fireMagixEvent:event];
    }
    return @"";
}

- (NSString *)fireHighFrequencyEvent:(NSString *)info
{
    if ([self.delegate respondsToSelector:@selector(fireHighFrequencyEvent:)]) {
        NSArray *array = [NSJSONSerialization JSONObjectWithData:[info dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
        NSMutableArray<WhiteEvent *> *events = [NSMutableArray arrayWithCapacity:[array count]];
        for (NSString *evtString in array) {
            WhiteEvent *event = [WhiteEvent _white_yy_modelWithJSON:evtString];
            [events addObject:event];
        }
        [self.delegate fireHighFrequencyEvent:events];
    }
    return @"";
}


- (NSString *)fireCanUndoStepsUpdate:(NSNumber *)canUndoSteps
{
    if ([self.delegate respondsToSelector:@selector(fireCanUndoStepsUpdate:)]) {
        NSInteger step = [canUndoSteps integerValue];
        [self.delegate fireCanUndoStepsUpdate:step];
    }
    return @"";
}

- (NSString *)fireCanRedoStepsUpdate:(NSNumber *)canRedoSteps
{
    if ([self.delegate respondsToSelector:@selector(fireCanRedoStepsUpdate:)]) {
        NSInteger step = [canRedoSteps integerValue];
        [self.delegate fireCanRedoStepsUpdate:step];
    }
    return @"";
}

@end
