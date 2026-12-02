//
//  WhiteSlideAppParams.m
//  Whiteboard
//
//  Created by xuyunshi on 2023/3/2.
//

#import "WhiteSlideAppParams.h"
#import <math.h>

PPTInvisibleBehaviorKey const PPTInvisibleBehaviorKeyFrozen = @"frozen";
PPTInvisibleBehaviorKey const PPTInvisibleBehaviorKeyPause = @"pause";
WhiteSlideSyncEventQueuePolicy const WhiteSlideSyncEventQueuePolicyFIFO = @"fifo";
WhiteSlideSyncEventQueuePolicy const WhiteSlideSyncEventQueuePolicyLatestPendingRender = @"latest-pending-render";
WhiteSlideNavigationButtonMode const WhiteSlideNavigationButtonModePage = @"page";
WhiteSlideNavigationButtonMode const WhiteSlideNavigationButtonModeStep = @"step";

@implementation WhiteSlideFixedFrameSize
- (instancetype)initWithWidth:(double)width height:(double)height {
    self = [super init];
    if (self) { self.width = width; self.height = height; }
    return self;
}
- (void)setWidth:(double)value {
    if (!isfinite(value) || value <= 0) [NSException raise:NSInvalidArgumentException format:@"Slide width must be positive finite CSS pixels"];
    _width = value;
}
- (void)setHeight:(double)value {
    if (!isfinite(value) || value <= 0) [NSException raise:NSInvalidArgumentException format:@"Slide height must be positive finite CSS pixels"];
    _height = value;
}
@end

static void WhiteValidateSlideNumber(NSNumber *value, NSString *key, double minimum, double maximum, BOOL boolean) {
    if (!value) return;
    BOOL isNumber = [value isKindOfClass:NSNumber.class];
    BOOL isBoolean = isNumber && CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID();
    if (!isNumber || (boolean ? !isBoolean : (isBoolean || !isfinite(value.doubleValue) ||
        floor(value.doubleValue) != value.doubleValue || value.doubleValue < minimum || value.doubleValue > maximum))) {
        [NSException raise:NSInvalidArgumentException format:@"Invalid slideAppOptions.%@", key];
    }
}

@implementation WhiteSlideAppParams

@synthesize resize = _resize;
- (void)setResize:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"resize", 0, 1, YES);
    _resize = value;
}

@synthesize disableClickDebounce = _disableClickDebounce;
- (void)setDisableClickDebounce:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"disableClickDebounce", 0, 1, YES);
    _disableClickDebounce = value;
}

@synthesize enableTracking = _enableTracking;
- (void)setEnableTracking:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"enableTracking", 0, 1, YES);
    _enableTracking = value;
}

@synthesize enableAutoForward = _enableAutoForward;
- (void)setEnableAutoForward:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"enableAutoForward", 0, 1, YES);
    _enableAutoForward = value;
}

@synthesize antialias = _antialias;
- (void)setAntialias:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"antialias", 0, 1, YES);
    _antialias = value;
}

@synthesize autoFPS = _autoFPS;
- (void)setAutoFPS:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"autoFPS", 0, 1, YES);
    _autoFPS = value;
}

@synthesize autoResolution = _autoResolution;
- (void)setAutoResolution:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"autoResolution", 0, 1, YES);
    _autoResolution = value;
}

@synthesize enableNvidiaDetect = _enableNvidiaDetect;
- (void)setEnableNvidiaDetect:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"enableNvidiaDetect", 0, 1, YES);
    _enableNvidiaDetect = value;
}

@synthesize enableWebAudio = _enableWebAudio;
- (void)setEnableWebAudio:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"enableWebAudio", 0, 1, YES);
    _enableWebAudio = value;
}

@synthesize useLocalCache = _useLocalCache;
- (void)setUseLocalCache:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"useLocalCache", 0, 1, YES);
    _useLocalCache = value;
}

@synthesize skipActionWhenFrozen = _skipActionWhenFrozen;
- (void)setSkipActionWhenFrozen:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"skipActionWhenFrozen", 0, 1, YES);
    _skipActionWhenFrozen = value;
}

@synthesize justSildeReadonly = _justSildeReadonly;
- (void)setJustSildeReadonly:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"justSildeReadonly", 0, 1, YES);
    _justSildeReadonly = value;
}

@synthesize enableHotKey = _enableHotKey;
- (void)setEnableHotKey:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"enableHotKey", 0, 1, YES);
    _enableHotKey = value;
}

@synthesize transitionResolutionLevel = _transitionResolutionLevel;
- (void)setTransitionResolutionLevel:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"transitionResolutionLevel", 0, 4, NO);
    _transitionResolutionLevel = value;
}

@synthesize localGifMaxCompressedBytes = _localGifMaxCompressedBytes;
- (void)setLocalGifMaxCompressedBytes:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"localGifMaxCompressedBytes", 1, 9007199254740991, NO);
    _localGifMaxCompressedBytes = value;
}

@synthesize localGifMaxWorkingSetBytes = _localGifMaxWorkingSetBytes;
- (void)setLocalGifMaxWorkingSetBytes:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"localGifMaxWorkingSetBytes", 1, 9007199254740991, NO);
    _localGifMaxWorkingSetBytes = value;
}

@synthesize resourceTimeout = _resourceTimeout;
- (void)setResourceTimeout:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"resourceTimeout", 1, 2147483647, NO);
    _resourceTimeout = value;
}

@synthesize setupReadyTimeout = _setupReadyTimeout;
- (void)setSetupReadyTimeout:(NSNumber *)value {
    WhiteValidateSlideNumber(value, @"setupReadyTimeout", 0, 2147483647, NO);
    _setupReadyTimeout = value;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _showRenderError = NO;
        _debug = NO;
        _enableGlobalClick = YES;
        _forceCanvas = FALSE;
        _bgColor = nil;
        _invisibleBehavior = nil;
        _resourceMaxRetries = @3;
        _enableScale = NO;
        _enableSharedMediaVolume = NO;
    }
    return self;
}

@end
