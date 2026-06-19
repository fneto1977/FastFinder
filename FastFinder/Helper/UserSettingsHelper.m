//
//  UserSettingsHelper.m
//  FastFinder
//
//  Created by Anthonin Cocagne on 30/11/2018.
//  Copyright © 2018 Anthonin Cocagne. All rights reserved.
//

#import "UserSettingsHelper.h"
#import <ServiceManagement/SMAppService.h>

static NSString *const kSettingsLaunchOnStartup = @"settings_launchOnStartup";
static NSString *const kSettingsAnimated = @"settings_animated";
static NSString *const kSettingsAnimationVelocity = @"settings_animationVelocity";

@implementation UserSettingsHelper

static UserSettingsHelper *instance = nil;
static dispatch_once_t onceToken;

+ (UserSettingsHelper*)getInstance {
    dispatch_once(&onceToken, ^{
        instance = [[UserSettingsHelper alloc] init];
        [instance restoreSettings];
    });
    return instance;
}

- (void) setDefaultsSettings {
    self.launchOnStartup = NO;
    self.animated = YES;
    self.animationVelocity = 0.4;
}

- (void) restoreSettings {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    _launchOnStartup = [defaults boolForKey:kSettingsLaunchOnStartup];
    _animated = [defaults boolForKey:kSettingsAnimated];
    _animationVelocity = [defaults doubleForKey:kSettingsAnimationVelocity];
}

#pragma mark - Setters

- (void) setLaunchOnStartup:(BOOL)launchOnStartup {
    if (_launchOnStartup != launchOnStartup) {
        _launchOnStartup = launchOnStartup;
        [[NSUserDefaults standardUserDefaults] setBool:launchOnStartup forKey:kSettingsLaunchOnStartup];

        NSError *error = nil;
        if (launchOnStartup) {
            if (![SMAppService.mainAppService registerAndReturnError:&error]) {
                NSLog(@"Failed to enable login item: %@", error);
            }
        } else {
            if (![SMAppService.mainAppService unregisterAndReturnError:&error]) {
                NSLog(@"Failed to disable login item: %@", error);
            }
        }
    }
}

- (void) setAnimated:(BOOL)animated {
    if (_animated != animated) {
        _animated = animated;
        [[NSUserDefaults standardUserDefaults] setBool:animated forKey:kSettingsAnimated];
    }
}

- (void) setAnimationVelocity:(double)animationVelocity {
    if (_animationVelocity != animationVelocity) {
        _animationVelocity = animationVelocity;
        [[NSUserDefaults standardUserDefaults] setDouble:animationVelocity forKey:kSettingsAnimationVelocity];
    }
}

@end
