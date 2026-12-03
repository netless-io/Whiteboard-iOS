//
//  WhiteRoomConfig.m
//  WhiteSDK
//
//  Created by yleaf on 2019/3/30.
//

#import "WhiteRoomConfig.h"
#import "WhiteConsts.h"


@interface WhiteRoomConfig ()

@property (nonatomic, copy, readwrite) NSString *uuid;
@property (nonatomic, copy, readwrite) NSString *roomToken;
@property (nonatomic, copy, readwrite) NSString *uid;

@end

@implementation WhiteRoomConfig

@synthesize disableCameraTransform = _disableCameraTransform;
@synthesize disableDeviceInputs = _disableDeviceInputs;
@synthesize disableOperations = _disableOperations;
@synthesize floatBar = _floatBar;
@synthesize isWritable = _isWritable;
@synthesize disableNewPencil = _disableNewPencil;


- (instancetype)init
{
    NSAssert(false, @"please never use this method.");
    return [self initWithUUID:@"" roomToken:@"" uid:@"" userPayload:nil];
}

- (instancetype)initWithUUID:(NSString *)uuid roomToken:(NSString *)roomToken uid:(NSString *)uid
{
    return [self initWithUUID:uuid roomToken:roomToken uid:uid userPayload:nil];
}

- (instancetype)initWithUUID:(NSString *)uuid roomToken:(NSString *)roomToken uid:(NSString *)uid userPayload:(id _Nullable)userPayload
{
    if (self = [super init]) {
        _uuid = uuid;
        _roomToken = roomToken;
        _userPayload = userPayload;
        _timeout = @45;
        _isWritable = true;
        _uid = uid;
        _disableNewPencil = true;
        _enableWritableAssert = false;
        _drawOnlyApplePencil = false;
        _floatBar = false;
        if (_userPayload) {
            NSDictionary *dict = @{@"key": _userPayload};
            if (![NSJSONSerialization isValidJSONObject:dict]) {
                
            }
        }
    }
    return self;
}

- (BOOL)modelCustomTransformToDictionary:(NSMutableDictionary *)dic
{
    [self white_addDefaultConfigurationKeys:@[@"disableCameraTransform", @"disableDeviceInputs", @"disableOperations", @"floatBar", @"isWritable", @"disableNewPencil"] toDictionary:dic];
    dic[@"timeout"] = @([self.timeout floatValue] * WhiteConstTimeUnitRatio);
    dic[@"enableActionFrameResult"] = [NSNumber numberWithBool:self.enableActionFrameResult];
    return true;
}

- (void)setDisableOperations:(BOOL)disableOperations
{
    [self white_markExplicitConfigurationKey:@"disableDeviceInputs"];
    [self white_markExplicitConfigurationKey:@"disableCameraTransform"];
    [self white_markExplicitConfigurationKey:@"disableOperations"];
    _disableOperations = disableOperations;
    _disableDeviceInputs = disableOperations;
    _disableCameraTransform = disableOperations;
}


- (void)setDisableCameraTransform:(BOOL)disableCameraTransform
{
    _disableCameraTransform = disableCameraTransform;
    [self white_markExplicitConfigurationKey:@"disableCameraTransform"];
}


- (void)setDisableDeviceInputs:(BOOL)disableDeviceInputs
{
    _disableDeviceInputs = disableDeviceInputs;
    [self white_markExplicitConfigurationKey:@"disableDeviceInputs"];
}


- (void)setFloatBar:(BOOL)floatBar
{
    _floatBar = floatBar;
    [self white_markExplicitConfigurationKey:@"floatBar"];
}


- (void)setIsWritable:(BOOL)isWritable
{
    _isWritable = isWritable;
    [self white_markExplicitConfigurationKey:@"isWritable"];
}


- (void)setDisableNewPencil:(BOOL)disableNewPencil
{
    _disableNewPencil = disableNewPencil;
    [self white_markExplicitConfigurationKey:@"disableNewPencil"];
}

@end
