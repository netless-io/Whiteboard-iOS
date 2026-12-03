//
//  StartController.m
//  white-demo-ios
//
//  Created by leavesster on 2018/8/19.
//  Copyright © 2018年 yleaf. All rights reserved.
//

#import "StartViewController.h"
#import "WhiteAppliancePluginViewController.h"
#import "WhiteWorkerProbeViewController.h"
#import "WhiteLaunchPreloadViewController.h"
#import "WhiteReleaseE2EController.h"

#import "Whiteboard.h"
#import "WhiteSDK+Room.h"
#import "WhiteUtils.h"
#if __has_include("WhitePreloadDemo.local.h")
#import "WhitePreloadDemo.local.h"
#else
#define WhitePreloadRoomUUID @""
#define WhitePreloadRoomToken @""
#endif

#if DEBUG
// Test-only control of the actual launch Demo instance; no second SDK or WebView is created.
void WhiteLaunchDemoAttachReleaseProbe(WhiteBoardView *board, WhiteSDK *sdk, WhiteRoom *room, NSString *runID) {
    static WhiteReleaseE2EController *probe;
    probe = [WhiteReleaseE2EController new];
    probe.board = board; probe.sdk = sdk; probe.room = room;
    probe.nativeEvents = [NSMutableArray arrayWithObject:@{@"event":@"launchDemo",@"runId":runID}]; probe.touchQueue = [NSMutableArray array];
    probe.pendingReplies = [NSMutableDictionary dictionary];
    probe.prepared = YES;
#if WHITE_RELEASE_NATIVE_TOUCH
    probe.uiReady = YES;
#endif
    [board.configuration.userContentController addScriptMessageHandler:probe name:@"whiteReleaseEval"];
    [probe startReleaseServer];
}
#endif

// Keep this controller (and its actual WebView) alive throughout waiting and class.
@interface WhitePreloadDemoController : UIViewController <WhiteCommonCallbackDelegate>
@property WhiteBoardView *board;
@property WhiteSDK *sdk;
@property WhiteRoom *room;
@property UIButton *enterButton;
@property UIButton *leaveButton;
@property UILabel *status;
@property NSMutableDictionary *evidence;
@property BOOL joining;
@property BOOL leaving;
@property BOOL exited;
@property NSUInteger demoGeneration;
@property BOOL modeSelected;
@property BOOL multiViews;
@property BOOL appliance;
@property NSString *modeTitle;
@property UIStackView *roomTools;
#if DEBUG
@property NSTimer *networkTimer;
@property NSString *networkCommandID;
#endif
@end
@implementation WhitePreloadDemoController
- (void)viewDidLoad {
    [super viewDidLoad];self.title = self.modeTitle ?: @"预加载候课";self.view.backgroundColor=UIColor.whiteColor;
    self.evidence=[NSMutableDictionary dictionary];
    WKWebViewConfiguration *web=[WKWebViewConfiguration new];
    NSString *probe=@"(function(){var sdk;window.__preloadProbe={constructors:0,joins:0};Object.defineProperty(window,'sdk',{configurable:true,get:function(){return sdk},set:function(v){sdk=v;var p=window.__preloadProbe;p.constructors++;p.firstSdk=p.firstSdk||v;var join=v.joinRoom.bind(v);v.joinRoom=function(){p.joins++;p.sameSdk=p.firstSdk===v;return join.apply(v,arguments)}}})})();";
    [web.userContentController addUserScript:[[WKUserScript alloc] initWithSource:probe injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:YES]];
    self.board=[[WhiteBoardView alloc] initWithFrame:self.view.bounds configuration:web];
    self.board.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.board];
    UIStackView *overlay=[UIStackView new];overlay.axis=UILayoutConstraintAxisVertical;
    if (@available(iOS 13.0, *)) {
        overlay.backgroundColor = UIColor.secondarySystemBackgroundColor;
    } else {
        overlay.backgroundColor = UIColor.whiteColor;
    }
    self.status=[UILabel new];self.status.text=@"正在准备白板…";self.status.numberOfLines=0;
    self.enterButton=[UIButton buttonWithType:UIButtonTypeSystem];[self.enterButton setTitle:@"进入测试课堂" forState:UIControlStateNormal];self.enterButton.enabled=NO;self.enterButton.accessibilityIdentifier=@"preload.join";
    [self.enterButton addTarget:self action:@selector(enterClass) forControlEvents:UIControlEventTouchUpInside];
    [overlay addArrangedSubview:self.status];[overlay addArrangedSubview:self.enterButton];
    self.roomTools = [UIStackView new];
    self.roomTools.spacing = 12;
    self.roomTools.hidden = YES;
    if (self.modeSelected && self.multiViews) [self addRoomTool:@"Slide" action:@selector(insertSlide)];
    if (self.modeSelected && self.appliance) {
        [self addRoomTool:@"Markmap" action:@selector(insertMarkmap)];
        [self addRoomTool:@"Mermaid" action:@selector(insertMermaid)];
    }
    if (self.roomTools.arrangedSubviews.count) [overlay addArrangedSubview:self.roomTools];
    BOOL networkProbe = NO;
#if DEBUG
    networkProbe = [NSProcessInfo.processInfo.arguments containsObject:@"--white-preload-network"];
#endif
    if (self.modeSelected || networkProbe) {
        self.leaveButton = [UIButton buttonWithType:UIButtonTypeSystem];
        [self.leaveButton setTitle:@"退出房间" forState:UIControlStateNormal];
        self.leaveButton.accessibilityIdentifier = @"preload.leave";
        self.leaveButton.hidden = !networkProbe;
        [self.leaveButton addTarget:self action:@selector(leaveTestClass) forControlEvents:UIControlEventTouchUpInside];
        [overlay addArrangedSubview:self.leaveButton];
    }
    [self.view addSubview:overlay];overlay.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[[overlay.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],[overlay.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[overlay.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]]];
    WhiteSdkConfiguration *config = [[WhiteSdkConfiguration alloc] initWithApp:[WhiteUtils appIdentifier]];
    config.useMultiViews = self.modeSelected ? self.multiViews : YES;
    config.enableAppliancePlugin = self.modeSelected ? self.appliance : YES;
    config.enableApplianceDiagrams = self.modeSelected && self.appliance;
    config.enableModelPreload = self.modeSelected;
    config.enablePreLoadAppliancePlugin = config.enableAppliancePlugin;
    if (config.useMultiViews) config.preloadBuiltinApps = @[@"Slide", @"Presentation"];
    if (config.enableAppliancePlugin) {
        WhiteAppliancePluginOptions *appliance = [WhiteAppliancePluginOptions new];
        appliance.extras = @{@"useWorker": @"auto", @"useSimple": @YES, @"allowImageBitmapFallback": @YES};
        config.appliancePluginOptions = appliance;
    }
    self.sdk=[[WhiteSDK alloc] initWithWhiteBoardView:self.board config:config commonCallbackDelegate:self];
    __weak typeof(self) weakSelf=self;
    // Optional base JS readiness only; onPreloadStateChange reports optional work separately.
    // Neither callback proves drawing readiness: wait for room and input initialization before drawing.
    [self.sdk prepareWithCompletionHandler:^(NSError *error){
        WhitePreloadDemoController *host=weakSelf;if(!host || host.exited)return;
        host.status.text=error ? error.localizedDescription : @"白板已准备，等待进入课堂";
        if(error){[host record:@"prepare_error" completion:nil];return;}
        host.enterButton.enabled=YES;
        [host record:@"prepared" completion:^{
            if([NSProcessInfo.processInfo.arguments containsObject:@"--white-preload-probe"] && ![NSProcessInfo.processInfo.arguments containsObject:@"--white-preload-network"])
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC),dispatch_get_main_queue(),^{[weakSelf enterClass];});
        }];
    }];
#if DEBUG
    if (networkProbe) {
        self.networkTimer=[NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(networkTick) userInfo:nil repeats:YES];
    }
#endif
}
- (void)leaveTestClass
{
    if (self.leaving || self.exited) return;
    self.leaving = YES;
    self.joining = NO;
    self.room = nil;
    NSUInteger generation = ++self.demoGeneration;
    self.roomTools.hidden = YES;
    self.leaveButton.enabled = NO;
    self.enterButton.enabled = NO;
    self.status.text = @"正在退出房间…";
    __weak typeof(self) weakSelf = self;
    [self.sdk leaveRoomWithCompletionHandler:^(NSError *error) {
        WhitePreloadDemoController *host = weakSelf;
        if (!host || host.exited || host.demoGeneration != generation) return;
        host.leaving = NO;
        host.enterButton.hidden = NO;
        host.enterButton.enabled = YES;
        host.leaveButton.hidden = host.modeSelected;
        host.leaveButton.enabled = YES;
        host.status.text = error.localizedDescription ?: @"白板已准备，等待进入课堂";
        [host record:error ? @"leave_error" : @"left" completion:nil];
    }];
}

#if DEBUG
// USB file commands drive the real Native SDK while data traffic is unavailable.
- (void)networkTick {
    NSString *documents=NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES).firstObject;
    NSData *data=[NSData dataWithContentsOfFile:[documents stringByAppendingPathComponent:@"white-preload-command.json"]];
    NSDictionary *command=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
    if(command[@"id"] && ![self.networkCommandID isEqual:command[@"id"]]) {
        self.networkCommandID=command[@"id"];
        if([command[@"action"] isEqual:@"join"]) [self enterClass];
        if ([command[@"action"] isEqual:@"leave"]) [self leaveTestClass];
    }
    NSString *js=@"(function(){var p=window.__preloadProbe;if(!p)return {};var w=window.__whitePreparation;var urls=w&&w.workerUrls;if(urls&&urls.fullWorkerUrl&&!p.firstBlob)p.firstBlob=urls.fullWorkerUrl;if(window.room&&!p.firstRoom)p.firstRoom=window.room;if(!p.canaryPending){p.canaryPending=true;var x=new XMLHttpRequest();x.open('GET','https://api-cn-hz.netless.link/v5/configs/regions?networkProbe='+Date.now());x.timeout=2500;var done=function(ok){p.canary={ok:ok,status:x.status,time:Date.now()};p.canaryPending=false};x.onload=function(){done(x.status>0)};x.onerror=function(){done(false)};x.ontimeout=function(){done(false)};x.send()}return {constructors:p.constructors,joins:p.joins,sameSdk:window.sdk===p.firstSdk,sameBlob:!!p.firstBlob&&!!urls&&urls.fullWorkerUrl===p.firstBlob,sameRoom:!!window.room&&window.room===p.firstRoom,roomPresent:!!window.room,managerPresent:!!window.manager,phase:window.room&&window.room.phase,online:navigator.onLine,canary:p.canary,resources:w,content:{fixture:window.room&&window.room.state.globalState.preloadNetworkFixture,apps:window.manager&&window.manager.apps,titleVisible:document.body.innerText.indexOf('Preload Network Slide')>=0,canvases:document.querySelectorAll('canvas').length,noteData:window.appliancePlugin&&window.appliancePlugin.currentManager&&JSON.stringify(window.appliancePlugin.currentManager.collector.storage)}}})()";
    [self.board evaluateJavaScript:js completionHandler:^(id value,NSError *error){
        NSMutableArray *samples=self.evidence[@"networkSamples"];if(!samples){samples=[NSMutableArray array];self.evidence[@"networkSamples"]=samples;}
        [samples addObject:@{@"wallTimeMs":@(NSDate.date.timeIntervalSince1970*1000),@"command":self.networkCommandID?:@"",@"js":value?:@{},@"native":self.sdk.preparationInfo}];
        if(samples.count>600)[samples removeObjectAtIndex:0];
        [[NSJSONSerialization dataWithJSONObject:self.evidence options:NSJSONWritingPrettyPrinted error:nil] writeToFile:[documents stringByAppendingPathComponent:@"white-preload-demo.json"] atomically:YES];
    }];
}
#endif
- (void)onPreloadStateChange:(WhitePreloadResult *)result {
    // Optional preparation is separate from base JS readiness and from room/input readiness.
    self.evidence[@"optionalPreload"] = @{@"state":result.state ?: @"", @"message":result.message ?: @""};
    [self record:@"optional_preload_complete" completion:nil];
}
- (void)logger:(NSDictionary *)dict { if(dict[@"WhitePreload"]) NSLog(@"WHITE_PRELOAD_EVENT %@",dict[@"WhitePreload"]); }
- (void)record:(NSString *)event completion:(void (^)(void))completion {
    NSDictionary *native=self.sdk.preparationInfo;
    __weak typeof(self) weakSelf = self;
    [self.board evaluateJavaScript:@"(function(){var p=window.__preloadProbe;return {constructors:p.constructors,joins:p.joins,sameSdk:!!p.sameSdk,roomPresent:!!window.room,phase:window.room&&window.room.phase,managerPresent:!!window.manager,resources:window.__whitePreparation}})()" completionHandler:^(id value,NSError *error){
        WhitePreloadDemoController *host = weakSelf;
        if (!host || host.exited) return;
        NSDictionary *sample=@{@"native":native,@"js":value?:@{},@"uptimeMs":@(NSProcessInfo.processInfo.systemUptime*1000)};
        host.evidence[event]=sample;
        NSString *path=[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES).firstObject stringByAppendingPathComponent:@"white-preload-demo.json"];
        [[NSJSONSerialization dataWithJSONObject:host.evidence options:NSJSONWritingPrettyPrinted error:nil] writeToFile:path atomically:YES];
        NSLog(@"WHITE_PRELOAD_DEMO %@ %@",event,sample);if(completion)completion();
    }];
}
- (void)addRoomTool:(NSString *)title action:(SEL)action
{
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [self.roomTools addArrangedSubview:button];
}

- (void)insertSlide
{
    WhiteAppParam *app = [WhiteAppParam createSlideApp:[@"/demo-slide/" stringByAppendingString:NSUUID.UUID.UUIDString]
                                                taskId:@"9340e8e067bc11ec8f582b1b98453394"
                                                   url:@"https://convertcdn.netless.link/dynamicConvert" title:@"Slide"];
    __weak typeof(self) weakSelf = self;
    [self.room addApp:app completionHandler:^(NSString *appId) {
        weakSelf.status.text = appId ? @"课件已打开" : @"课件未打开";
    }];
}

- (void)insertMarkmap
{
    __weak typeof(self) weakSelf = self;
    [self.room insertDiagram:@"markmap" source:@"# 白板\n- 课程\n- 批注" completionHandler:^(NSString *diagramId) {
        weakSelf.status.text = diagramId ? @"已插入 Markmap" : @"Markmap 插入失败";
    }];
}

- (void)insertMermaid
{
    __weak typeof(self) weakSelf = self;
    [self.room insertDiagram:@"mermaid" source:@"flowchart LR\nA[进入课堂] --> B[白板]" completionHandler:^(NSString *diagramId) {
        weakSelf.status.text = diagramId ? @"已插入 Mermaid" : @"Mermaid 插入失败";
    }];
}

- (void)enterClass
{
    if (self.joining || self.leaving || self.exited || !self.view.window) return;
    NSUInteger generation = ++self.demoGeneration;
    self.joining = YES;
    self.enterButton.enabled = NO;
    self.status.text = @"正在进入课堂…";
    if (self.modeSelected) {
        __weak typeof(self) weakSelf = self;
        [WhiteUtils createFreshRoomWithCompletionHandler:^(NSString *uuid, NSString *roomToken, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                WhitePreloadDemoController *host = weakSelf;
                if (!host || host.exited || host.demoGeneration != generation || !host.view.window) return;
                if (uuid.length && roomToken.length) {
                    [host joinPreparedRoom:uuid token:roomToken];
                } else {
                    host.joining = NO;
                    host.enterButton.enabled = YES;
                    host.status.text = error.localizedDescription ?: @"创建 Demo 房间失败";
                }
            });
        }];
        return;
    }
    if (!WhitePreloadRoomToken.length) {
        self.status.text = @"请配置 WhitePreloadDemo.local.h";
        self.joining = NO;
        self.enterButton.enabled = YES;
        return;
    }
    [self joinPreparedRoom:WhitePreloadRoomUUID token:WhitePreloadRoomToken];
}

- (void)joinPreparedRoom:(NSString *)uuid token:(NSString *)token
{
    NSUInteger generation = self.demoGeneration;
    __weak typeof(self) weakSelf = self;
    [self record:@"join_entry" completion:^{
        WhitePreloadDemoController *host = weakSelf;
        if (!host || host.exited || host.demoGeneration != generation || !host.view.window) return;
        WhiteRoomConfig *config = [[WhiteRoomConfig alloc] initWithUUID:uuid roomToken:token uid:[@"ios-preload-" stringByAppendingString:NSUUID.UUID.UUIDString]];
        config.region = WhiteRegionCN;
        config.isWritable = host.modeSelected;
        if (!host.modeSelected || host.multiViews) {
            WhiteWindowParams *window = [WhiteWindowParams new];
            window.forceMaximized = host.modeSelected;
            window.lazySetupInMaximizedMode = host.modeSelected;
            if (host.modeSelected) window.maxCachedAppsInMaximizedMode = @1;
            config.windowParams = window;
        }
        [host.sdk joinRoomWithConfig:config callbacks:nil completionHandler:^(BOOL success, WhiteRoom *room, NSError *error) {
            WhitePreloadDemoController *host = weakSelf;
            if (!host || host.exited || host.demoGeneration != generation) return;
            if (!host.view.window) {
                [host leaveTestClass];
                return;
            }
            host.room = success ? room : nil;
            host.roomTools.hidden = !success;
            if (!success) {
                host.joining = NO;
                host.enterButton.enabled = YES;
            } else {
                host.leaveButton.hidden = NO;
            }
            host.enterButton.hidden = success;
            host.status.text = success ? @"已进入课堂" : error.localizedDescription;
            [host record:success ? @"room_ready" : @"join_error" completion:^{
                if (success && [NSProcessInfo.processInfo.arguments containsObject:@"--white-preload-probe"] &&
                    ![NSProcessInfo.processInfo.arguments containsObject:@"--white-preload-network"]) {
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
                        WhitePreloadDemoController *host = weakSelf;
                        if (host.demoGeneration == generation && host.room) [host leaveTestClass];
                    });
                }
            }];
        }];
    }];
}
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.isMovingFromParentViewController || self.isBeingDismissed || self.navigationController.isBeingDismissed) {
        self.exited = YES;
        self.demoGeneration += 1;
        self.room = nil;
#if DEBUG
        [self.networkTimer invalidate];
        self.networkTimer = nil;
#endif
        [self.sdk cancelPreparation];
        if (!self.leaving) [self.sdk leaveRoomWithCompletionHandler:nil];
    }
}
@end

#if DEBUG
@interface StartViewController ()
@property (nonatomic, assign) BOOL didAutoJoinDynamicConfigDemo;
@property (nonatomic, assign) BOOL didAutoJoinPreloadDemo;
@property (nonatomic, assign) BOOL didAutoJoinWorkerProbe;
@property (nonatomic, assign) BOOL didAutoLaunchBenchmark;
@property (nonatomic, assign) BOOL didAutoLaunchReleaseE2E;
@end
#endif

@implementation StartViewController

#if DEBUG
- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    if (!self.didAutoLaunchReleaseE2E && [NSProcessInfo.processInfo.arguments containsObject:@"--white-release-e2e"]) {
        self.didAutoLaunchReleaseE2E = YES;
        [self.navigationController pushViewController:[WhiteReleaseE2EController new] animated:NO];
        return;
    }
    if (!self.didAutoLaunchBenchmark && [NSProcessInfo.processInfo.arguments containsObject:@"--white-launch-benchmark"]) {
        self.didAutoLaunchBenchmark = YES;
        [self.navigationController pushViewController:[WhiteLaunchPreloadViewController new] animated:NO];
        return;
    }
    if (!self.didAutoJoinWorkerProbe && [NSProcessInfo.processInfo.arguments containsObject:@"--white-worker-probe"]) {
        self.didAutoJoinWorkerProbe = YES;
        [self.navigationController pushViewController:[WhiteWorkerProbeViewController new] animated:YES];
        return;
    }
    if (!self.didAutoJoinPreloadDemo && [NSProcessInfo.processInfo.arguments containsObject:@"--white-preload-probe"]) {
        self.didAutoJoinPreloadDemo=YES;[self joinPreloadDemo];return;
    }
    if (!self.didAutoJoinDynamicConfigDemo &&
        [NSProcessInfo.processInfo.arguments containsObject:@"--white-dynamic-config-probe"]) {
        self.didAutoJoinDynamicConfigDemo = YES;
        [self joinAppliancePluginWindowRoom:nil];
    }
}
#endif

- (UIButton *)createButtonWithTitle:(NSString *)title {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    [btn.titleLabel setFont:[UIFont systemFontOfSize:24]];
    [btn setTitle:title forState:UIControlStateNormal];
    return btn;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    NSArray<NSString *> *titles = @[@"单白板 · 关闭 Appliance", @"单白板 · 开启 Appliance",
                                    @"多窗口 · 关闭 Appliance", @"多窗口 · 开启 Appliance"];
    NSMutableArray<UIButton *> *buttons = [NSMutableArray array];
    [titles enumerateObjectsUsingBlock:^(NSString *title, NSUInteger index, BOOL *stop) {
        UIButton *button = [self createButtonWithTitle:title];
        button.tag = index;
        [button addTarget:self action:@selector(joinSelectedMode:) forControlEvents:UIControlEventTouchUpInside];
        [buttons addObject:button];
    }];

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:buttons];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 18;
    stack.alignment = UIStackViewAlignmentCenter;
    [self.view addSubview:stack];
#if DEBUG
    UIButton *benchmarkBtn = [self createButtonWithTitle:@"启动页预加载对照 Demo"];
    [benchmarkBtn addTarget:self action:@selector(joinLaunchBenchmark) forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:benchmarkBtn];
#endif
    [stack setTranslatesAutoresizingMaskIntoConstraints:NO];
    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:16],
        [stack.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor constant:-16]
    ]];
}

#pragma mark - Button Action
#if DEBUG
- (void)joinLaunchBenchmark { [self.navigationController pushViewController:[WhiteLaunchPreloadViewController new] animated:YES]; }
#endif
- (void)joinSelectedMode:(UIButton *)button
{
    WhitePreloadDemoController *controller = [WhitePreloadDemoController new];
    controller.modeSelected = YES;
    controller.multiViews = button.tag >= 2;
    controller.appliance = button.tag % 2 == 1;
    controller.modeTitle = [button titleForState:UIControlStateNormal];
    [self.navigationController pushViewController:controller animated:YES];
}
- (void)joinPreloadDemo { [self.navigationController pushViewController:[WhitePreloadDemoController new] animated:YES]; }
- (void)joinAppliancePluginWindowRoom:(UIButton *)sender {
    WhiteAppliancePluginViewController *vc = [[WhiteAppliancePluginViewController alloc] init];
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)joinAppliancePluginImageBitmapRoom:(UIButton *)sender {
    WhiteAppliancePluginViewController *vc = [[WhiteAppliancePluginViewController alloc] init];
    vc.allowImageBitmapFallback = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

@end
