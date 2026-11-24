//
//  main.m
//  Whiteboard
//
//  Created by leavesster on 12/13/2019.
//  Copyright (c) 2019 leavesster. All rights reserved.
//

@import UIKit;
#import "NETAppDelegate.h"
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

int main(int argc, char * argv[])
{
    @autoreleasepool {
#if DEBUG
        if ([NSProcessInfo.processInfo.arguments containsObject:@"--white-release-e2e"]) {
            // Instruments can leave stdout/stderr pipes without a reader. A
            // full pipe blocks NSLog on the UI thread, including join timers.
            // Keep every test log in the app sandbox instead of that pipe.
            NSString *cache = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
            NSString *directory = [cache stringByAppendingPathComponent:@"white-release-e2e"];
            [NSFileManager.defaultManager createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:nil];
            NSString *file = [directory stringByAppendingPathComponent:[NSString stringWithFormat:@"native-%d.log", getpid()]];
            FILE *output = freopen(file.fileSystemRepresentation, "a", stdout);
            FILE *errors = freopen(file.fileSystemRepresentation, "a", stderr);
            if (output && errors) {
                setvbuf(stdout, NULL, _IOLBF, 0);
                setvbuf(stderr, NULL, _IOLBF, 0);
                setenv("WHITE_RELEASE_NATIVE_LOG", file.UTF8String, 1);
            }
        }
#endif
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([NETAppDelegate class]));
    }
}
