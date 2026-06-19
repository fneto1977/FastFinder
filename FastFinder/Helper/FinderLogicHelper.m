//
//  FinderLogicHelper.m
//  FastFinder
//
//  Created by Anthonin Cocagne on 30/11/2018.
//  Copyright © 2018 Anthonin Cocagne. All rights reserved.
//

#import "FinderLogicHelper.h"
#import <Cocoa/Cocoa.h>
#import "UserSettingsHelper.h"

static CGFloat const DEFAULT_FINDER_HEIGHT = 550;

@interface FinderLogicHelper ()
@property (strong, nullable) NSRunningApplication *previousActiveApp;
@end

@implementation FinderLogicHelper {
    CGFloat screenHeight;
    CGFloat screenWidth;
    CGFloat lastFinderHeight;
}

static FinderLogicHelper *instance = nil;
static dispatch_once_t onceToken;

+ (FinderLogicHelper*)getInstance {
    dispatch_once(&onceToken, ^{
        instance = [FinderLogicHelper new];
        [instance updateScreenDimensions];
        [instance observeScreenChanges];
    });
    return instance;
}

- (void)updateScreenDimensions {
    CGRect screenRect = [[NSScreen mainScreen] frame];
    screenWidth = screenRect.size.width;
    screenHeight = screenRect.size.height;
}

- (void)observeScreenChanges {
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(screenParametersDidChange:)
                                                 name:NSApplicationDidChangeScreenParametersNotification
                                               object:nil];
}

- (void)screenParametersDidChange:(NSNotification *)notification {
    [self updateScreenDimensions];
}

- (void)processFinderLogic {
    NSLog(@"[FinderLogicHelper] processFinderLogic called");
    NSArray<NSRunningApplication*> *apps = [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.apple.finder"];
    NSRunningApplication *finderApp = apps.firstObject;
    if (!finderApp) {
        NSLog(@"[FinderLogicHelper] Finder application not found");
        return;
    }
    
    // Save the previously active application before we activate Finder
    NSRunningApplication *frontApp = [[NSWorkspace sharedWorkspace] frontmostApplication];
    NSString *ownBundleId = [[NSBundle mainBundle] bundleIdentifier];
    if (frontApp && 
        ![frontApp.bundleIdentifier isEqualToString:@"com.apple.finder"] && 
        ![frontApp.bundleIdentifier isEqualToString:ownBundleId]) {
        self.previousActiveApp = frontApp;
        NSLog(@"[FinderLogicHelper] Saved previous active app: %@", frontApp.bundleIdentifier);
    }
    
    // Check if Finder is the frontmost application AND the visor window is currently active/on-screen
    AXUIElementRef visor = [self copyVisorWindowElement];
    BOOL isVisorOnScreen = NO;
    if (visor) {
        CGRect bounds = [self getFinderWindowBounds:visor];
        // If the window's y position is above the bottom of the screen (offscreen threshold), it is on-screen
        if (bounds.origin.y < self->screenHeight - 50) {
            isVisorOnScreen = YES;
        }
        CFRelease(visor);
    }
    
    BOOL finderIsActive = finderApp.active;
    NSLog(@"[FinderLogicHelper] Finder active: %d, visor on screen: %d", finderIsActive, isVisorOnScreen);
    
    if (finderIsActive && isVisorOnScreen) {
        [self show:NO];
    } else {
        [self show:YES];
    }
}

- (AXUIElementRef)copyFinderWindowElement {
    NSArray<NSRunningApplication*> *apps = [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.apple.finder"];
    NSRunningApplication *finderApp = apps.firstObject;
    if (!finderApp) return NULL;
    
    pid_t pid = finderApp.processIdentifier;
    AXUIElementRef finderElement = AXUIElementCreateApplication(pid);
    if (!finderElement) return NULL;
    
    AXUIElementRef windowElement = NULL;
    
    // 1. Try focused window first
    AXUIElementRef focusedWindow = NULL;
    AXError err = AXUIElementCopyAttributeValue(finderElement, kAXFocusedWindowAttribute, (CFTypeRef *)&focusedWindow);
    if (err == kAXErrorSuccess && focusedWindow) {
        CFStringRef subrole = NULL;
        AXUIElementCopyAttributeValue(focusedWindow, kAXSubroleAttribute, (CFTypeRef *)&subrole);
        
        if (subrole && CFStringCompare(subrole, kAXStandardWindowSubrole, 0) == kCFCompareEqualTo) {
            windowElement = focusedWindow;
        } else {
            CFRelease(focusedWindow);
        }
        if (subrole) CFRelease(subrole);
    }
    
    // 2. If not found, scan all windows for the first standard window
    if (!windowElement) {
        CFArrayRef windows = NULL;
        err = AXUIElementCopyAttributeValue(finderElement, kAXWindowsAttribute, (CFTypeRef *)&windows);
        if (err == kAXErrorSuccess && windows) {
            CFIndex count = CFArrayGetCount(windows);
            for (CFIndex i = 0; i < count; i++) {
                AXUIElementRef win = (AXUIElementRef)CFArrayGetValueAtIndex(windows, i);
                CFStringRef subrole = NULL;
                AXUIElementCopyAttributeValue(win, kAXSubroleAttribute, (CFTypeRef *)&subrole);
                
                if (subrole && CFStringCompare(subrole, kAXStandardWindowSubrole, 0) == kCFCompareEqualTo) {
                    windowElement = win;
                    CFRetain(windowElement);
                    if (subrole) CFRelease(subrole);
                    break;
                }
                if (subrole) CFRelease(subrole);
            }
            CFRelease(windows);
        }
    }
    
    CFRelease(finderElement);
    return windowElement;
}

- (NSString *)getWindowTitle:(AXUIElementRef)window {
    CFStringRef title = NULL;
    AXUIElementCopyAttributeValue(window, kAXTitleAttribute, (CFTypeRef *)&title);
    NSString *titleStr = title ? (__bridge NSString *)title : @"";
    if (title) CFRelease(title);
    return titleStr;
}

- (AXUIElementRef)copyVisorWindowElement {
    NSArray<NSRunningApplication*> *apps = [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.apple.finder"];
    NSRunningApplication *finderApp = apps.firstObject;
    if (!finderApp) return NULL;
    
    pid_t pid = finderApp.processIdentifier;
    AXUIElementRef finderElement = AXUIElementCreateApplication(pid);
    if (!finderElement) return NULL;
    
    AXUIElementRef visorWindow = NULL;
    
    CFArrayRef windows = NULL;
    AXError err = AXUIElementCopyAttributeValue(finderElement, kAXWindowsAttribute, (CFTypeRef *)&windows);
    if (err == kAXErrorSuccess && windows) {
        CFIndex count = CFArrayGetCount(windows);
        for (CFIndex i = 0; i < count; i++) {
            AXUIElementRef win = (AXUIElementRef)CFArrayGetValueAtIndex(windows, i);
            
            CFStringRef subrole = NULL;
            AXUIElementCopyAttributeValue(win, kAXSubroleAttribute, (CFTypeRef *)&subrole);
            if (subrole) {
                if (CFStringCompare(subrole, kAXStandardWindowSubrole, 0) == kCFCompareEqualTo) {
                    CGRect bounds = [self getFinderWindowBounds:win];
                    
                    // Match window spanning screenWidth at left coordinate 0
                    CGFloat leftDiff = fabs(bounds.origin.x);
                    CGFloat widthDiff = fabs(bounds.size.width - screenWidth);
                    
                    if (leftDiff < 15 && bounds.size.width >= screenWidth - 250) {
                        visorWindow = win;
                        CFRetain(visorWindow);
                        CFRelease(subrole);
                        break;
                    }
                }
                CFRelease(subrole);
            }
        }
        CFRelease(windows);
    }
    
    CFRelease(finderElement);
    return visorWindow;
}

- (AXUIElementRef)ensureFinderWindowExists {
    AXUIElementRef window = [self copyVisorWindowElement];
    if (window) {
        return window;
    }
    
    NSLog(@"[FinderLogicHelper] No visor window found. Creating a new one...");
    NSTask *task = [[NSTask alloc] init];
    [task setLaunchPath:@"/usr/bin/osascript"];
    [task setArguments:@[@"-e", @"tell application \"Finder\" to make new Finder window"]];
    [task launch];
    [task waitUntilExit];
    
    // Wait up to 500ms for the window to appear
    AXUIElementRef newWin = NULL;
    for (int i = 0; i < 10; i++) {
        usleep(50000); // 50ms
        newWin = [self copyFinderWindowElement];
        if (newWin) break;
    }
    
    if (newWin) {
        if (self->lastFinderHeight == 0) {
            self->lastFinderHeight = DEFAULT_FINDER_HEIGHT;
        }
        // Configure it to the visor bounds at the bottom of the screen (off-screen)
        [self setFinderWindowBounds:NSMakeRect(0, self->screenHeight, self->screenWidth, self->lastFinderHeight) window:newWin];
        return newWin;
    }
    
    return NULL;
}

- (void)setFinderWindowPosition:(NSPoint)point window:(AXUIElementRef)window {
    if (!window) return;
    CGPoint cgPoint = CGPointMake(point.x, point.y);
    AXValueRef positionValue = AXValueCreate(kAXValueTypeCGPoint, &cgPoint);
    if (positionValue) {
        AXUIElementSetAttributeValue(window, kAXPositionAttribute, positionValue);
        CFRelease(positionValue);
    }
}

- (void)setFinderWindowBounds:(NSRect)rect window:(AXUIElementRef)window {
    if (!window) return;
    
    CGPoint cgPoint = CGPointMake(rect.origin.x, rect.origin.y);
    AXValueRef positionValue = AXValueCreate(kAXValueTypeCGPoint, &cgPoint);
    if (positionValue) {
        AXUIElementSetAttributeValue(window, kAXPositionAttribute, positionValue);
        CFRelease(positionValue);
    }
    
    CGSize cgSize = CGSizeMake(rect.size.width, rect.size.height);
    AXValueRef sizeValue = AXValueCreate(kAXValueTypeCGSize, &cgSize);
    if (sizeValue) {
        AXUIElementSetAttributeValue(window, kAXSizeAttribute, sizeValue);
        CFRelease(sizeValue);
    }
}

- (CGRect)getFinderWindowBounds:(AXUIElementRef)window {
    if (!window) return CGRectZero;
    
    CGPoint pos = CGPointZero;
    AXValueRef positionValue = NULL;
    AXError err = AXUIElementCopyAttributeValue(window, kAXPositionAttribute, (CFTypeRef *)&positionValue);
    if (err == kAXErrorSuccess && positionValue) {
        AXValueGetValue(positionValue, kAXValueTypeCGPoint, &pos);
        CFRelease(positionValue);
    }
    
    CGSize size = CGSizeZero;
    AXValueRef sizeValue = NULL;
    err = AXUIElementCopyAttributeValue(window, kAXSizeAttribute, (CFTypeRef *)&sizeValue);
    if (err == kAXErrorSuccess && sizeValue) {
        AXValueGetValue(sizeValue, kAXValueTypeCGSize, &size);
        CFRelease(sizeValue);
    }
    
    return CGRectMake(pos.x, pos.y, size.width, size.height);
}

- (void)show:(BOOL)show {
    BOOL animated = [UserSettingsHelper getInstance].animated;
    NSArray<NSRunningApplication*> *apps = [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.apple.finder"];
    NSRunningApplication *finderApp = apps.firstObject;
    if (!finderApp) return;

    if (show) {
        // 1. Ensure Finder is active
        [finderApp activateWithOptions:NSApplicationActivateIgnoringOtherApps];
        NSAppleScript *activateScript = [[NSAppleScript alloc] initWithSource:@"tell application \"Finder\" to activate"];
        [activateScript executeAndReturnError:nil];
        
        // 2. Ensure a visor window exists and get it
        AXUIElementRef window = [self ensureFinderWindowExists];
        if (!window) return;
        
        if (self->lastFinderHeight == 0) {
            self->lastFinderHeight = DEFAULT_FINDER_HEIGHT;
        }

        // 3. Bring window to front
        AXUIElementSetAttributeValue(window, kAXMainAttribute, kCFBooleanTrue);

        // 4. Place initial bounds (off-screen bottom) if it's not already showing
        CGRect bounds = [self getFinderWindowBounds:window];
        if (bounds.origin.y >= self->screenHeight - 10) {
            [self setFinderWindowBounds:NSMakeRect(0, self->screenHeight, self->screenWidth, self->lastFinderHeight) window:window];
        }

        // 5. Animate or set final position
        if (animated) {
            [self animateFinderShowWithWindow:window];
        } else {
            [self setFinderWindowPosition:NSMakePoint(0, self->screenHeight - self->lastFinderHeight) window:window];
            CFRelease(window);
        }
    } else {
        AXUIElementRef window = [self copyVisorWindowElement];
        if (!window) {
            return;
        }
        
        CGRect windowBounds = [self getFinderWindowBounds:window];
        CGFloat finderHeight = windowBounds.size.height;
        if (finderHeight != 0) {
            self->lastFinderHeight = finderHeight;
        }

        if (animated) {
            __weak typeof(self) weakSelf = self;
            [self animateFinderHideWithWindow:window completion:^{
                __strong typeof(weakSelf) strongSelf = weakSelf;
                if (strongSelf && strongSelf.previousActiveApp) {
                    NSString *ownBundleId = [[NSBundle mainBundle] bundleIdentifier];
                    if (![strongSelf.previousActiveApp.bundleIdentifier isEqualToString:ownBundleId]) {
                        [strongSelf.previousActiveApp activateWithOptions:NSApplicationActivateIgnoringOtherApps];
                    }
                    strongSelf.previousActiveApp = nil;
                }
            }];
        } else {
            [self setFinderWindowPosition:NSMakePoint(0, self->screenHeight) window:window];
            CFRelease(window);
            
            if (self.previousActiveApp) {
                NSString *ownBundleId = [[NSBundle mainBundle] bundleIdentifier];
                if (![self.previousActiveApp.bundleIdentifier isEqualToString:ownBundleId]) {
                    [self.previousActiveApp activateWithOptions:NSApplicationActivateIgnoringOtherApps];
                }
                self.previousActiveApp = nil;
            }
        }
    }
}

- (void)animateFinderShowWithWindow:(AXUIElementRef)window {
    float animationSpeed = [UserSettingsHelper getInstance].animationVelocity;
    NSDate *startDate = [NSDate date];
    CGFloat targetHeight = lastFinderHeight;
    CGFloat targetScreenHeight = screenHeight;

    dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(timer, DISPATCH_TIME_NOW, 8 * NSEC_PER_MSEC, 2 * NSEC_PER_MSEC);

    __weak typeof(self) weakSelf = self;
    dispatch_source_set_event_handler(timer, ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            dispatch_source_cancel(timer);
            return;
        }
        
        double elapsed = -[startDate timeIntervalSinceNow];
        if (elapsed >= animationSpeed) {
            dispatch_source_cancel(timer);
            [strongSelf setFinderWindowPosition:NSMakePoint(0, targetScreenHeight - targetHeight) window:window];
            CFRelease(window);
            return;
        }
        float k = elapsed / animationSpeed;
        float offset = (1 - k) * targetHeight + (targetScreenHeight - targetHeight);
        [strongSelf setFinderWindowPosition:NSMakePoint(0, offset) window:window];
    });

    dispatch_resume(timer);
}

- (void)animateFinderHideWithWindow:(AXUIElementRef)window completion:(void (^)(void))completion {
    float animationSpeed = [UserSettingsHelper getInstance].animationVelocity;
    NSDate *startDate = [NSDate date];
    CGFloat targetHeight = lastFinderHeight;
    CGFloat targetScreenHeight = screenHeight;

    dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(timer, DISPATCH_TIME_NOW, 8 * NSEC_PER_MSEC, 2 * NSEC_PER_MSEC);

    __weak typeof(self) weakSelf = self;
    dispatch_source_set_event_handler(timer, ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            dispatch_source_cancel(timer);
            return;
        }
        
        double elapsed = -[startDate timeIntervalSinceNow];
        if (elapsed >= animationSpeed) {
            dispatch_source_cancel(timer);
            [strongSelf setFinderWindowPosition:NSMakePoint(0, targetScreenHeight) window:window];
            if (completion) {
                completion();
            }
            CFRelease(window);
            return;
        }
        float k = elapsed / animationSpeed;
        float offset = k * targetHeight + (targetScreenHeight - targetHeight);
        [strongSelf setFinderWindowPosition:NSMakePoint(0, offset) window:window];
    });

    dispatch_resume(timer);
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
