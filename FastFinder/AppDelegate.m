//
//  AppDelegate.m
//  FastFinder
//
//  Created by Anthonin Cocagne on 30/11/2018.
//  Copyright © 2018 Anthonin Cocagne. All rights reserved.
//

#import "AppDelegate.h"
#import <MASShortcut/Shortcut.h>
#import "FinderLogicHelper.h"

@interface AppDelegate ()

@end

@implementation AppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)aNotification {
    //no dock icon
    NSWindow *mainWindow = [NSApp windows].firstObject;
    if (mainWindow) {
        mainWindow.canHide = NO;
    }
    [NSApp setActivationPolicy: NSApplicationActivationPolicyAccessory];

    [self requestAccessibilityAccess];

    [self registerGlobalShortcut];
}

- (void)registerGlobalShortcut {
    [[NSUserDefaults standardUserDefaults] addObserver:self
                                            forKeyPath:kPreferenceGlobalShortcut
                                               options:NSKeyValueObservingOptionNew
                                               context:NULL];
    [self updateGlobalShortcut];
}

- (void)observeValueForKeyPath:(NSString *)keyPath
                      ofObject:(id)object
                        change:(NSDictionary<NSKeyValueChangeKey,id> *)change
                       context:(void *)context {
    if ([keyPath isEqualToString:kPreferenceGlobalShortcut]) {
        [self updateGlobalShortcut];
    } else {
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
    }
}

- (void)updateGlobalShortcut {
    id shortcutData = [[NSUserDefaults standardUserDefaults] objectForKey:kPreferenceGlobalShortcut];
    NSLog(@"[AppDelegate] Stored shortcut data: %@", shortcutData);
    
    MASShortcut *shortcut = nil;
    if ([shortcutData isKindOfClass:[NSData class]]) {
        @try {
            NSError *error = nil;
            shortcut = [NSKeyedUnarchiver unarchivedObjectOfClass:[MASShortcut class]
                                                         fromData:shortcutData
                                                            error:&error];
            if (error || !shortcut) {
                NSLog(@"[AppDelegate] Secure unarchiving failed: %@", error);
                // Fallback to legacy unarchiving
                #pragma clang diagnostic push
                #pragma clang diagnostic ignored "-Wdeprecated-declarations"
                shortcut = [NSKeyedUnarchiver unarchiveObjectWithData:shortcutData];
                #pragma clang diagnostic pop
            }
        } @catch (NSException *exception) {
            NSLog(@"[AppDelegate] Exception unarchiving shortcut: %@", exception);
        }
    }
    
    NSLog(@"[AppDelegate] Resolved shortcut: %@", shortcut);
    
    [[MASShortcutMonitor sharedMonitor] unregisterAllShortcuts];
    
    if (shortcut) {
        BOOL registered = [[MASShortcutMonitor sharedMonitor] registerShortcut:shortcut withAction:^{
            NSLog(@"[AppDelegate] Global shortcut triggered!");
            [[FinderLogicHelper getInstance] processFinderLogic];
        }];
        NSLog(@"[AppDelegate] MASShortcutMonitor registerShortcut result: %d", registered);
    }
}

- (void)dealloc {
    @try {
        [[NSUserDefaults standardUserDefaults] removeObserver:self forKeyPath:kPreferenceGlobalShortcut];
    } @catch (NSException *exception) {}
}

- (void)requestAccessibilityAccess {
    NSDictionary *options = @{(__bridge id)kAXTrustedCheckOptionPrompt: @YES};
    AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options);
}

- (void)applicationWillTerminate:(NSNotification *)aNotification {
    // Insert code here to tear down your application
}

- (void)applicationDidBecomeActive:(NSNotification *)notification {
    //to reopen settings window
    NSWindow *window = [NSApp windows].firstObject;
    if (window) {
        [window makeKeyAndOrderFront:self];
    }
}

@end
