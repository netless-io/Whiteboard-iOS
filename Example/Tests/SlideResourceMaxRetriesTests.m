//
//  SlideResourceMaxRetriesTests.m
//  Whiteboard_Tests
//
//  Created by Codex on 2026/3/24.
//

#import <XCTest/XCTest.h>
#import <Whiteboard/Whiteboard.h>

@interface WhiteCommonCallbacks (SlideCallbackTests)
- (NSString *)postMessage:(NSString *)message;
@end

@interface SlideResourceMaxRetriesMockDelegate : NSObject<WhiteSlideDelegate>
@property (nonatomic, assign) BOOL didCallSlideResourceMaxRetries;
@property (nonatomic, copy) NSString *url;
@property (nonatomic, strong) NSError *error;
@property (nonatomic, assign) NSUInteger legacySlideErrors;
@end

@implementation SlideResourceMaxRetriesMockDelegate

- (void)onSlideResourceMaxRetries:(NSString *)url error:(NSError *)error
{
    self.didCallSlideResourceMaxRetries = YES;
    self.url = url;
    self.error = error;
}

- (void)onSlideError:(WhiteSlideErrorType)type errorMessage:(NSString *)message
            slideId:(NSString *)slideId slideIndex:(NSInteger)slideIndex
{
    self.legacySlideErrors++;
}

@end

@interface SlideRenderMockDelegate : SlideResourceMaxRetriesMockDelegate
@property (nonatomic, strong) NSMutableArray<NSArray *> *renders;
@property (nonatomic, copy, nullable) NSString *errorAppId;
@property (nonatomic, assign) NSUInteger extendedSlideErrors;
@end

@implementation SlideRenderMockDelegate

- (void)onSlideRenderStart:(NSString *)appId pageIndex:(NSInteger)pageIndex
{
    [self.renders addObject:@[@"start", appId, @(pageIndex)]];
}

- (void)onSlideRenderEnd:(NSString *)appId pageIndex:(NSInteger)pageIndex
{
    [self.renders addObject:@[@"end", appId, @(pageIndex)]];
}

- (void)onSlideError:(WhiteSlideErrorType)type errorMessage:(NSString *)message
            slideId:(NSString *)slideId slideIndex:(NSInteger)slideIndex appId:(NSString *)appId
{
    self.extendedSlideErrors++;
    self.errorAppId = appId;
}

@end

@interface SlideResourceMaxRetriesTests : XCTestCase
@end

@implementation SlideResourceMaxRetriesTests

- (void)testSlideAppParamsDefaultResourceMaxRetries
{
    WhiteSlideAppParams *params = [[WhiteSlideAppParams alloc] init];
    XCTAssertEqual(params.resourceMaxRetries.integerValue, 3);
}

- (void)testSlidePerformanceOptionsHaveNoNativeDefaults
{
    WhiteSlideAppParams *params = [[WhiteSlideAppParams alloc] init];
    XCTAssertNil(params.minFPS);
    XCTAssertNil(params.maxFPS);
    XCTAssertNil(params.resolution);
    XCTAssertNil(params.maxResolutionLevel);
    XCTAssertNil(params.syncEventQueuePolicy);
    XCTAssertNil(params.navigationButtonMode);

    NSDictionary *slideAppOptions = [[[WhiteSdkConfiguration alloc] initWithApp:@"test-app-id"] jsonDict][@"slideAppOptions"];
    XCTAssertNil(slideAppOptions[@"minFPS"]);
    XCTAssertNil(slideAppOptions[@"maxFPS"]);
    XCTAssertNil(slideAppOptions[@"resolution"]);
    XCTAssertNil(slideAppOptions[@"maxResolutionLevel"]);
    XCTAssertNil(slideAppOptions[@"syncEventQueuePolicy"]);
    XCTAssertNil(slideAppOptions[@"navigationButtonMode"]);
}

- (void)testSlideNavigationButtonModeSerializesExplicitValue
{
    WhiteSdkConfiguration *config = [[WhiteSdkConfiguration alloc] initWithApp:@"test-app-id"];
    config.whiteSlideAppParams.navigationButtonMode = WhiteSlideNavigationButtonModePage;
    XCTAssertEqualObjects([config jsonDict][@"slideAppOptions"][@"navigationButtonMode"], @"page");

    config.whiteSlideAppParams.navigationButtonMode = WhiteSlideNavigationButtonModeStep;
    XCTAssertEqualObjects([config jsonDict][@"slideAppOptions"][@"navigationButtonMode"], @"step");

    config.whiteSlideAppParams.navigationButtonMode = nil;
    XCTAssertNil([config jsonDict][@"slideAppOptions"][@"navigationButtonMode"]);
}

- (void)testSlideSyncEventQueuePolicySerializesExplicitValue
{
    WhiteSdkConfiguration *config = [[WhiteSdkConfiguration alloc] initWithApp:@"test-app-id"];
    config.whiteSlideAppParams.syncEventQueuePolicy = WhiteSlideSyncEventQueuePolicyLatestPendingRender;

    NSDictionary *slideAppOptions = [config jsonDict][@"slideAppOptions"];
    XCTAssertEqualObjects(slideAppOptions[@"syncEventQueuePolicy"], @"latest-pending-render");
}

- (void)testSlidePerformanceOptionsSerializeExplicitValues
{
    WhiteSdkConfiguration *config = [[WhiteSdkConfiguration alloc] initWithApp:@"test-app-id"];
    config.whiteSlideAppParams.minFPS = @10;
    config.whiteSlideAppParams.maxFPS = @20;
    config.whiteSlideAppParams.resolution = @1.5;
    config.whiteSlideAppParams.maxResolutionLevel = @3;

    NSDictionary *slideAppOptions = [config jsonDict][@"slideAppOptions"];
    XCTAssertEqualObjects(slideAppOptions[@"minFPS"], @10);
    XCTAssertEqualObjects(slideAppOptions[@"maxFPS"], @20);
    XCTAssertEqualObjects(slideAppOptions[@"resolution"], @1.5);
    XCTAssertEqualObjects(slideAppOptions[@"maxResolutionLevel"], @3);
}

- (void)testSdkConfigSlideAppOptionsDefaultResourceMaxRetries
{
    WhiteSdkConfiguration *config = [[WhiteSdkConfiguration alloc] initWithApp:@"test-app-id"];
    NSDictionary *dict = [config jsonDict];
    NSDictionary *slideAppOptions = dict[@"slideAppOptions"];

    XCTAssertNotNil(slideAppOptions);
    XCTAssertEqual([slideAppOptions[@"resourceMaxRetries"] integerValue], 3);
}

- (void)testSdkConfigSlideAppOptionsCustomResourceMaxRetries
{
    WhiteSdkConfiguration *config = [[WhiteSdkConfiguration alloc] initWithApp:@"test-app-id"];
    config.whiteSlideAppParams.resourceMaxRetries = @6;
    NSDictionary *dict = [config jsonDict];
    NSDictionary *slideAppOptions = dict[@"slideAppOptions"];

    XCTAssertNotNil(slideAppOptions);
    XCTAssertEqual([slideAppOptions[@"resourceMaxRetries"] integerValue], 6);
}

- (void)testSdkConfigSlideAppOptionsEnableScale
{
    WhiteSdkConfiguration *config = [[WhiteSdkConfiguration alloc] initWithApp:@"test-app-id"];
    config.whiteSlideAppParams.enableScale = YES;
    NSDictionary *slideAppOptions = [config jsonDict][@"slideAppOptions"];

    XCTAssertEqualObjects(slideAppOptions[@"enableScale"], @YES);
}

- (void)testSlideResourceMaxRetriesCallback
{
    WhiteCommonCallbacks *callbacks = [[WhiteCommonCallbacks alloc] init];
    SlideResourceMaxRetriesMockDelegate *slideDelegate = [[SlideResourceMaxRetriesMockDelegate alloc] init];
    callbacks.slideDelegate = slideDelegate;

    NSString *url = @"https://example.com/1.png";
    NSString *message = @"network failed";
    NSString *jsStack = @"Error: network failed\\n at load()";
    NSDictionary *payload = @{@"url": url, @"message": message, @"jsStack": jsStack};

    SEL selector = NSSelectorFromString(@"slideResourceMaxRetries:");
    XCTAssertTrue([callbacks respondsToSelector:selector]);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [callbacks performSelector:selector withObject:payload];
#pragma clang diagnostic pop

    XCTAssertTrue(slideDelegate.didCallSlideResourceMaxRetries);
    XCTAssertEqualObjects(slideDelegate.url, url);
    XCTAssertNotNil(slideDelegate.error);
    XCTAssertEqualObjects(slideDelegate.error.localizedDescription, message);
    XCTAssertEqualObjects(slideDelegate.error.userInfo[NSDebugDescriptionErrorKey], jsStack);
}

- (void)testSlideRenderCallbacksValidateWindowAndOneBasedPage
{
    WhiteCommonCallbacks *callbacks = [WhiteCommonCallbacks new];
    SlideRenderMockDelegate *delegate = [SlideRenderMockDelegate new];
    delegate.renders = [NSMutableArray array];
    callbacks.slideDelegate = delegate;
    [callbacks slideRenderStart:@{@"appId": @"window-a", @"pageIndex": @1}];
    [callbacks slideRenderEnd:@{@"appId": @"window-a", @"pageIndex": @1}];
    for (id invalid in @[@YES, @0, @(-1), @1.5, @"2", @(INT64_MAX), NSNull.null]) {
        [callbacks slideRenderStart:@{@"appId": @"window-a", @"pageIndex": invalid}];
    }
    [callbacks slideRenderEnd:@{@"appId": @"  ", @"pageIndex": @1}];
    NSArray *expected = @[@[@"start", @"window-a", @1], @[@"end", @"window-a", @1]];
    XCTAssertEqualObjects(delegate.renders, expected);
}

- (void)testSlideErrorDispatchPrefersWindowAwareSelectorAndStillSupportsLegacy
{
    WhiteCommonCallbacks *callbacks = [WhiteCommonCallbacks new];
    SlideRenderMockDelegate *extended = [SlideRenderMockDelegate new];
    callbacks.slideDelegate = extended;
    NSString *event = @"{\"type\":\"@slide/_error_\",\"appId\":\"window-a\",\"slideId\":\"slide-a\",\"slideIndex\":1}";
    [callbacks postMessage:event];
    XCTAssertEqualObjects(extended.errorAppId, @"window-a");
    [callbacks postMessage:@"{\"type\":\"@slide/_error_\",\"slideId\":\"slide-a\",\"slideIndex\":1}"];
    XCTAssertNil(extended.errorAppId);
    XCTAssertEqual(extended.extendedSlideErrors, 2u);
    XCTAssertEqual(extended.legacySlideErrors, 0u);

    SlideResourceMaxRetriesMockDelegate *legacy = [SlideResourceMaxRetriesMockDelegate new];
    callbacks.slideDelegate = legacy;
    [callbacks postMessage:event];
    XCTAssertEqual(legacy.legacySlideErrors, 1u);
}

@end
